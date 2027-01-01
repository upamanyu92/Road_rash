# Every texture in the game is made on the phone: materials from tiling noise, scenery and signs painted with the canvas.
# The first launch bakes them (a few seconds, behind a progress bar) and caches the pixels; later launches just load.
class_name TexLab
extends Node

const VERSION := 4                     # bump when any recipe changes: old caches are then thrown away

static var it: TexLab
static var DIR := U.cache_dir()

var tex := {}                          # name -> Texture2D
var meta := {}                         # numbers measured while baking (puddle thresholds)
var baked := 0                         # how many were made this run, how many came from the cache
var loaded := 0


func _init() -> void:
	it = self


static func has_cache() -> bool:
	return FileAccess.file_exists("%s/v%d/meta.json" % [DIR, VERSION])


func _path(name_: String) -> String:
	return "%s/v%d/%s.tx" % [DIR, VERSION, name_]


func open() -> void:
	DirAccess.make_dir_recursive_absolute("%s/v%d" % [DIR, VERSION])
	for d in DirAccess.get_directories_at(DIR):                      # caches of older versions
		if d.begins_with("v") and d != "v%d" % VERSION:
			for f in DirAccess.get_files_at(DIR + "/" + d): DirAccess.remove_absolute("%s/%s/%s" % [DIR, d, f])
			DirAccess.remove_absolute(DIR + "/" + d)
	var m = JSON.parse_string(FileAccess.get_file_as_string("%s/v%d/meta.json" % [DIR, VERSION])) if has_cache() else null
	if m is Dictionary: meta = m


func close() -> void:
	var f := FileAccess.open("%s/v%d/meta.json" % [DIR, VERSION], FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(meta))


