# Trees and plants. Near the road a tree is a real trunk with boughs or leaf clusters on cards; further off it becomes a
# picture of itself on two crossed cards, taken from the 3D one when the atlas is baked.
class_name Flora

# name -> [atlas cell of its picture, picture width, height in metres, sway]
const SPECIES := {
	"forest": [["pine", 0, 7.0, 15.0, 0.1], ["spruce", 1, 5.4, 12.0, 0.1], ["oak", 2, 9.0, 10.0, 0.12]],
	"coast": [["palm", 0, 6.4, 9.0, 0.2], ["palm2", 1, 6.4, 7.2, 0.2], ["olive", 2, 6.4, 5.6, 0.1]],
	"desert": [["cactus", 0, 3.2, 5.2, 0.0], ["cactus2", 1, 3.2, 4.0, 0.0], ["thorn", 2, 5.6, 4.6, 0.08]],
	"city": [["street", 0, 4.6, 6.6, 0.08], ["street2", 1, 4.2, 5.8, 0.08]],
}

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var u := PackedVector2Array()
var idx := PackedInt32Array()


static func cell(cx: int, cy: int) -> Rect2: return Rect2(cx * 0.25 + 0.004, cy * 0.25 + 0.004, 0.242, 0.242)


func _q(a: Vector3, b: Vector3, d: Vector3, e: Vector3, na: Vector3, nb: Vector3, nd: Vector3, ne: Vector3, uv: Rect2, s0: float, s1: float) -> void:
	var i := v.size()
	v.append_array(PackedVector3Array([a, b, d, e]))
	n.append_array(PackedVector3Array([na, nb, nd, ne]))
	c.append_array(PackedColorArray([Color(1, 1, 1, s0), Color(1, 1, 1, s0), Color(1, 1, 1, s1), Color(1, 1, 1, s1)]))
	u.append_array(PackedVector2Array([Vector2(uv.position.x, uv.end.y), uv.end, Vector2(uv.end.x, uv.position.y), uv.position]))
	idx.append_array(PackedInt32Array([i, i + 2, i + 1, i, i + 3, i + 2]))


# Flat card: centre of its lower edge, half width, height vector.
func card(o: Vector3, hw: Vector3, up: Vector3, uv: Rect2, mid: Vector3, s0: float, s1: float) -> void:
	var f := func(p: Vector3) -> Vector3: return ((p - mid).normalized() * 0.75 + Vector3(0, 0.5, 0)).normalized()
	var p := [o - hw, o + hw, o + hw + up, o - hw + up]
	_q(p[0], p[1], p[2], p[3], f.call(p[0]), f.call(p[1]), f.call(p[2]), f.call(p[3]), uv, s0, s1)


func trunk(path: Array, radii: Array, uv: Rect2, seg := 7, sway := 0.0) -> void:
	var base := v.size()
	var k := path.size()
	var ref := Vector3(1, 0, 0)
	var run := 0.0
	for r in k:
		var d: Vector3 = (path[mini(k - 1, r + 1)] - path[maxi(0, r - 1)]).normalized()
		ref = (ref - d * ref.dot(d)).normalized()
		var z := d.cross(ref)
		if r: run += (path[r] - path[r - 1]).length()
		for j in seg + 1:
			var a := float(j) / seg * TAU
			var o := ref * cos(a) + z * sin(a)
			v.append(path[r] + o * radii[r])
			n.append(o)
			c.append(Color(1, 1, 1, sway * r / (k - 1.0)))
			u.append(Vector2(uv.position.x + uv.size.x * j / seg, uv.position.y + uv.size.y * fposmod(run / 3.0, 1.0) * 0.98))
	for r in k - 1:
		for j in seg:
			var a := base + r * (seg + 1) + j
			var b := a + seg + 1
			idx.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b]))


func mesh(mat: Material) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, mat)
	return m


