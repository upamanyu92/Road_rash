# Everything that stands still: road, ground, roadside, sea. Streams in 60 m chunks around the player and recycles them.
class_name World
extends Node3D

const BEHIND := 130.0
const REFLECTED := ["cube", "facade", "lamp", "signal", "print", "halo", "far0", "house", "pumps", "pole", "awning", "shelter", "police", "shop", "front0", "door", "bulb", "truss", "park0", "park1", "park2", "butte", "barn", "silo", "turbine", "mast"]      # what puddles show

var track: Track
var def: Dictionary
var tier: Dictionary
var race: Race
var mats := {}                       # name -> Material
var types := {}                      # instance list name -> {mesh, colors, begin, end, shadow, grow}
var chunks := {}                     # chunk index -> Chunk
var lamps: Array[Vector3] = []       # lamp heads near the player, for the real lights and beams
var loading := false

var _free: Array[Chunk] = []
var _jobs := {}                      # chunk index -> [task id, ChunkBuild]
var _n := 0
var _tiles := {}                     # terrain tile -> [first s, last s]
var _tile_live := {}
var _tile_jobs := {}
var _tile_free: Array[MeshInstance3D] = []
var _sea: MeshInstance3D
var _omni: Array[OmniLight3D] = []
var _s := 0.0
var _lab: TexLab


class Chunk:
	extends Node3D
	var ci := -1
	var road := MeshInstance3D.new()
	var edge := MeshInstance3D.new()
	var clutter := MeshInstance3D.new()
	var mm := {}                     # type -> MultiMeshInstance3D
	var lamps: Array[Vector3] = []
	var buckets: Array[int] = []


# ------------------------------------------------------------ materials
static func textures(lab: TexLab, d: Dictionary, tier_: Dictionary) -> void:
	await lab.materials(tier_.tex)
	var lo: bool = tier_.tex <= 512
	await lab.fetch("wear%d" % (0 if lo else 1), func() -> Image: return await _wear(lab, 512 if lo else 1024))
	await lab.fetch("print%d" % tier_.print, func() -> Image: return await _prints(lab, tier_.print))
	var fs := 2048 if tier_.print > 1024 else 1024
	await lab.fetch("flora_%s_%d" % [d.biome, fs], func() -> Image: return await Flora.bake(lab, d.biome, {"forest": 11, "coast": 12, "desert": 13, "city": 14}[d.biome], fs))


static func _wear(lab: TexLab, w: int) -> Image:
	var t := []
	for k in 2: t.append(ImageTexture.create_from_image(await lab.shot(Paint.road_wear(731, w, w * 2, k == 1), w, w * 2)))
	return await lab.shade(load("res://shaders/bake_wear.gdshader"), w, w * 2, {"t_wear": t[0], "t_relief": t[1], "size": Vector2(w, w * 2)})


static func _prints(lab: TexLab, size: int) -> Image:
	var im: Image = await lab.shot(Paint.prints(size), size, size, true)
	im.convert(Image.FORMAT_RGBA8)
	im.fix_alpha_edges()
	im.generate_mipmaps()
	return im