# Raw pixels with their mipmaps, zstd-packed. A damaged file is simply baked again.
func _load(name_: String) -> Image:
	if not FileAccess.file_exists(_path(name_)): return null
	var f := FileAccess.open_compressed(_path(name_), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null: return null
	var w := f.get_32()
	var h := f.get_32()
	var fmt := f.get_32()
	var mips := f.get_32() != 0
	var n := f.get_32()
	if w == 0 or w > 4096 or h == 0 or h > 4096 or n > 90000000: return null
	var d := f.get_buffer(n)
	var bpp: int = {Image.FORMAT_RGBA8: 4, Image.FORMAT_RGB8: 3, Image.FORMAT_RGBAH: 8, Image.FORMAT_L8: 1}.get(fmt, 0)
	var want := 0
	var iw := w
	var ih := h
	while true:
		want += iw * ih * bpp
		if not mips or (iw == 1 and ih == 1): break
		iw = maxi(1, iw >> 1)
		ih = maxi(1, ih >> 1)
	if d.size() != n or n != want: return null
	return Image.create_from_data(w, h, mips, fmt, d)


func _store(name_: String, im: Image) -> void:
	var f := FileAccess.open_compressed(_path(name_), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null: return                                             # storage full: bake again next time
	f.store_32(im.get_width())
	f.store_32(im.get_height())
	f.store_32(im.get_format())
	f.store_32(1 if im.has_mipmaps() else 0)
	var d := im.get_data()
	f.store_32(d.size())
	f.store_buffer(d)


# The texture called `name_`: from memory, from the cache, or made now by `make`, which returns an Image.
func fetch(name_: String, make: Callable) -> Texture2D:
	if tex.has(name_): return tex[name_]
	var im := _load(name_)
	if im == null:
		im = await make.call()
		if not im.has_mipmaps(): im.generate_mipmaps()
		_store(name_, im)
		baked += 1
	else: loaded += 1
	tex[name_] = ImageTexture.create_from_image(im)
	return tex[name_]


func drop(name_: String) -> void:
	tex.erase(name_)


# Draw one canvas item into an off-screen target and read it back.
func shot(item: CanvasItem, w: int, h: int, alpha := false, hdr := false) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.disable_3d = true
	vp.transparent_bg = alpha
	vp.use_hdr_2d = hdr
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.add_child(item)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	vp.queue_free()
	return im


func shade(shader: Shader, w: int, h: int, params := {}, hdr := false) -> Image:
	var r := ColorRect.new()
	r.size = Vector2(w, h)
	var m := ShaderMaterial.new()
	m.shader = shader
	for k: String in params: m.set_shader_parameter(k, params[k])
	r.material = m
	return await shot(r, w, h, true, hdr)


# ------------------------------------------------------- PBR materials
# Each one is a height field: shaders/bake_mat.gdshader draws height, roughness and tone, shaders/bake_pbr.gdshader derives slope
# and occlusion from the height. The first twelve share one texture array, `tex.mats`, in this order.
enum { BRICK, ASHLAR, STUCCO, CLADDING, PAVING, GRAVEL, GRASS, EARTH, CONCRETE, WOOD, STEEL, ROCK, ASPHALT, LEATHER, PAINT }
const MATS := [           # name, size of a tile in metres, height range in metres, how dark the hollows get
	["brick", Vector2(1.92, 1.74), 0.014, 1.0], ["ashlar", Vector2(2.4, 2.4), 0.034, 0.9], ["stucco", Vector2(3.0, 3.0), 0.014, 1.0], ["cladding", Vector2(2.0, 2.0), 0.03, 0.7],
	["paving", Vector2(2.4, 2.4), 0.018, 1.0], ["gravel", Vector2(1.2, 1.2), 0.016, 1.0], ["grass", Vector2(1.8, 1.8), 0.016, 1.0], ["earth", Vector2(3.0, 3.0), 0.03, 1.0],
	["concrete", Vector2(2.0, 2.0), 0.009, 1.0], ["wood", Vector2(1.2, 1.2), 0.008, 1.0], ["steel", Vector2(1.5, 1.5), 0.005, 1.0], ["rock", Vector2(4.0, 4.0), 0.06, 0.9],
	["asphalt", Vector2(2.4, 2.4), 0.009, 0.8], ["leather", Vector2(1.0, 1.0), 0.0045, 0.8], ["paint", Vector2(1.0, 1.0), 0.0012, 0.0],
]


func _target(item: CanvasItem, w: int, h: int, hdr: bool) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.disable_3d = true
	vp.transparent_bg = true
	vp.use_hdr_2d = hdr
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.add_child(item)
	add_child(vp)
	return vp


static func _rect(shader: String, w: int, h: int, params: Dictionary) -> ColorRect:
	var r := ColorRect.new()
	r.size = Vector2(w, h)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	for k: String in params: m.set_shader_parameter(k, params[k])
	r.material = m
	return r


# Bake any number of materials in two steps of the GPU: all the heights, then all the slopes.
func _bake(which: Array, size: int) -> Array[Image]:
	var high: Array[SubViewport] = []
	var done: Array[SubViewport] = []
	for i: int in which: high.append(_target(_rect("bake_mat", size, size, {"mode": i, "size": float(size)}), size, size, true))
	for k in 2: await RenderingServer.frame_post_draw
	for k in which.size():
		var m: Array = MATS[which[k]]
		done.append(_target(_rect("bake_pbr", size, size, {"t_h": high[k].get_texture(), "size": Vector2(size, size), "steep": Vector2(m[2], m[2]) / (m[1] as Vector2) * size, "cavity": m[3]}), size, size, false))
	for k in 2: await RenderingServer.frame_post_draw
	var out: Array[Image] = []
	for v in done: out.append(v.get_texture().get_image())
	for v in high + done: v.queue_free()
	return out


# `size` is that of the road's own texture; the shared array has half of it. Low uses no slopes, so half again is plenty there.
func materials(size: int) -> void:
	await fetch("noise", func() -> Image: return await shade(load("res://shaders/bake_noise.gdshader"), 512, 512, {"size": 512.0}))
	await fetch("asphalt%d" % size, func() -> Image: return (await _bake([ASPHALT], size))[0])
	for k: int in [LEATHER, PAINT]: await fetch(MATS[k][0], func() -> Image: return (await _bake([k], 512))[0])
	var key := "mats%d" % (size / 2)
	if not tex.has(key):
		var ims: Array[Image] = []
		for k in ASPHALT: ims.append(_load("%s_%s" % [key, MATS[k][0]]))
		if ims.has(null):
			ims = await _bake(range(ASPHALT), size / 2)
			for k in ASPHALT:
				ims[k].generate_mipmaps()
				_store("%s_%s" % [key, MATS[k][0]], ims[k])
			baked += ASPHALT
		else: loaded += ASPHALT
		var t := Texture2DArray.new()
		t.create_from_images(ims)
		tex[key] = t
	if not meta.has("puddles"): meta.puddles = _puddle_levels((tex.noise as ImageTexture).get_image())


# One over the tile size of every shared material: what a shader multiplies metres by.
static func scales() -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in ASPHALT: out.append(Vector2.ONE / (MATS[k][1] as Vector2))
	return out


# --------------------------------------------------------------- puddles
# The same field the road shader evaluates (shaders/road.gdshader, puddle()). Sampling it here gives the water level that
# floods any share of the road, so "a third" really is a third.
const PUDDLE_SHARE := 1.0 / 3.0


static func puddle_field(im: Image, x: float, s: float) -> float:
	var a := _bi(im, x / 15.0, s / 40.0).r
	var b := _bi(im, x / 6.0 + 0.31, s / 15.0 + 0.17).g
	var rut := (absf(absf(x) - 2.75) - 0.79) / 0.42
	var gut := clampf((absf(x) - 4.5) / 0.9, 0.0, 1.0)
	return a * 0.62 + b * 0.38 + 0.035 * exp(-rut * rut) + 0.05 * gut * gut


static func _bi(im: Image, u: float, v: float) -> Color:
	var w := im.get_width()
	var h := im.get_height()
	var fx := fposmod(u, 1.0) * w - 0.5
	var fy := fposmod(v, 1.0) * h - 0.5
	var x0 := int(floorf(fx))
	var y0 := int(floorf(fy))
	var tx := fx - x0
	var ty := fy - y0
	var a := im.get_pixel(posmod(x0, w), posmod(y0, h)).lerp(im.get_pixel(posmod(x0 + 1, w), posmod(y0, h)), tx)
	return a.lerp(im.get_pixel(posmod(x0, w), posmod(y0 + 1, h)).lerp(im.get_pixel(posmod(x0 + 1, w), posmod(y0 + 1, h)), tx), ty)


func _puddle_levels(im: Image) -> Array:
	var v := PackedFloat32Array()
	for i in 6000: v.append(puddle_field(im, fmod(i * 0.6180339887, 1.0) * 11.0 - 5.5, i * 0.2))
	v.sort()
	var out := []
	for k in 21: out.append(v[int((1.0 - k / 20.0) * (v.size() - 1))])       # water level for 0 %, 5 % ... 100 % cover
	return out


func puddle_level(share: float) -> float:
	var l: Array = meta.get("puddles", [])
	if l.size() < 21: return 0.58
	var f := clampf(share, 0.0, 1.0) * 20.0
	var i := mini(int(f), 19)
	return lerpf(l[i], l[i + 1], f - i)