func conifer(h: float, spread: float, tiers: int, per: int, uv: Rect2, r: Rng) -> void:
	var bark := cell(3, 2)
	trunk([Vector3.ZERO, Vector3(0, h * 0.5, 0), Vector3(0, h * 0.96, 0)], [h * 0.0145, h * 0.009, h * 0.002], bark, 6)
	for t in tiers:
		var f := t / (tiers - 1.0)
		var y := lerpf(h * 0.13, h * 0.93, pow(f, 0.86))
		var len := (spread * pow(1.0 - f, 0.82) + h * 0.022) * (0.88 + r.f() * 0.22)
		var tw := t * 0.9 + r.f() * 0.6
		for k in per if t < tiers - 2 else per - 1:
			var a := tw + k * TAU / per + (r.f() - 0.5) * 0.35
			var o := Vector3(sin(a), 0, cos(a))
			var side := Vector3(o.z, 0, -o.x)
			var l := len * (0.76 + r.f() * 0.42)
			var drop := 0.3 + 0.26 * (1.0 - f) + r.f() * 0.3
			var yk := y + l * 0.16 + (r.f() - 0.5) * h * 0.03
			var root := Vector3(0, yk, 0)
			var tip := o * l * cos(drop) + Vector3(0, yk - l * sin(drop), 0)
			var w := l * (0.46 + r.f() * 0.12)
			var low := Vector3(0, -w * 0.62, 0)
			var nn := (o * 0.55 + Vector3(0, 0.75, 0)).normalized()
			# a bough is a little roof: two halves falling away from the stem
			var L := Rect2(uv.position, Vector2(uv.size.x * 0.5, uv.size.y))
			var R := Rect2(uv.position + Vector2(uv.size.x * 0.5, 0), Vector2(uv.size.x * 0.5, uv.size.y))
			var nl := (nn - side * 0.5).normalized()
			var nr := (nn + side * 0.5).normalized()
			_q(root - side * w * 0.9 + low, root, tip, tip - side * w * 0.9 + low, nl, nn, nn, nl, L, 0.15, 0.6 + 0.4 * f)
			_q(root, root + side * w * 0.9 + low, tip + side * w * 0.9 + low, tip, nn, nr, nr, nn, R, 0.15, 0.6 + 0.4 * f)
	for k in 2:
		var a := k * PI * 0.5
		card(Vector3(0, h * 0.86, 0), Vector3(cos(a), 0, sin(a)) * h * 0.022, Vector3(0, h * 0.15, 0), uv, Vector3(0, h * 0.8, 0), 0.6, 1.0)


func broadleaf(h: float, spread: float, count: int, r: Rng, low := 0.34, squash := 0.36, cells := [0, 1]) -> void:
	var bark := cell(3, 2)
	var fork := Vector3((r.f() - 0.5) * h * 0.05, h * low, (r.f() - 0.5) * h * 0.05)
	trunk([Vector3.ZERO, fork * 0.5 + Vector3(0.03, 0, 0), fork], [h * 0.026, h * 0.019, h * 0.017], bark, 7)
	var mid := Vector3(0, h * 0.62, 0)
	for k in 4:
		var a := k * TAU / 4.0 + r.f()
		var e := mid + Vector3(cos(a) * spread * 0.55, h * (0.02 + r.f() * 0.1), sin(a) * spread * 0.55)
		trunk([fork, fork.lerp(e, 0.5) + Vector3(0, h * 0.03, 0), e], [h * 0.013, h * 0.008, h * 0.003], bark, 5, 0.3)
	for k in count:
		var y := 1.0 - 2.0 * (k + 0.5) / count
		var rad := sqrt(1.0 - y * y)
		var a := k * 2.39996 + r.f() * 0.5
		var o := Vector3(cos(a) * rad, y, sin(a) * rad)
		var p := mid + Vector3(o.x * spread * 0.78, o.y * h * squash * 0.82, o.z * spread * 0.78) * (0.72 + r.f() * 0.34)
		var s := spread * (0.4 + r.f() * 0.16)
		var x := (o + Vector3(r.f() - 0.5, 0, r.f() - 0.5) * 0.6).cross(Vector3.UP).normalized()
		var up := x.cross(o).normalized()
		if up.y < 0.0: up = -up
		var uv := cell(cells[k % cells.size()], 2)
		card(p - up * s, x * s, up * s * 2.0, uv, mid, 0.5, 1.0)
		var z := o.lerp(Vector3.UP, 0.25).normalized()
		card(p - up * s * 0.9, z * s * 0.95, up * s * 1.8, uv, mid, 0.5, 1.0)