func setup(t: Track, tier_: Dictionary, lab: TexLab, r: Race) -> void:
	track = t
	def = t.def
	tier = tier_
	race = r
	_lab = lab
	_n = ChunkBuild.count(t)
	var night: bool = def.night
	var gain: float = Look.gain(def)
	var n: bool = tier.normals
	var wet: bool = def.wet
	var lit: bool = def.city and night
	var lamp := Vector3(1.0, 0.56, 0.24) * (2.6 * gain) if lit else Vector3.ZERO
	var rd := ["EDGE %s" % ("0.0" if def.city else "0.85")]
	if n: rd.append("NORMALS")
	if wet: rd.append("WET")
	if wet and n: rd.append("RIPPLES")
	if tier.mirror > 0.0 and wet: rd.append_array(["MIRROR", "MTAPS %s" % ("7.0" if tier.msaa > 2 else "4.0")])
	if lit: rd.append("LAMPS")
	var glint: bool = tier.glint and wet and night
	if glint: rd.append("GLINT")
	var tx := lab.tex
	var fs := 2048 if tier.print > 1024 else 1024
	var grav: Color = track.pal.gravel
	var shared: Texture2DArray = tx["mats%d" % (tier.tex / 2)]
	mats.road = Mats.make("road", rd, {"t_asphalt": tx["asphalt%d" % tier.tex], "t_wear": tx["wear%d" % (0 if tier.tex <= 512 else 1)], "t_noise": tx.noise, "gravel": Vector3(grav.r, grav.g, grav.b), "lamp": lamp,
		"base": Vector3(0.05, 0.052, 0.057) if wet or def.city else Vector3(0.075, 0.074, 0.074), "level": lab.puddle_level(TexLab.PUDDLE_SHARE)})
	var gd := []
	if n: gd.append("NORMALS")
	if wet: gd.append("WETGROUND")
	if lit: gd.append("LAMPS")
	if not def.city and n: gd.append("STEEP")
	var tile := func(k: int) -> Vector2: return Vector2(k, TexLab.MATS[k][1].x)
	mats.ground = Mats.make("ground", gd, {"t_mats": shared, "t_noise": tx.noise, "lamp": lamp, "wet": 0.8 if wet else 0.0, "rock": SkyRig._v(track.pal.rock),
		"bright": 0.78 if def.biome == "desert" else 1.0,
		"open_mat": tile.call({"forest": TexLab.GRASS, "coast": TexLab.GRASS, "desert": TexLab.EARTH, "city": TexLab.EARTH}[def.biome]), "edge_mat": tile.call(TexLab.PAVING if def.city else TexLab.GRAVEL)})
	var skins := RiderMesh.SKINS.map(func(h: String) -> Vector3: return SkyRig._v(U.lin(h)))
	var sd := ["NORMALS"] if n else []
	if def.rain and tier.mirror > 0.0: sd.append("DROPS")
	var sp := {"skins": skins, "t_leather": tx.leather, "t_paint": tx.paint, "t_mats": shared, "u_head": 1.0 if night else 0.55, "u_tail": 1.0 if night else 0.7, "u_lamp": 1.0 if night else 0.0}
	mats.solid = Mats.make("solid", sd, sp)
	mats.rider = Mats.make("solid", ["STENCIL"] + sd, sp)
	mats.prop = Mats.make("solid", ["LAMPS"] + (["STENCIL"] if glint else []) + sd, sp.merged({"lamp": lamp})) if lit else mats.solid
	if def.city: mats.welded = Mats.make("solid", ["WELDED"] + (["LAMPS"] if lit else []) + (["STENCIL"] if glint else []) + sd, sp.merged({"lamp": lamp}))
	var bl: Color = Color(def.sun.color).srgb_to_linear() * (0.0 if night else 0.35)
	mats.flora = Mats.make("flora", ["TRANSLUCENT"] if n and not night else [], {"t_atlas": tx["flora_%s_%d" % [def.biome, fs]], "back_light": Vector3(bl.r, bl.g, bl.b)})
	if tier.turf > 0 and not def.city: mats.turf = Mats.make("turf", ["TRANSLUCENT"] if n and not night else [], {"back_light": Vector3(bl.r, bl.g, bl.b) * 0.55, "reach": tier.small * 0.36})
	var pics: Texture2D = tx["print%d" % tier.print]
	mats.print = Mats.make("print", [], {"t_print": pics, "u_glow": 1.0 if night else 0.5})
	if tier.glint and wet and night: mats.glint = Mats.make("glint", [], {"t_print": pics, "t_noise": tx.noise})
	mats.decal = Mats.make("decal", ["NORMALS"] if n else [], {"t_print": pics})
	mats.halo = Mats.make("halo", [], {"u_amount": 1.0 if not tier.bloom else 0.45})
	if def.city:
		var fd := []
		if n: fd.append("NORMALS")
		if wet: fd.append("WETGROUND")
		if lit: fd.append("LAMPS")
		mats.facade = Mats.make("facade", fd, {"t_mats": shared, "t_noise": tx.noise, "u_lit": 1.5 if night else 0.1, "u_day": 0.0 if night else 0.05 * gain, "lamp": lamp, "wet": 1.0 if wet else 0.0})
		mats.shop = Mats.make("shop", ["NORMALS"] if n else [], {"t_print": pics, "u_glow": 1.0 if night else 0.5, "u_day": 0.0 if night else 0.06 * gain, "back0": Paint.SHOP_BACK, "show0": Paint.SHOP_SHOW, "pic": Paint.SHOP_PIC})
		mats.spill = Mats.make("spill", [], {"t_mats": shared})
	_types()
	_tile_table()
	if def.sea:
		_sea = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(9000, 9000)
		_sea.mesh = pm
		_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mats.water = Mats.make("water", [], {"t_noise": tx.noise})
		pm.material = mats.water
		add_child(_sea)
	for k in int(tier.lights) if def.city and night else 0:
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.76, 0.5)
		o.light_energy = 5.5 * gain
		o.omni_range = 17.0
		o.omni_attenuation = 1.2
		o.light_specular = 0.6
		add_child(o)
		_omni.append(o)


func _types() -> void:
	ChunkBuild.loose = {}
	var view: float = tier.view
	var near: float = tier.near
	var small: float = tier.small
	var solid: Material = mats.prop
	var add := func(name_: String, m: Mesh, colors: bool, begin: float, end: float, shadow: bool, grow: float, high := 14.0) -> void:
		types[name_] = {"mesh": m, "colors": colors, "begin": begin, "end": end, "shadow": shadow, "grow": grow, "high": high, "mirror": name_ in REFLECTED or name_.begins_with("t_"),
			"framed": def.city and def.night and m.surface_get_material(0) in [mats.prop, mats.get("facade")]}
	add.call("cube", Props.build("cube").mesh(solid), false, 0.0, view + 100.0, true, 60.0, 170.0)
	add.call("bit", Props.build("bit").mesh(solid), false, 0.0, small * 1.9, false, 18.0, 18.0)
	for k: String in ["rail", "post", "fence", "bale", "barrier", "cone", "gate"]: add.call(k, Props.build(k).mesh(solid), false, 0.0, small * (2.4 if k in ["rail", "barrier"] else 1.0), k in ["bale", "barrier", "bench", "rail"], 16.0)
	for k: String in ["lamp", "signal", "pole", "tank", "pumps", "house"]: add.call(k, Props.build(k).mesh(solid), false, 0.0, view * {"lamp": 0.5, "signal": 0.6, "tank": 0.7}.get(k, 1.0), k != "tank", 44.0, 60.0)
	for k: String in ["rock0", "rock1"]: add.call(k, Props.build(k).mesh(solid), false, 0.0, view * 0.6, true, 115.0, 60.0)
	add.call("truss", Street.build("truss").mesh(solid), false, 0.0, small * 2.4, false, 18.0)
	add.call("stud", Street.build("stud").mesh(solid), false, 0.0, small * 0.8, false, 8.0)
	add.call("bulb", Street.build("bulb").mesh(solid), false, 0.0, small * 2.2, false, 18.0, 18.0)
	if not def.city:
		for k: String in {"desert": ["butte", "windpump", "mast"], "forest": ["logs", "mast", "barn"], "coast": ["barn", "silo", "turbine", "boat", "lighthouse"]}[def.biome]:
			add.call(k, Land.build(k).mesh(solid), false, 0.0, view + 60.0 if k != "logs" else small * 1.6, k in ["barn", "logs"], 540.0 if k == "boat" else 300.0, 100.0)
	if def.city:
		for k: String in ["escape", "awning"]: add.call(k, Props.build(k).mesh(solid), false, 0.0, small * 1.7, k != "escape", 20.0, 40.0)
		add.call("cornice", Street.build("cornice").mesh(solid), false, 0.0, small * 1.3, false, 22.0, 90.0)
		add.call("front", Street.build("front").mesh(solid), false, 0.0, small * 0.85, true, 22.0, 20.0)
		add.call("front0", Street.build("front0").mesh(solid), false, small * 0.85, small * 2.6, false, 22.0, 20.0)
		for k: String in ["trim", "balcony", "pipe", "ac"]: add.call(k, Street.build(k).mesh(solid), false, 0.0, small * (1.0 if k != "balcony" else 1.4), false, 22.0, 70.0)
		for k: String in ["hydrant", "bin", "bench", "pit", "shelter"]: ChunkBuild.loose[k] = Props.build(k).mesh().surface_get_arrays(0)
		for k: String in ["door", "heap", "vend", "tub", "bollards"]: ChunkBuild.loose[k] = Street.build(k).mesh().surface_get_arrays(0)
		for k in 3: add.call("park%d" % k, Street.parked(["sedan", "hatch", "van"][k]).mesh(solid), false, 0.0, small * 1.6, true, 16.0)
		add.call("police", _police().mesh(solid), false, 0.0, small * 2.0, false, 30.0)
		var sq := QuadMesh.new()
		sq.material = mats.shop
		add.call("shop", sq, true, 0.0, view * 0.5, false, 22.0, 20.0)
		add.call("spill", _flat(mats.spill), true, 0.0, small * 1.3, false, 20.0)
		add.call("facade", _facade(mats.facade), true, 0.0, view + 200.0, false, 90.0, 170.0)
		var sh := PlaneMesh.new()
		sh.size = Vector2.ONE
		sh.material = Mats.make("blob", [], {"u_dark": 0.5})
		add.call("shade", sh, false, 0.0, small, false, 12.0)
	var q := QuadMesh.new()
	q.material = mats.print
	add.call("print", q, true, 0.0, view * 0.7, false, 26.0, 40.0)
	var h := QuadMesh.new()
	h.size = Vector2(2, 2)
	h.material = mats.halo
	add.call("halo", h, false, 0.0, view, false, 30.0, 40.0)
	add.call("decal", _flat(mats.decal), true, 0.0, small, false, 8.0)
	if mats.has("glint"): add.call("glint", _flat(mats.glint), true, 0.0, small * 1.6, false, 24.0, 20.0)
	add.call("card", Flora.cards(mats.flora, false), true, 0.0, small * 1.5, false, 90.0, 40.0)
	add.call("grass", Flora.cards(mats.flora, false), true, 0.0, small * 0.62, false, 60.0, 40.0)
	if mats.has("turf"): add.call("turf", Flora.turf(mats.turf, 26 if tier.relief > 1 else 14), true, 0.0, small * 0.36 + 32.0, false, 18.0, 6.0)          # the shader ends it blade by blade
	add.call("far0", Flora.cards(mats.flora, true), true, near, view, false, 50.0, 60.0)
	add.call("far1", Flora.cards(mats.flora, true), true, 0.0, view, false, 155.0, 80.0)
	for s: Array in Flora.SPECIES[def.biome]: add.call("t_" + s[0], Flora.tree(s[0], mats.flora, solid), s[4] > 0.0, 0.0, near, true, 50.0, 60.0)