func palm(h: float, lean: float, r: Rng) -> void:
	var top := Vector3(lean, h * 0.72, lean * 0.3)
	var path := []
	var rad := []
	for k in 8:
		var t := k / 7.0
		path.append(Vector3(top.x * t * t, top.y * t, top.z * t * t))
		rad.append(lerpf(0.19, 0.11, pow(t, 0.6)) + (0.05 if k == 0 else 0.0))
	trunk(path, rad, cell(3, 2), 7, 0.35)
	var uv := cell(2, 2)
	for k in 13:
		var a := k * 2.39996
		var o := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-o.z, 0, o.x)
		var l := h * 0.33 * (0.85 + r.f() * 0.3)
		var rise := 0.95 - k / 13.0 * 1.25
		var p := top
		var dir := (o + Vector3(0, rise, 0)).normalized()
		for s in 4:
			var w0 := l * 0.2 * (0.7 if s == 0 else 1.0)
			var q := p + dir * l * 0.25
			dir = (dir + Vector3(0, -0.42 - 0.1 * s, 0)).normalized()
			var v0 := uv.position.y + uv.size.y * (1.0 - s * 0.25)
			var sag := Vector3(0, -w0 * 0.55, 0)
			var nn := (Vector3(0, 1, 0) + o * 0.25).normalized()
			var hw := uv.size.x * 0.5
			var rl := Rect2(uv.position.x, v0 - uv.size.y * 0.25, hw, uv.size.y * 0.25)
			var rr := Rect2(uv.position.x + hw, v0 - uv.size.y * 0.25, hw, uv.size.y * 0.25)
			var s0 := 0.4 + s * 0.15
			_q(p - side * w0 + sag, p, q, q - side * l * 0.2 + sag, (nn - side * 0.5).normalized(), nn, nn, (nn - side * 0.5).normalized(), rl, s0, s0 + 0.15)
			_q(p, p + side * w0 + sag, q + side * l * 0.2 + sag, q, nn, (nn + side * 0.5).normalized(), (nn + side * 0.5).normalized(), nn, rr, s0, s0 + 0.15)
			p = q


# Two crossed cards, 1 m wide and 1 m tall, for bushes and grass (`tall` = the tree pictures) .
static func cards(mat: Material, tall: bool) -> ArrayMesh:
	var f := Flora.new()
	var uv := Rect2(0.004, 0.004, 0.242, 0.492 if tall else 0.242)
	for k in 2:
		var a := k * PI * 0.5 + 0.4
		f.card(Vector3.ZERO, Vector3(cos(a), 0, sin(a)) * 0.5, Vector3(0, 1, 0), uv, Vector3(0, -0.6, 0), 0.0, 1.0)
	return f.mesh(mat)


# A patch of grass, 1 m wide and up to 1 m tall before its instance scales it, with two flower heads that most patches hide.
# What the channels mean is at the top of shaders/turf.gdshader.
static func turf(mat: Material, blades: int) -> ArrayMesh:
	var r := Rng.new(91)
	var vv := PackedVector3Array()
	var nn := PackedVector3Array()
	var uu := PackedVector2Array()
	var u2 := PackedVector2Array()
	var ix := PackedInt32Array()
	for k in blades + 2:
		var head := k >= blades
		var a := r.f() * TAU
		var at := Vector3(cos(a), 0, sin(a)) * sqrt(r.f()) * 0.5
		var turn := a + (r.f() - 0.5) * 2.0
		var lean := Vector3(cos(turn), 0, sin(turn)) * (0.1 + r.f() * 0.28)
		var y := lerpf(0.3, 1.0, pow(r.f(), 1.4)) if not head else 0.75 + 0.25 * r.f()
		var look := r.f() * PI
		var side := Vector3(cos(look), 0, sin(look))
		var rnd := r.f()
		var b := vv.size()
		if head:
			# a small upright diamond on a stalk of air; the blades round it hide that
			var top := at + lean + Vector3(0, y * 1.15, 0)
			vv.append_array(PackedVector3Array([top - Vector3(0, 0.12, 0), top, top, top + Vector3(0, 0.12, 0)]))
			nn.append_array(PackedVector3Array([side, side, -side, side]))
			uu.append_array(PackedVector2Array([Vector2(0, 1), Vector2(0.03, 1), Vector2(0.03, 1), Vector2(0, 1)]))
			ix.append_array(PackedInt32Array([b, b + 1, b + 2, b + 2, b + 1, b + 3]))
		else:
			var mid := at + lean * 0.3 + Vector3(0, y * 0.55, 0)
			vv.append_array(PackedVector3Array([at, at, mid, mid, at + lean + Vector3(0, y, 0)]))
			nn.append_array(PackedVector3Array([side, -side, side, -side, side]))
			uu.append_array(PackedVector2Array([Vector2(0.018, 0), Vector2(0.018, 0), Vector2(0.014, 0.55), Vector2(0.014, 0.55), Vector2(0, 1)]))
			ix.append_array(PackedInt32Array([b, b + 1, b + 2, b + 2, b + 1, b + 3, b + 2, b + 3, b + 4]))
		for i in vv.size() - b: u2.append(Vector2(rnd, 1.0 if head else 0.0))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vv
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_TEX_UV] = uu
	arr[Mesh.ARRAY_TEX_UV2] = u2
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat)
	return m