static func _flat(mat: Material) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, -0.5, 0), Vector3(0.5, -0.5, 0), Vector3(0.5, 0.5, 0), Vector3(-0.5, 0.5, 0)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, mat)
	return m


# Unit box standing on y = 0, no floor.
static func _facade(mat: Material) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var ix := PackedInt32Array()
	for f: Array in [[Vector3.RIGHT, Vector3(0, 0, -1)], [Vector3.LEFT, Vector3(0, 0, 1)], [Vector3.BACK, Vector3(1, 0, 0)], [Vector3.FORWARD, Vector3(-1, 0, 0)], [Vector3.UP, Vector3(1, 0, 0)]]:
		var nn: Vector3 = f[0]
		var x: Vector3 = f[1]
		var y := nn.cross(x)
		var b := v.size()
		for c: Array in [[-0.5, -0.5], [0.5, -0.5], [0.5, 0.5], [-0.5, 0.5]]:
			v.append(nn * 0.5 + x * c[0] + y * c[1] + Vector3(0, 0.5, 0))
			n.append(nn)
		ix.append_array(PackedInt32Array([b, b + 2, b + 1, b, b + 3, b + 2]))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, mat)
	return m


static func _police() -> Geo:
	var g := CarMesh.build("sedan", 1)
	g.paint(0.05, -1, -1, 0.4).box(1.2, 0.05, 0.3, 0, 1.47, -0.3)
	g.paint(1.0, 0.03, 0.02, 0.3, 0, Geo.Mode.FLASH, 0, 5.0).box(0.5, 0.13, 0.26, 0.32, 1.55, -0.3)
	g.paint(0.03, 0.12, 1.0, 0.3, 0, Geo.Mode.FLASH, 0, 5.0).box(0.5, 0.13, 0.26, -0.32, 1.55, -0.3)
	return g


# ------------------------------------------------------------ streaming
func start(s: float) -> void:
	for c: int in chunks.keys(): _drop(c)
	_s = s
	loading = true
	update(s, Vector3.ZERO)


# How much of the view ahead is standing, 0..1.
func progress() -> float:
	var a := maxi(0, int((_s - BEHIND) / ChunkBuild.LEN))
	var b := mini(_n - 1, int((_s + tier.view) / ChunkBuild.LEN))
	var have := 0
	for c in range(a, b + 1): if chunks.has(c): have += 1
	var want := 0
	var got := 0
	for t: int in _tiles:
		if _tiles[t].x < _s + tier.view and _tiles[t].y > _s - BEHIND - 60.0:
			want += 1
			if _tile_live.has(t): got += 1
	return float(have + got) / maxi(1, b - a + 1 + want)


func update(s: float, cam: Vector3) -> void:
	_s = s
	var view: float = tier.view
	var a := maxi(0, int((s - BEHIND) / ChunkBuild.LEN))
	var b := mini(_n - 1, int((s + view) / ChunkBuild.LEN))
	for c: int in chunks.keys():
		if c < a or c > b: _drop(c)
	# finished builds go up one per frame, the nearest first; while loading, all of them
	var ready: Array[int] = []
	for c: int in _jobs:
		if WorkerThreadPool.is_task_completed(_jobs[c][0]): ready.append(c)
	ready.sort()
	for c in ready:
		WorkerThreadPool.wait_for_task_completion(_jobs[c][0])
		var job: ChunkBuild = _jobs[c][1]
		_jobs.erase(c)
		if c >= a and c <= b: _raise(job)
		if not loading: break
	var slots := 6 if loading else 2
	for c in range(a, b + 1):
		if _jobs.size() >= slots: break
		if chunks.has(c) or _jobs.has(c): continue
		var job := ChunkBuild.new(track, c, tier, race.zones)
		_jobs[c] = [WorkerThreadPool.add_task(job.run, false, "chunk"), job]
	_terrain(s, view)
	if _sea != null: _sea.position = Vector3(roundf(cam.x / 100.0) * 100.0, 0.0, roundf(cam.z / 100.0) * 100.0)
	if not _omni.is_empty(): _lights(cam)


func _drop(c: int) -> void:
	var q: Chunk = chunks[c]
	chunks.erase(c)
	for k in q.buckets: race.obstacles.erase(k)
	q.buckets.clear()
	q.visible = false
	_free.append(q)