static func tree(kind: String, mat: Material, solid: Material) -> ArrayMesh:
	var r := Rng.new(hash(kind) & 0xffff)
	var f := Flora.new()
	match kind:
		"pine": f.conifer(15.0, 3.3, 16, 5, cell(0, 2), r)
		"spruce": f.conifer(12.0, 2.5, 15, 5, cell(2, 2), r)
		"oak": f.broadleaf(10.0, 4.4, 26, r, 0.34, 0.36, [1])
		"olive": f.broadleaf(5.6, 3.0, 17, r, 0.3, 0.32)
		"thorn": f.broadleaf(4.6, 2.7, 15, r, 0.4, 0.2, [0])
		"street": f.broadleaf(6.6, 2.1, 16, r, 0.42, 0.34)
		"street2": f.broadleaf(5.8, 1.9, 14, r, 0.4, 0.34)
		"palm": f.palm(9.0, 1.1, r)
		"palm2": f.palm(7.2, -0.8, r)
		"cactus", "cactus2": return _cactus(kind == "cactus2", r).mesh(solid)
	return f.mesh(mat)


static func _cactus(small: bool, r: Rng) -> Geo:
	var g := Geo.new()
	g.paint(0.09, 0.17, 0.06, 0.85, 0.0, Geo.Mode.PLAIN, 0.6)
	var h := 3.9 if small else 5.1
	g.tube(Vector3(0, -0.3, 0), Vector3(0.05, h, 0), [0.24, 0.29, 0.3, 0.27, 0.1], 11)
	for s: float in [1.0, -1.0]:
		var y := h * (0.36 + r.f() * 0.14)
		var o := Vector3(s, 0, (r.f() - 0.5) * 0.7).normalized() * (0.85 if small else 1.05)
		var up := h * (0.28 + r.f() * 0.14)
		g.sweep([Vector3(0, y, 0), Vector3(o.x * 0.6, y + 0.02, o.z * 0.6), Vector3(o.x * 0.92, y + 0.16, o.z * 0.92), Vector3(o.x, y + 0.5, o.z), Vector3(o.x, y + up, o.z), Vector3(o.x, y + up + 0.14, o.z)], [0.16, 0.18, 0.19, 0.19, 0.17, 0.05], 9)
	return g


# Bake the atlas of one biome: paint the leaves, then photograph the trees made from them into the top half.
static func bake(lab: TexLab, biome: String, seed_: int, size: int) -> Image:
	var im: Image = await lab.shot(Paint.flora(biome, seed_, size), size, size, true)
	im.convert(Image.FORMAT_RGBA8)
	im.fix_alpha_edges()
	im.generate_mipmaps()
	var mat := ShaderMaterial.new()
	mat.shader = Mats.shader("flora")
	mat.set_shader_parameter("t_atlas", ImageTexture.create_from_image(im))
	var solid := ShaderMaterial.new()
	solid.shader = Mats.shader("solid")
	im.clear_mipmaps()
	for s: Array in SPECIES[biome]:
		var pic: Image = await _photo(lab, tree(s[0], mat, solid), s[2], s[3], size / 4, size / 2)
		im.blit_rect(pic, Rect2i(0, 0, size / 4, size / 2), Vector2i(s[1] * size / 4, 0))
	im.fix_alpha_edges()
	im.generate_mipmaps()
	return im


static func _photo(lab: TexLab, m: ArrayMesh, w: float, h: float, pw: int, ph: int) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(maxi(16, int(ph * 2 * w / h)), ph * 2)
	vp.own_world_3d = true
	vp.world_3d = World3D.new()
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = 0.62
	we.environment = e
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-1.1, 0.5, 0)
	sun.light_energy = 0.16
	vp.add_child(sun)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = m
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	mm.set_instance_color(0, Color.WHITE)
	mm.set_instance_custom_data(0, Color(0, 0, 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	vp.add_child(mi)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = h * 1.02
	cam.position = Vector3(0, h * 0.5, 40)
	cam.far = 90
	vp.add_child(cam)
	lab.add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	vp.queue_free()
	im.convert(Image.FORMAT_RGBA8)
	im.fix_alpha_edges()
	im.resize(pw, ph, Image.INTERPOLATE_LANCZOS if im.get_width() > pw else Image.INTERPOLATE_BILINEAR)
	return im