func _raise(job: ChunkBuild) -> void:
	var q: Chunk = _free.pop_back() if not _free.is_empty() else null
	if q == null:
		q = Chunk.new()
		for m: MeshInstance3D in [q.road, q.edge]:
			m.mesh = ArrayMesh.new()
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			q.add_child(m)
		q.clutter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.clutter.visibility_range_end = tier.small * 1.1
		q.clutter.material_override = mats.get("welded")
		q.add_child(q.clutter)
		add_child(q)
	q.ci = job.ci
	q.visible = true
	q.lamps = job.lamps
	var bb := AABB(job._p[0], Vector3.ZERO)
	for p in job._p: bb = bb.expand(p)
	for e: Array in [[q.road, job.road, mats.road], [q.edge, job.edge, mats.ground]]:
		var am := (e[0] as MeshInstance3D).mesh as ArrayMesh
		am.clear_surfaces()
		var arr: Array = (e[1] as ChunkBuild.Strip).arrays()
		if not arr.is_empty():
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			am.surface_set_material(0, e[2])
	q.road.set_instance_shader_parameter("junction", job.junction)
	var frame := job.frame()
	q.clutter.mesh = job.clutter
	q.clutter.visible = job.clutter != null
	if def.city and def.night: q.clutter.set_instance_shader_parameter("frame", frame)
	for k: String in q.mm: if types[k].framed: (q.mm[k] as MultiMeshInstance3D).set_instance_shader_parameter("frame", frame)
	for k: String in q.mm:
		if not job.lots.has(k): (q.mm[k] as MultiMeshInstance3D).visible = false
	for k: String in job.lots:
		var l: ChunkBuild.Lot = job.lots[k]
		var t: Dictionary = types[k]
		var mi: MultiMeshInstance3D = q.mm.get(k)
		if mi == null:
			mi = MultiMeshInstance3D.new()
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = t.colors or Mats.compat
			mm.use_custom_data = true
			mm.mesh = t.mesh
			mi.multimesh = mm
			mi.visibility_range_begin = t.begin
			mi.visibility_range_end = t.end
			mi.visibility_range_end_margin = 4.0
			mi.visibility_range_begin_margin = 4.0 if t.begin > 0.0 else 0.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if t.shadow and tier.shadow > 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if t.mirror: mi.layers = 1 | 2
			q.add_child(mi)
			q.mm[k] = mi
			if t.framed: mi.set_instance_shader_parameter("frame", frame)
		mi.visible = true
		var mm := mi.multimesh
		var stride := 20 if t.colors or Mats.compat else 16
		if Mats.compat and not t.colors: l.b = Mats.widen(l.b, l.n)
		if mm.instance_count < l.n: mm.instance_count = (l.n * 5 / 4 + 15) & ~15
		l.b.resize(mm.instance_count * stride)
		mm.custom_aabb = AABB(bb.position - Vector3(t.grow, 12.0, t.grow), bb.size + Vector3(t.grow * 2.0, 12.0 + t.high, t.grow * 2.0))
		mm.buffer = l.b
		mm.visible_instance_count = l.n
	# what a rider leaving the road can run into
	for o in job.obstacles:
		var bk := int(o.x / 30.0)
		if not race.obstacles.has(bk):
			race.obstacles[bk] = []
			q.buckets.append(bk)
		race.obstacles[bk].append(o)
	chunks[job.ci] = q


# ------------------------------------------------------------- terrain
const TS := 20                       # lattice cells per tile side: 200 m


func _tile_table() -> void:
	var reach := 130.0 if def.city else 330.0
	var side := TS * Track.CELL
	for i in range(0, track.n, 8):
		var x := track.P[i * 3] - track.gx0
		var z := track.P[i * 3 + 2] - track.gz0
		var s := i * Track.STEP
		for tz in range(int((z - reach) / side), int((z + reach) / side) + 1):
			for tx in range(int((x - reach) / side), int((x + reach) / side) + 1):
				if tx < 0 or tz < 0 or (tx + 1) * TS >= track.gw or (tz + 1) * TS >= track.gh: continue
				# distance from the tile to this point of the road
				var dx := maxf(0.0, maxf(tx * side - x, x - (tx + 1) * side))
				var dz := maxf(0.0, maxf(tz * side - z, z - (tz + 1) * side))
				if dx * dx + dz * dz > reach * reach: continue
				var k := tz * 4096 + tx
				var e: Vector2 = _tiles.get(k, Vector2(1e9, -1e9))
				_tiles[k] = Vector2(minf(e.x, s), maxf(e.y, s))


func _terrain(s: float, view: float) -> void:
	for t: int in _tile_live.keys():
		var e: Vector2 = _tiles[t]
		if e.x > s + view + 80.0 or e.y < s - BEHIND - 120.0:
			var m: MeshInstance3D = _tile_live[t]
			m.visible = false
			_tile_free.append(m)
			_tile_live.erase(t)
	for t: int in _tile_jobs.keys():
		var j: Array = _tile_jobs[t]
		if not WorkerThreadPool.is_task_completed(j[0]): continue
		WorkerThreadPool.wait_for_task_completion(j[0])
		_tile_jobs.erase(t)
		var m: MeshInstance3D = _tile_free.pop_back() if not _tile_free.is_empty() else null
		if m == null:
			m = MeshInstance3D.new()
			m.mesh = ArrayMesh.new()
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(m)
		var am := m.mesh as ArrayMesh
		am.clear_surfaces()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, j[1].arrays)
		am.surface_set_material(0, mats.ground)
		m.visible = true
		_tile_live[t] = m
		if not loading: break
	var slots := 6 if loading else 2
	if _tile_jobs.size() >= slots: return
	var want: Array = []
	for t: int in _tiles:
		if _tile_live.has(t) or _tile_jobs.has(t): continue
		var e: Vector2 = _tiles[t]
		if e.x < s + view and e.y > s - BEHIND - 60.0: want.append([maxf(0.0, e.x - s), t])
	want.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	for w: Array in want:
		if _tile_jobs.size() >= slots: break
		var j := TileBuild.new(track, w[1] % 4096, w[1] / 4096)
		_tile_jobs[w[1]] = [WorkerThreadPool.add_task(j.run, false, "tile"), j]


class TileBuild:
	extends RefCounted
	var track: Track
	var tx: int
	var tz: int
	var arrays := []

	func _init(t: Track, x: int, z: int) -> void:
		track = t
		tx = x
		tz = z

	func run() -> void:
		var c := Track.CELL
		var w := TS + 3
		var h := PackedFloat32Array()
		h.resize(w * w)
		for j in w:
			for i in w: h[j * w + i] = track.lattice(tx * TS + i - 1, tz * TS + j - 1)
		var k := TS + 1
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var col := PackedColorArray()
		var uv := PackedVector2Array()
		v.resize(k * k)
		n.resize(k * k)
		col.resize(k * k)
		uv.resize(k * k)
		for j in k:
			for i in k:
				var q := (j + 1) * w + i + 1
				var p := Vector3((tx * TS + i) * c + track.gx0, h[q], (tz * TS + j) * c + track.gz0)
				var nn := Vector3(h[q - 1] - h[q + 1], 2.0 * c, h[q - w] - h[q + w]).normalized()
				var o := j * k + i
				var t := track.terrain_color(p.x, p.z, p.y, nn.y)
				v[o] = p
				n[o] = nn
				col[o] = Color(sqrt(clampf(t.r, 0, 1)), sqrt(clampf(t.g, 0, 1)), sqrt(clampf(t.b, 0, 1)), 1.0)
				uv[o] = Vector2(99, 0)
		var ix := PackedInt32Array()
		for j in TS:
			for i in TS:
				var a := j * k + i
				ix.append_array(PackedInt32Array([a, a + 1, a + k, a + 1, a + k + 1, a + k]))
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_COLOR] = col
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = ix


# ---------------------------------------------------------- night lights
# Lamp heads sorted by distance from the camera, nearest first.
func near_lamps(cam: Vector3, count: int) -> Array[Vector3]:
	var all: Array[Vector3] = []
	for c: int in chunks: all.append_array((chunks[c] as Chunk).lamps)
	all.sort_custom(func(p: Vector3, q: Vector3) -> bool: return p.distance_squared_to(cam) < q.distance_squared_to(cam))
	return all.slice(0, count)


func _lights(cam: Vector3) -> void:
	var l := near_lamps(cam, _omni.size())
	for k in _omni.size():
		_omni[k].visible = k < l.size()
		if k < l.size(): _omni[k].position = l[k] - Vector3(0, 0.5, 0)


func clear() -> void:
	for c: int in _jobs: WorkerThreadPool.wait_for_task_completion(_jobs[c][0])
	for c: int in _tile_jobs: WorkerThreadPool.wait_for_task_completion(_tile_jobs[c][0])
	_jobs.clear()
	_tile_jobs.clear()


func _exit_tree() -> void: clear()
