# Lays out one 60 m stretch of roadside. Everything comes from the track seed and the chunk number, so a chunk looks the same
# every time it streams in. Runs on worker threads: it only fills arrays, world.gd turns them into MultiMeshes.
class_name ChunkBuild
extends RefCounted

const ROWS := 20
const LEN := 60.0


# Instances of one kind of thing: a transform, then 4 floats of custom data (and a colour before them where the shader wants one).
class Lot:
	var b := PackedFloat32Array()
	var n := 0

	func put(bs: Basis, o: Vector3, c: Color) -> void:
		b.append_array(PackedFloat32Array([bs.x.x, bs.y.x, bs.z.x, o.x, bs.x.y, bs.y.y, bs.z.y, o.y, bs.x.z, bs.y.z, bs.z.z, o.z, c.r, c.g, c.b, c.a]))
		n += 1

	func put2(bs: Basis, o: Vector3, t: Color, c: Color) -> void:
		b.append_array(PackedFloat32Array([bs.x.x, bs.y.x, bs.z.x, o.x, bs.x.y, bs.y.y, bs.z.y, o.y, bs.x.z, bs.y.z, bs.z.z, o.z, t.r, t.g, t.b, t.a, c.r, c.g, c.b, c.a]))
		n += 1


# A strip of road, pavement or shoulder.
class Strip:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var i := PackedInt32Array()

	func p(a: Vector3, nn: Vector3, uv: Vector2, col := Color.WHITE, tx := Vector3.ZERO) -> int:
		v.append(a)
		n.append(nn)
		u.append(uv)
		c.append(col)
		if tx != Vector3.ZERO: t.append_array(PackedFloat32Array([tx.x, tx.y, tx.z, 1.0]))
		return v.size() - 1

	func quad(a: int, b: int, d: int, e: int) -> void: i.append_array(PackedInt32Array([a, b, d, a, d, e]))

	func arrays() -> Array:
		if v.is_empty(): return []
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TEX_UV] = u
		a[Mesh.ARRAY_COLOR] = c
		if not t.is_empty(): a[Mesh.ARRAY_TANGENT] = t
		a[Mesh.ARRAY_INDEX] = i
		return a


var ci: int
var track: Track
var def: Dictionary
var tier: Dictionary
var r: Rng
var cache := {}                 # lattice heights, private to this thread
var lots := {}
var road := Strip.new()
var edge := Strip.new()
var obstacles: Array[Vector3] = []
var junction := Vector4(-999, 0, 0, 0)
var lamps: Array[Vector3] = []
var zone := false
var zones: Array[Vector2]
var s0: float
var i0: int
var rows: int                    # 20, fewer at the very end of the road

var _p: Array[Vector3] = []      # per row: centre, horizontal forward, horizontal right, banked right, up
var _f: Array[Vector3] = []
var _r: Array[Vector3] = []
var _b: Array[Vector3] = []
var _u: Array[Vector3] = []


func _init(tr: Track, i: int, q: Dictionary, zs: Array[Vector2]) -> void:
	track = tr
	def = tr.def
	ci = i
	tier = q
	zones = zs
	r = Rng.new(int(def.seed) * 131 + i * 7919 + 17)


static func count(tr: Track) -> int: return int(ceilf((tr.n - 1) / float(ROWS)))


# Cross streets come every few chunks, always in the middle of one, never at the start, the finish or a barrier zone.
static func junction_at(tr: Track, i: int, zs: Array[Vector2]) -> bool:
	var city: bool = tr.def.city
	var every := 4 if city else 9
	if i < 6 or i % every != (int(tr.def.seed) >> 3) % every: return false
	var a := i * LEN
	if a > tr.finish - 160.0: return false
	for z in zs:
		if a + LEN > z.x - 10.0 and a < z.y + 10.0: return false
	return true


func lot(k: String) -> Lot:
	var l: Lot = lots.get(k)
	if l == null:
		l = Lot.new()
		lots[k] = l
	return l


# Banked road plane / open ground, `k` = row in this chunk (fractions allowed), `x` = metres right of the centre line.
func _row(k: float, a: Array[Vector3]) -> Vector3:
	var i := clampi(int(k), 0, a.size() - 2)
	return a[i].lerp(a[i + 1], k - i)


func pt(k: float, x: float) -> Vector3: return _row(k, _p) + _row(k, _b) * x


func gpt(k: float, x: float) -> Vector3:
	var q := _row(k, _p) + _row(k, _r) * x
	q.y = track.height_at(q.x, q.z, cache)
	return q


# +X towards the road for something standing on side `sg` (1 = right, -1 = left).
func face(k: float, sg: float, yaw := 0.0) -> Basis:
	var f := _row(k, _f).normalized()
	var b := Basis(Vector3(f.z, 0, -f.x) * sg, Vector3.UP, f * sg)
	return b * Basis(Vector3.UP, yaw) if yaw != 0.0 else b


func box(kind: String, b: Basis, o: Vector3, size: Vector3, c: Color) -> void:
	lot(kind).put(Basis(b.x * size.x, b.y * size.y, b.z * size.z), o, c)


func hit(k: float, x: float, rad: float) -> void:
	obstacles.append(Vector3(s0 + k * Track.STEP, x, rad))


# A picture, `w` x `h` metres, facing `n`.
func picture(o: Vector3, n: Vector3, w: float, h: float, uv: Color, tint := Color(1, 1, 1, 0), up := Vector3.UP) -> void:
	var x := up.cross(n).normalized()
	lot("print").put2(Basis(x * w, up * h, n), o, tint, uv)


func in_zone(s: float) -> bool:
	for z in zones:
		if s >= z.x and s < z.y: return true
	return false


func run() -> ChunkBuild:
	i0 = ci * ROWS
	s0 = i0 * Track.STEP
	rows = mini(ROWS, track.n - 1 - i0)
	for k in rows + 2:
		var i := mini(track.n - 1, i0 + k) * 3
		var f := Vector3(track.T[i], 0, track.T[i + 2]).normalized()
		_p.append(Vector3(track.P[i], track.P[i + 1], track.P[i + 2]))
		_f.append(f)
		_r.append(Vector3(-f.z, 0, f.x))
		_b.append(Vector3(track.R[i], track.R[i + 1], track.R[i + 2]))
		_u.append(Vector3(track.Up[i], track.Up[i + 1], track.Up[i + 2]))
	if rows == ROWS and junction_at(track, ci, zones): junction = Vector4(fmod(s0, 120.0) + 30.0, 6.0 if def.city else 3.6, 0, 0)
	_surface()
	if def.city: _city()
	else: _country()
	_race_day()
	return self


# ------------------------------------------------------------- pavement
func _surface() -> void:
	var gravel: Color = track.pal.gravel
	var city: bool = def.city
	var sq := func(c: Color, a: float) -> Color: return Color(sqrt(clampf(c.r, 0, 1)), sqrt(clampf(c.g, 0, 1)), sqrt(clampf(c.b, 0, 1)), a)
	var uv0 := fmod(s0, 120.0)
	var open := junction.y > 0.0
	for k in rows + 1:
		var a := _p[k] - _b[k] * Track.RH
		var b := _p[k] + _b[k] * Track.RH
		var v := uv0 + k * Track.STEP
		road.p(a, _u[k], Vector2(-Track.RH, v), Color.WHITE, _b[k])
		road.p(_p[k], _u[k], Vector2(0, v), Color.WHITE, _b[k])
		road.p(b, _u[k], Vector2(Track.RH, v), Color.WHITE, _b[k])
		if k < rows:
			var q := k * 3
			road.quad(q, q + 3, q + 4, q + 1)
			road.quad(q + 1, q + 4, q + 5, q + 2)
	for sg: float in [-1.0, 1.0]:
		var prev := -1
		for k in rows + 1:
			var e := _p[k] + _b[k] * Track.RH * sg
			var v := uv0 + k * Track.STEP
			var cols: Array[int] = []
			if city:
				var c1: Color = sq.call(gravel * 1.35, 0.0)
				var c2: Color = sq.call(gravel * 0.92, 0.0)
				var h := _r[k] * sg
				var o := e + h * 7.4 + Vector3(0, 0.16, 0)
				var kt := e + h * 0.16 + Vector3(0, 0.16, 0)
				cols = [edge.p(e - Vector3(0, 0.02, 0), -h, Vector2(sg * 5.5, v), c1), edge.p(e + Vector3(0, 0.15, 0), (Vector3.UP * 0.4 - h).normalized(), Vector2(sg * 5.5, v), c1),
					edge.p(kt, Vector3.UP, Vector2(sg * 5.66, v), c1), edge.p(kt, Vector3.UP, Vector2(sg * 5.66, v), c2), edge.p(o, Vector3.UP, Vector2(sg * 12.9, v), c2)]
			else:
				var o := gpt(k, sg * Track.SH)
				var tc := track.terrain_color(o.x, o.z, o.y, 1.0)
				var jt := 0.88 + (((i0 + k) * 7919) % 13) / 13.0 * 0.2
				var m := e.lerp(o, 0.42) - Vector3(0, 0.03, 0)
				cols = [edge.p(e - Vector3(0, 0.01, 0), _u[k], Vector2(sg * 5.5, v), sq.call(gravel * 1.12, 0.0)), edge.p(m, Vector3.UP, Vector2(sg * 7.2, v), sq.call((gravel * 0.8 * jt).lerp(tc, 0.3), 0.2)),
					edge.p(o - Vector3(0, 0.04, 0), Vector3.UP, Vector2(sg * 9.5, v), sq.call(gravel.lerp(tc, 0.85), 0.85))]
			var gap := open and city and k > 8 and k <= 12
			if prev >= 0 and not gap:
				for j in cols.size() - 1:
					if city and j == 2: continue
					var a := prev + j
					var b := cols[j]
					if sg > 0.0: edge.quad(a, b, b + 1, a + 1)
					else: edge.quad(a, a + 1, b + 1, b)
			prev = cols[0]
	if open: _cross_street()


# The side road itself, both ways, then what blocks it for the race.
func _cross_street() -> void:
	var hw := junction.y
	var city: bool = def.city
	var g: Color = track.pal.gravel
	for sg: float in [-1.0, 1.0]:
		if def.sea and sg < 0.0: continue
		var c := Color(0.062, 0.063, 0.067) if city else Color(0.075, 0.073, 0.07).lerp(g, 0.25)
		c = Color(sqrt(c.r), sqrt(c.g), sqrt(c.b), 0.0)
		var prev := -1
		var far := 84.0
		var x := Track.RH - 0.05
		while x <= far:
			var a: Vector3
			var b: Vector3
			var m := _row(10.0, _p) + _row(10.0, _r) * (x * sg)
			var along := _row(10.0, _f)
			if city or x < Track.SH:
				a = pt(10.0 - hw / 3.0, x * sg) if x < 6.0 else m - along * hw + Vector3(0, _row(10.0, _b).y * 5.5 * sg, 0)
				b = pt(10.0 + hw / 3.0, x * sg) if x < 6.0 else m + along * hw + Vector3(0, _row(10.0, _b).y * 5.5 * sg, 0)
				a.y -= 0.015
				b.y -= 0.015
			else:
				a = m - along * hw
				b = m + along * hw
				var y := maxf(track.height_at(a.x, a.z, cache), maxf(track.height_at(b.x, b.z, cache), track.height_at(m.x, m.z, cache))) + 0.1
				a.y = y
				b.y = y
			var q := edge.p(a, Vector3.UP, Vector2(40, x), c)
			edge.p(b, Vector3.UP, Vector2(40, x), c)
			if prev >= 0:
				if sg > 0.0: edge.quad(prev, prev + 1, q + 1, q)
				else: edge.quad(prev, q, q + 1, prev + 1)
			prev = q
			x += 4.0 if x < 14.0 else 7.0
		if city:              # kerb returns so the pavement does not end in mid-air
			for e: float in [-1.0, 1.0]:
				var bb := face(10.0, sg)
				box("cube", bb, pt(10.0 + e * 2.05, sg * 9.2) + Vector3(0, 0.02, 0), Vector3(7.4, 0.28, 0.3), Color(g.r * 1.3, g.g * 1.3, g.b * 1.3, 0))


# ------------------------------------------------------------------ city
func _city() -> void:
	var open := junction.y > 0.0
	var night: bool = def.night
	# lamps: right side at 15 m, left side at 45 m, the places the road shader lights (shaders/common.gdshaderinc)
	for q: Array in [[5.0, 1.0], [15.0, -1.0]]:
		var o := pt(q[0], q[1] * 6.35) + Vector3(0, 0.16, 0)
		if rows < ROWS: continue
		lot("lamp").put(face(q[0], q[1]), o, Color(1, 1, 1, 0))
		var head := pt(q[0], q[1] * 3.7) + Vector3(0, 8.15, 0)
		lamps.append(head)
		if night: lot("halo").put(Basis.from_scale(Vector3.ONE * 3.2), head, Color(1.0, 0.62, 0.3, 0.7))
	for sg: float in [-1.0, 1.0]:
		_block(sg, 0.0, 30.0 - junction.y - 0.6 if open else LEN, open)
		if open: _block(sg, 30.0 + junction.y + 0.6, LEN, open)
		_pavement(sg, open)
		if open: _corner(sg)


# Buildings along one side between two points, filling the length exactly so neighbours always meet.
func _block(sg: float, from: float, to: float, open: bool) -> void:
	var night: bool = def.night
	var s := from
	var left := to - from
	var cnt := maxi(1, int(round(left / (13.0 + r.f() * 6.0))))
	var cuts: Array[float] = []
	var sum := 0.0
	for i in cnt:
		var w := 0.72 + r.f() * 0.56
		cuts.append(w)
		sum += w
	for i in cnt:
		var w := cuts[i] / sum * left
		var k := (s + w * 0.5) / 3.0
		var tall := r.f() < 0.2
		var glass := r.f() < (0.55 if tall else 0.12)
		var sh := 3.5 + r.f() * 0.6
		var floors := 9 + r.i(9) if tall else 3 + r.i(5)
		var h := sh * floors + 1.0
		var depth := 15.0 + r.f() * 4.0
		var b := face(k, sg)
		var y := _row(k, _p).y - 0.4
		var front := Track.RH + 7.4 + (r.f() * 0.5)
		var c := _row(k, _p) + _row(k, _r) * sg * (front + depth * 0.5)
		c.y = y
		var bricks := [Color(0.2, 0.072, 0.045), Color(0.25, 0.12, 0.075), Color(0.13, 0.062, 0.05), Color(0.24, 0.19, 0.14), Color(0.3, 0.26, 0.21), Color(0.15, 0.13, 0.125), Color(0.26, 0.1, 0.05)]
		var wall: Color = bricks[r.i(bricks.size())] if not glass else Color(0.05, 0.06, 0.075)
		wall = Color(wall.r * (0.8 + r.f() * 0.4), wall.g * (0.8 + r.f() * 0.4), wall.b * (0.8 + r.f() * 0.4), 1.0 if glass else 0.0)
		var lit := (0.24 + r.f() * 0.3) if night else 0.05
		lot("facade").put2(Basis(b.x * depth, b.y * h, b.z * (w + 0.02)), c, wall, Color(r.f(), lit, sh, 1.7 + r.f() * 0.5 if glass else 2.3 + r.f() * 0.9))
		var stone := Color(0.2, 0.19, 0.17, 0) if not glass else Color(0.06, 0.065, 0.07, 0)
		var fx := c + b.x * (depth * 0.5)
		if not glass:
			box("cube", b, fx + Vector3(0, h - 0.1, 0) - b.x * 0.05, Vector3(0.7, 0.55, w + 0.1), stone)
			box("cube", b, fx + Vector3(0, h - 0.75, 0) - b.x * 0.12, Vector3(0.45, 0.22, w + 0.04), stone)
		box("cube", b, fx + Vector3(0, sh + 0.25 + 0.4, 0) - b.x * 0.05, Vector3(0.42, 0.3, w + 0.02), stone)
		# roof clutter
		if not tall and r.f() < 0.35: lot("tank").put(b, c + Vector3(0, h, 0) + b.z * (r.f() - 0.5) * w * 0.5 + b.x * 2.0, Color(1, 1, 1, 0))
		for q in r.i(3): box("cube", b, c + Vector3(0, h + 0.6, 0) + b.z * (r.f() - 0.5) * w * 0.7 + b.x * (r.f() * 5.0), Vector3(1.4 + r.f(), 1.3, 1.6 + r.f()), Color(0.14, 0.145, 0.15, 0))
		# ground floor
		var mods := int(w / 5.0)
		var cell := r.i(6)
		for q in mods:
			var z := (q + 0.5) / mods - 0.5
			var o := fx + b.x * 0.06 + b.z * z * w + Vector3(0, 0.4 + 0.16 + sh * 0.5 - 0.1, 0)
			var bright := r.f() < 0.72
			picture(o, b.x, minf(4.6, w / mods - 0.4), sh, Paint.uv_shop((cell + q) % 6), Color(1, 1, 1, (0.42 if night else 0.05) if bright else 0.02))
			if r.f() < 0.45:
				var ac: Color = [Color(0.35, 0.03, 0.03), Color(0.03, 0.14, 0.07), Color(0.03, 0.06, 0.2), Color(0.25, 0.12, 0.02)][r.i(4)]
				lot("awning").put(b, fx + b.x * 0.05 + b.z * z * w + Vector3(0, 3.0, 0), Color(ac.r, ac.g, ac.b, 0))
		if not glass and floors > 3 and r.f() < 0.4:
			var z := (r.f() - 0.5) * (w - 6.0)
			for q in mini(floors - 2, 5): lot("escape").put(b, fx + b.z * z + Vector3(0, 0.4 + sh * (q + 1.0) + 0.6, 0), Color(1, 1, 1, 0))
		# neon: blade signs hung out over the pavement, square to the traffic
		if r.f() < (0.6 if night else 0.35):
			var cellN := r.i(12)
			var nw := 2.3 + r.f() * 1.1
			var nh := nw * 0.56
			var ny := 5.4 + r.f() * minf(7.0, h - 9.0)
			var f := b.z * sg
			var o := fx + b.x * (nw * 0.5 + 0.35) + b.z * (r.f() - 0.5) * (w - 2.0) + Vector3(0, ny, 0)
			for e: float in [-1.0, 1.0]: picture(o + f * 0.09 * e, f * e, nw, nh, Paint.uv_neon(cellN), Color(1, 1, 1, 0.62 if night else 0.3))
			box("cube", b, o, Vector3(nw + 0.08, nh + 0.08, 0.15), Color(0.02, 0.02, 0.025, 0))
			for e: float in [-0.3, 0.3]: box("cube", b, o - b.x * (nw * 0.5 + 0.2) + Vector3(0, e * nh, 0), Vector3(0.5, 0.05, 0.05), Color(0.05, 0.05, 0.055, 0))
			var nc := Color(Paint.NEON_COLS[cellN % 6]).srgb_to_linear()
			if night: lot("halo").put(Basis.from_scale(Vector3.ONE * nw * 1.9), o, Color(nc.r, nc.g, nc.b, 0.4))
		s += w
	# the towers behind
	var z2 := from
	while z2 < to - 6.0 and not (open and absf(z2 - 30.0) < 8.0):
		var w := 16.0 + r.f() * 14.0
		w = minf(w, to - z2)
		var k := (z2 + w * 0.5) / 3.0
		var h := 34.0 + r.f() * 38.0 if r.f() < 0.65 else 72.0 + r.f() * 70.0
		var b := face(k, sg)
		var d := 40.0 + r.f() * 14.0
		var c := _row(k, _p) + _row(k, _r) * sg * d
		if absf(c.x - track.road_x_at(c.z)) > 26.0:
			c.y = _row(k, _p).y - 0.6
			var glass := r.f() < 0.6
			var g := 0.7 + r.f() * 0.6
			var wall := Color(0.05 * g, 0.06 * g, 0.075 * g, 1.0) if glass else Color(0.16 * g, 0.13 * g, 0.11 * g, 0.0)
			lot("facade").put2(Basis(b.x * 20.0, b.y * h, b.z * (w - 1.0)), c, wall, Color(r.f(), 0.3 if night else 0.05, 3.6, 1.9 if glass else 2.6))
		z2 += w


func _pavement(sg: float, open: bool) -> void:
	var up := Vector3(0, 0.16, 0)
	var white := Color(1, 1, 1, 0)
	var k := 1.5 + r.f()
	while k < rows - 0.5:
		var clear := not open or absf(k - 10.0) > 3.4
		if clear and not zone_at(k):
			var p := pt(k, sg * 7.0) + up
			var roll := r.f()
			var lamp_near := absf(k - (5.0 if sg > 0.0 else 15.0)) < 1.0
			if roll < 0.42 and not lamp_near:
				var kind: String = ["street", "street2"][r.i(2)]
				var t := 0.62 + r.f() * 0.25
				lot("pit").put(face(k, sg), pt(k, sg * 8.0) + up, white)
				lot("t_" + kind).put2(face(k, sg, r.f() * TAU).scaled(Vector3.ONE * (0.85 + r.f() * 0.4)), pt(k, sg * 8.0) + up, Color(t, t * (0.92 + r.f() * 0.12), t * 0.95, 1), Color(0, 0, 0.1, r.f()))
				hit(k, sg * 8.0, 0.3)
			elif roll < 0.5: lot("hydrant").put(face(k, sg), p, white); hit(k, sg * 7.0, 0.25)
			elif roll < 0.62: lot("bin").put(face(k, sg), p + _row(k, _r) * sg * 0.4, white); hit(k, sg * 7.4, 0.3)
			elif roll < 0.74: lot("bench").put(face(k, sg), p + _row(k, _r) * sg * 1.0, white); hit(k, sg * 8.0, 0.5)
			elif roll < 0.8 and not open: lot("shelter").put(face(k, sg), p + _row(k, _r) * sg * 0.6, white); hit(k, sg * 7.6, 1.2)
			else:              # people walking home
				for q in 1 + r.i(2):
					var c := 0.55 + r.f() * 0.4
					var hh := 1.62 + r.f() * 0.25
					picture(pt(k + r.f() * 0.6, sg * (8.6 + r.f() * 3.0)) + up + Vector3(0, hh * 0.5, 0), _row(k, _f) * -1.0, hh * 0.5, hh, Paint.uv_person(r.i(16)), Color(c, c, c, 0))
		k += 2.2 + r.f() * 2.0


func _corner(sg: float) -> void:
	var white := Color(1, 1, 1, 1)
	var up := Vector3(0, 0.16, 0)
	var k := 10.0 - (junction.y + 1.0) / 3.0 * sg          # each side's lights stand before the crossing for its own traffic
	lot("signal").put(face(k, sg), pt(k, sg * 6.5) + up, white)
	hit(k, sg * 6.5, 0.2)
	var b := face(10.0, sg)
	for e in 4:                # concrete blocks and a board across the mouth of the side street
		var z := (e - 1.5) * 3.02
		lot("barrier").put(b, _row(10.0, _p) + _row(10.0, _r) * sg * 9.4 + _row(10.0, _f) * z + Vector3(0, _row(10.0, _b).y * 5.5 * sg, 0), Color(1, 1, 1, 0) if e % 2 else Color(1.7, 0.5, 0.25, 0))
		hit(10.0 + z / 3.0, sg * 9.4, 0.9)
	var o := _row(10.0, _p) + _row(10.0, _r) * sg * 9.2
	picture(o + Vector3(0, 1.55, 0), b.x, 3.0, 1.3, Paint.uv_ad(6), Color(1, 1, 1, 0.08))
	for e: float in [-1.3, 1.3]: box("bit", b, o - b.x * 0.05 + b.z * e + Vector3(0, 0.8, 0), Vector3(0.07, 2.2, 0.07), Color(0.1, 0.1, 0.1, 0))
	# whoever closed the road is parked across it, lights going
	lot("police").put(face(10.0, sg, 0.4 - 0.8 * r.f() + PI * 0.5), o + _row(10.0, _r) * sg * 6.0, Color(0.75, 0.75, 0.78, 0))
	lot("halo").put(Basis.from_scale(Vector3.ONE * 2.6), o + _row(10.0, _r) * sg * 6.0 + Vector3(0, 1.6, 0), Color(0.35, 0.1, 1.0, 0.35))
	for e: float in [-2.6, 2.9]: lot("cone").put(b, o - _row(10.0, _r) * sg * 1.6 + _row(10.0, _f) * e, Color(1, 1, 1, 0))
	# close the view down the street
	var far := _row(10.0, _p) + _row(10.0, _r) * sg * 92.0 - Vector3(0, 1, 0)
	if absf(far.x - track.road_x_at(far.z)) > 40.0:
		lot("facade").put2(Basis(b.x * 14.0, b.y * (24.0 + r.f() * 30.0), b.z * 34.0), far, Color(0.16, 0.09, 0.07, 0), Color(r.f(), 0.35, 3.6, 2.8))
	for e: float in [-1.0, 1.0]:
		var side := _row(10.0, _p) + _row(10.0, _r) * sg * 54.0 + _row(10.0, _f) * e * 16.5 - Vector3(0, 0.5, 0)
		lot("facade").put2(Basis(b.x * 40.0, b.y * (13.0 + r.f() * 16.0), b.z * 17.0), side, Color(0.2 * r.rng(0.6, 1.2), 0.1, 0.07, 0), Color(r.f(), 0.35 if def.night else 0.05, 3.6, 2.8))


func zone_at(k: float) -> bool: return in_zone(s0 + k * Track.STEP)


# --------------------------------------------------------------- country
const TREE_NEAR := 46.0          # trees closer to the road than this are 3D up close


func _plant(kinds: Array, k: float, sg: float, dmin: float, dmax: float, pw: float, sc0: float, sc1: float, obstacle: float) -> void:
	var d := dmin + (dmax - dmin) * pow(r.f(), pw)
	var q := _row(k, _p) + _row(k, _r) * d * sg
	if absf(q.x - track.road_x_at(q.z)) < (dmin - 1.0) * 1.7 and track.road_dist(q.x, q.z) < dmin - 4.0: return
	if junction.y > 0.0 and absf(k - 10.0) * 3.0 < junction.y + 3.4 and d < 90.0: return
	q.y = track.height_at(q.x, q.z, cache)
	if def.sea and q.y < 2.4: return
	var sp: Array = kinds[r.i(kinds.size())]
	var s := lerpf(sc0, sc1, r.f())
	var t := 0.7 + r.f() * 0.4
	var tint := Color(t * (0.94 + r.f() * 0.14), t * (0.94 + r.f() * 0.1), t * (0.86 + r.f() * 0.14), 1)
	q.y -= 0.15
	var yaw := r.f() * TAU
	var b := Basis(Vector3.UP, yaw).scaled(Vector3(s * (0.9 + r.f() * 0.2), s, s * (0.9 + r.f() * 0.2)))
	var near := d < TREE_NEAR
	if near:
		if sp[4] == 0.0: lot("t_" + sp[0]).put(b, q, Color(tint.r * 1.25, tint.g * 1.25, tint.b * 1.25, 0))
		else: lot("t_" + sp[0]).put2(b, q, tint, Color(0, 0, sp[4], r.f()))
	lot("far0" if near else "far1").put2(Basis(b.x * sp[2], b.y * sp[3], b.z * sp[2]), q, tint, Color(sp[1] * 0.25, 0, 0, r.f()))
	if obstacle > 0.0 and d < 20.0: hit(k, d * sg, obstacle)


# Bushes and grass. cell = column in the bottom row of the atlas.
func _bush(cell: int, k: float, sg: float, dmin: float, dmax: float, pw: float, h0: float, h1: float, wide: float, kind := "card") -> void:
	var d := dmin + (dmax - dmin) * pow(r.f(), pw)
	if junction.y > 0.0 and absf(k - 10.0) * 3.0 < junction.y + 1.2: return
	var q := _row(k, _p) + _row(k, _r) * d * sg
	q.y = track.height_at(q.x, q.z, cache) - 0.05
	if def.sea and q.y < 2.0: return
	var h := lerpf(h0, h1, r.f())
	var t := 0.68 + r.f() * 0.46
	lot(kind).put2(Basis(Vector3.UP, r.f() * TAU).scaled(Vector3(h * wide, h, h * wide)), q, Color(t, t * (0.93 + r.f() * 0.12), t * 0.94, 1), Color(cell * 0.25, 0.75, 0.05 + h * 0.03, r.f()))


func _boulder(k: float, sg: float, dmin: float, dmax: float, s0_: float, s1: float) -> void:
	var d := dmin + (dmax - dmin) * pow(r.f(), 1.5)
	var q := _row(k, _p) + _row(k, _r) * d * sg
	if absf(q.x - track.road_x_at(q.z)) < 14.0 and track.road_dist(q.x, q.z) < dmin - 3.0: return
	if junction.y > 0.0 and absf(k - 10.0) * 3.0 < junction.y + 4.0: return
	q.y = track.height_at(q.x, q.z, cache)
	if def.sea and q.y < 0.6: return
	var s := lerpf(s0_, s1, pow(r.f(), 2.0))
	q.y -= s * 0.22
	var c: Color = track.pal.rock.lerp(track.pal.rock2, r.f()) * (0.75 + r.f() * 0.4)
	c.a = 0.0
	lot("rock%d" % r.i(2)).put(Basis.from_euler(Vector3(r.f() * 0.5, r.f() * TAU, r.f() * 0.5)).scaled(Vector3(s * (0.8 + r.f() * 0.6), s * (0.6 + r.f() * 0.5), s * (0.8 + r.f() * 0.6))), q, c)
	if d < 18.0: hit(k, d * sg, s * 0.7)


func _country() -> void:
	var biome: String = def.biome
	var kinds: Array = Flora.SPECIES[biome].map(func(a: Array) -> Array: return [a[0], a[1], a[2], a[3], a[4]])
	var grass: int = tier.grass
	var open := junction.y > 0.0
	var white := Color(1, 1, 1, 0)
	for kk in rows:
		var i := i0 + kk
		var s := i * Track.STEP
		var k := kk + r.f()
		var bend := track.curv[i]
		zone = in_zone(s)
		var clear := 18.0 if zone else 11.0
		for sg: float in [-1.0, 1.0]:
			if biome == "forest":
				if r.f() < 0.95: _plant(kinds, k, sg, clear, 150.0, 2.0, 0.72, 1.35, 0.4)
				if r.f() < 0.55: _plant(kinds.slice(0, 2), k, sg, clear, 90.0, 1.3, 0.6, 1.2, 0.4)
				if r.f() < 0.42: _bush(0, k, sg, clear - 2.0, 40.0, 1.6, 1.0, 2.4, 1.15)
				if r.f() < 0.2: _bush(1, k, sg, clear - 2.5, 34.0, 1.6, 0.8, 1.5, 1.1)
				if r.f() < 0.05: _boulder(k, sg, 11.0, 60.0, 0.6, 2.4)
			elif biome == "coast":
				if sg < 0.0:
					if r.f() < 0.14: _bush(0, k, sg, 8.2, 14.0, 1.0, 0.7, 1.4, 1.1)
				else:
					if r.f() < 0.2: _plant(kinds.slice(0, 2), k, sg, clear, 90.0, 1.4, 0.8, 1.3, 0.35)
					if r.f() < 0.24: _plant(kinds.slice(2), k, sg, clear + 2.0, 140.0, 1.2, 0.8, 1.5, 0.4)
					if r.f() < 0.55: _bush(0, k, sg, 9.0, 80.0, 1.5, 0.9, 2.4, 1.15)
					if r.f() < 0.25: _bush(1, k, sg, 8.4, 60.0, 1.5, 0.7, 1.4, 1.1)
					if r.f() < 0.05: _boulder(k, sg, 11.0, 70.0, 0.6, 3.0)
			elif biome == "desert":
				if r.f() < 0.15: _plant(kinds.slice(0, 2), k, sg, clear, 110.0, 1.4, 0.65, 1.3, 0.3)
				if r.f() < 0.05: _plant(kinds.slice(2), k, sg, clear + 2.0, 120.0, 1.3, 0.8, 1.3, 0.35)
				if r.f() < 0.55: _bush(r.i(2), k, sg, 8.0, 110.0, 1.5, 0.6, 1.7, 1.2)
				if r.f() < 0.13: _boulder(k, sg, 11.0, 110.0, 0.5, 4.2)
			for q in grass:
				if def.sea and sg < 0.0 and q > 0: break
				if r.f() < (0.5 if biome == "desert" else 0.92): _bush(2 if r.f() < 0.75 else 3, kk + r.f(), sg, 7.4, 30.0 + 14.0 * q, 1.7, 0.3, 0.85 if biome != "desert" else 0.6, 1.25, "grass")
		if (sg_guard() != 0.0) and not (open and sg_guard() > 0.0 and absf(kk + 0.5 - 10.0) * 3.0 < junction.y + 1.5): _rail(kk)
		if kk % 8 == 0 and not (open and absf(kk - 10.0) < 3.0):
			for sg: float in [-1.0, 1.0]:
				if sg == sg_guard(): continue
				lot("post").put(face(kk, sg) if sg > 0.0 else face(kk, 1.0), pt(kk, sg * (Track.RH + 0.85)), Color(1.0, 0.16, 0.06, 0) if sg > 0.0 else Color(0.85, 0.85, 0.75, 0))
		_bend(kk, i, bend)
		if (biome == "desert" or biome == "coast") and i % 16 == 0: _pole(kk, i)
		if i % 230 == 60:
			var p := pt(kk, Track.RH + 2.3)
			picture(p + Vector3(0, 1.95, 0), -_f[kk], 0.86, 0.86, Paint.uv_sign(2), Color(1, 1, 1, 0.06))
			box("bit", face(kk, 1.0), p + _f[kk] * 0.05 + Vector3(0, 0.8, 0), Vector3(0.07, 2.4, 0.07), Color(0.16, 0.16, 0.16, 0))
			hit(kk, Track.RH + 2.3, 0.2)
		if i % 190 == 95: _billboard(kk)
		if not zone and kk % 2 == 0 and kk + 2 <= rows: _fence(kk, i)
	if open: _crossroads()


func sg_guard() -> float: return -1.0 if def.guard == "L" else 1.0 if def.guard == "R" else 0.0


func _rail(kk: int) -> void:
	var sg := sg_guard()
	var a := pt(kk, sg * (Track.RH + 1.35))
	var b := pt(kk + 1, sg * (Track.RH + 1.35))
	var z := (b - a).normalized() * sg
	var x := Vector3.UP.cross(z).normalized()
	lot("rail").put(Basis(x, z.cross(x), z * ((b - a).length() / 3.0)), (a + b) * 0.5, Color(1, 1, 1, 0))


func _bend(kk: int, i: int, bend: float) -> void:
	if absf(bend) < 0.004: return
	var open := junction.y > 0.0 and absf(kk - 10.0) * 3.0 < junction.y + 4.0
	var ins := -1.0 if bend > 0.0 else 1.0
	if not open:                # painted kerb on the inside
		var a := pt(kk, ins * (Track.RH + 0.42))
		var b := pt(kk + 1, ins * (Track.RH + 0.42))
		var z := b - a
		var x := -(_b[kk] - Vector3(0, 0.05 * ins, 0))
		lot("bit").put(Basis(x * 0.9, Vector3(0, 0.12, 0), z), (a + b) * 0.5 - Vector3(0, 0.035, 0), Color(0.42, 0.02, 0.015, 0) if i % 2 else Color(0.62, 0.61, 0.57, 0))
	if absf(bend) > 0.0042 and i % 6 == 0 and not open and not zone:
		var out := -ins
		var x := out * (Track.RH + 2.0)
		var p := pt(kk, x)
		var y := 1.8 if out == sg_guard() else 1.5
		picture(p + Vector3(0, y, 0), -_f[kk], 1.1, 1.1, Paint.uv_sign(0 if bend > 0.0 else 1), Color(1, 1, 1, 0.08))
		box("bit", face(kk, 1.0), p + _f[kk] * 0.05 + Vector3(0, 0.5, 0), Vector3(0.07, 1.9, 0.07), Color(0.16, 0.16, 0.16, 0))
		hit(kk, x, 0.22)
		if sg_guard() != out:
			for o: float in [-1.7, 0.0, 1.7]: lot("bale").put(face(kk, 1.0, (r.f() - 0.5) * 0.16), pt(kk, out * (Track.RH + 1.5)) + _f[kk] * o, Color(1, 0.86 + r.f() * 0.2, 0.8, 0))


func _pole(kk: int, i: int) -> void:
	if junction.y > 0.0 and absf(kk - 10.0) * 3.0 < junction.y + 1.0: return
	var a := gpt(kk, 12.5)
	var b := face(kk, 1.0)
	lot("pole").put(b, a, Color(1, 1, 1, 0))
	hit(kk, 12.5, 0.28)
	var j := i + 16
	if j >= track.n - 1: return
	var f := Vector3(track.T[j * 3], 0, track.T[j * 3 + 2]).normalized()
	var q := Vector3(track.P[j * 3], 0, track.P[j * 3 + 2]) + Vector3(-f.z, 0, f.x) * 12.5
	q.y = track.height_at(q.x, q.z, cache)
	for o: float in [-1.1, 0.0, 1.1]:
		var p0 := a + b.x * o + Vector3(0, 8.75, 0)
		var p1 := q + Vector3(f.z, 0, -f.x) * o + Vector3(0, 8.75, 0)
		var prev := p0
		for m in 6:
			var t := (m + 1.0) / 6.0
			var e := p0.lerp(p1, t) - Vector3(0, 4.0 * t * (1.0 - t) * 0.9, 0)
			var z := e - prev
			var x := Vector3.UP.cross(z).normalized() * 0.022
			lot("wire").put(Basis(x, Vector3(0, 0.022, 0), z), (prev + e) * 0.5, Color(0.006, 0.006, 0.006, 0))
			prev = e


func _billboard(kk: int) -> void:
	var sg := 1.0 if def.sea or r.f() < 0.5 else -1.0
	var q := gpt(kk, sg * 19.0)
	var b := face(kk, 1.0)
	var o := q + Vector3(0, 7.6, 0)
	picture(o - _f[kk] * 0.02, -_f[kk], 10.4, 4.55, Paint.uv_ad(r.i(6)), Color(1, 1, 1, 0.2 if def.night else 0.0))
	box("cube", b, o + _f[kk] * 0.2, Vector3(10.8, 4.95, 0.34), Color(0.045, 0.045, 0.05, 0))
	for e: float in [-3.5, 3.5]: box("cube", b, q + b.x * e + _f[kk] * 0.35 + Vector3(0, 2.4, 0), Vector3(0.34, 6.6, 0.34), Color(0.07, 0.07, 0.075, 0))
	box("cube", b, q - _f[kk] * 0.55 + Vector3(0, 5.1, 0), Vector3(10.0, 0.08, 0.7), Color(0.08, 0.08, 0.085, 0))


func _fence(kk: int, i: int) -> void:
	for sg: float in [-1.0, 1.0]:
		if def.sea and sg < 0.0: continue
		if track.noise.n2(i * Track.STEP / 240.0 + sg * 9.1, 3.7) < 0.05: continue
		if junction.y > 0.0 and absf(kk + 1.0 - 10.0) * 3.0 < junction.y + 4.0: continue
		var a := gpt(kk, sg * 10.1)
		var b := gpt(kk + 2, sg * 10.1)
		if (def.sea and a.y < 2.5) or in_zone(s0 + (kk + 2) * 3.0): continue
		var z := (b - a) / 6.0 * sg
		var x := Vector3.UP.cross(z).normalized()
		lot("fence").put(Basis(x, Vector3.UP, z), (a + b) * 0.5, Color(1, 1, 1, 0))


# A side road out here usually has somebody living on it.
func _crossroads() -> void:
	var night: bool = def.night
	var gas := r.f() < 0.4
	for sg: float in [-1.0, 1.0]:
		if def.sea and sg < 0.0: continue
		var b := face(10.0, sg)
		var g0 := gpt(10.0, sg * 11.5)
		lot("gate").put(b, g0, Color(1, 1, 1, 0))
		for e: float in [-3.0, 0.0, 3.0]: hit(10.0 + e / 3.0, sg * 11.5, 0.6)
		picture(g0 - _row(10.0, _r) * sg * 0.12 + Vector3(0, 1.0, 0), -_row(10.0, _r) * sg, 1.5, 0.66, Paint.uv_ad(6), Color(1, 1, 1, 0.08))
		var k := 10.0 - (junction.y + 2.5) / 3.0 * sg
		var p := pt(k, sg * (Track.RH + 2.4))
		box("bit", b, p + Vector3(0, 1.1, 0), Vector3(0.08, 2.6, 0.08), Color(0.2, 0.2, 0.2, 0))
		picture(p + Vector3(0, 2.05, 0) - _row(k, _f) * 0.06, -_row(k, _f), 0.9, 0.9, Paint.uv_sign(5 if sg > 0.0 else 3), Color(1, 1, 1, 0.06))
		hit(k, sg * (Track.RH + 2.4), 0.2)
		for e: float in [-1.0, 1.0]:
			if r.f() < 0.35 and not gas: continue
			var kh := 10.0 + e * (4.6 + r.f() * 1.5)
			var d := 24.0 + r.f() * 9.0
			var o := gpt(kh, sg * d)
			var low := minf(o.y, gpt(kh, sg * (d + 5.0)).y)
			if def.sea and low < 3.0: continue
			if gas and e > 0.0:
				o.y = maxf(gpt(kh, sg * (d - 6.0)).y, o.y) + 0.05
				lot("pumps").put(b, o, Color(0.5, 0.04, 0.02, 0))
				box("cube", b, o + Vector3(0, -0.9, 0), Vector3(15, 1.84, 17), Color(0.1, 0.1, 0.1, 0))
				var sp := gpt(kh - 2.6 * sg, sg * 13.0)
				box("cube", b, sp + Vector3(0, 3.0, 0), Vector3(0.3, 7.0, 0.3), Color(0.12, 0.12, 0.13, 0))
				for f: float in [-1.0, 1.0]: picture(sp + Vector3(0, 6.6, 0) + _row(kh, _f) * f * 0.17, _row(kh, _f) * f, 3.6, 1.6, Paint.uv_ad(1), Color(1, 1, 1, 0.35 if night else 0.08))
				box("cube", b, sp + Vector3(0, 6.6, 0), Vector3(3.7, 1.7, 0.28), Color(0.04, 0.04, 0.045, 0))
				if night: lot("halo").put(Basis.from_scale(Vector3.ONE * 9.0), o + Vector3(0, 4.4, 0), Color(1.0, 0.9, 0.75, 0.3))
			else:
				o.y = low - 0.1
				var w: Color = [Color(0.55, 0.52, 0.46), Color(0.34, 0.12, 0.08), Color(0.3, 0.36, 0.38), Color(0.5, 0.42, 0.28), Color(0.2, 0.26, 0.2)][r.i(5)]
				lot("house").put(face(kh, sg, (r.f() - 0.5) * 0.5 + (PI * 0.5 if r.f() < 0.3 else 0.0)).scaled(Vector3(1, 1, 1) * (0.9 + r.f() * 0.25)), o, Color(w.r, w.g, w.b, 0))


# ------------------------------------------------------------- race day
func _race_day() -> void:
	var city: bool = def.city
	var fin := int(round(track.finish / Track.STEP))
	var sta := int(round((Track.START_S + 46.0) / Track.STEP))
	for kk in rows:
		var i := i0 + kk
		var s := i * Track.STEP
		if i == fin or i == sta: _gantry(kk, i == fin)
		if not in_zone(s): continue
		for sg: float in [-1.0, 1.0]:
			if def.sea and sg < 0.0: continue
			var d0 := Track.RH + (1.3 if city else 2.5)
			var g := func(row: float, d: float) -> Vector3: return pt(row, sg * d) + Vector3(0, 0.16, 0) if city else gpt(row, sg * d)
			var a: Vector3 = g.call(kk, d0)
			var b: Vector3 = g.call(kk + 1.0, d0)
			var m := (a + b) * 0.5
			var n := -_r[kk] * sg
			if kk % 2 == 0 and kk + 2 <= rows:
				var e: Vector3 = g.call(kk + 2.0, d0)
				var dir := e - a
				var len := dir.length()
				var x := (Vector3.UP.cross(n)).normalized()
				var slope := dir / len * signf(dir.dot(x))
				var uv := Paint.uv_banner((i / 2) % 8)
				lot("print").put2(Basis(slope * len, Vector3(0, 0.92, 0), n), (a + e) * 0.5 + Vector3(0, 0.62, 0), Color(1, 1, 1, 0.14 if def.night else 0.0), uv)
				box("bit", Basis(n, Vector3.UP, -slope), (a + e) * 0.5 + Vector3(0, 0.62, 0) - n * 0.05, Vector3(0.05, 0.96, len), Color(0.06, 0.06, 0.07, 0))
			box("bit", face(kk, sg), a + Vector3(0, 0.56, 0), Vector3(0.07, 1.16, 0.07), Color(0.3, 0.31, 0.33, 0))
			hit(kk, sg * d0, 0.5)
			for q in int(tier.crowd):
				if r.f() < 0.35: continue
				var hh := 1.55 + r.f() * 0.35
				var c := 0.6 + r.f() * 0.4
				var p: Vector3 = g.call(kk + r.f(), d0 + 0.7 + r.f() * 4.2)
				var look := (n - _f[kk] * (0.5 + r.f() * 0.6)).normalized()
				picture(p + Vector3(0, hh * 0.5 - 0.03, 0), look, hh * 0.5, hh, Paint.uv_person(r.i(16)), Color(c, c, c, 1))
			if not city and sg > 0.0 and s >= Track.START_S + 58.0 and s < Track.START_S + 130.0: _stand(kk)
	if ci == 1 or ci == 0: _grid_paint()
	_line(track.finish)
	_line(Track.START_S + 44.4)


# Checkered line across the road.
func _line(s: float) -> void:
	if s < s0 or s >= s0 + LEN: return
	var k := (s - s0) / 3.0
	for q in 4:
		var x := (q - 1.5) * 2.75
		lot("decal").put2(Basis(_row(k, _b) * 2.75, _row(k, _f) * 1.4, _row(k, _u)), pt(k, x) + Vector3(0, 0.012, 0), Color(1, 1, 1, 0), Paint.uv_sign(7))


func _grid_paint() -> void:
	for idx in 10:
		var s := Track.START_S + (9 - idx) * 4.6
		var x := 1.9 if idx % 2 else -1.9
		if s + 1.25 < s0 or s + 1.25 >= s0 + LEN: continue
		var k := (s + 1.25 - s0) / 3.0
		var w := Color(0.75, 0.75, 0.72, 0)
		var put := func(kq: float, xq: float, sx: float, sz: float) -> void:
			lot("decal").put2(Basis(_row(kq, _b) * sx, _row(kq, _f) * sz, _row(kq, _u)), pt(kq, xq) + Vector3(0, 0.011, 0), w, Paint.uv_sign(6))
		put.call(k, x, 1.2, 0.12)
		for e: float in [-0.57, 0.57]: put.call(k - 0.13, x + e, 0.1, 0.8)


func _gantry(kk: int, finish: bool) -> void:
	var b := face(kk, 1.0)
	var steel := Color(0.07, 0.073, 0.08, 0)
	var c := _p[kk]
	for sg: float in [-1.0, 1.0]:
		var p := gpt(kk, sg * 7.6) if not def.city else pt(kk, sg * 7.6)
		box("cube", b, p + Vector3(0, 3.6, 0), Vector3(0.5, 8.4, 0.5), steel)
		hit(kk, sg * 7.6, 0.45)
	box("cube", b, c + Vector3(0, 7.0, 0), Vector3(15.8, 1.5, 0.5), steel)
	for e in 2: box("cube", b, c + Vector3(0, 7.9 - e * 1.8, 0), Vector3(15.8, 0.1, 0.7), Color(0.3, 0.31, 0.33, 0))
	picture(c - _f[kk] * 0.27 + Vector3(0, 7.0, 0), -_f[kk], 15.0, 1.4, Paint.uv_gantry(finish), Color(1, 1, 1, 0.3 if def.night else 0.06))
	if not finish: box("cube", b, c - _f[kk] * 0.5 + Vector3(0, 5.55, 0), Vector3(3.5, 0.82, 0.28), Color(0.006, 0.006, 0.007, 0))


func _stand(kk: int) -> void:
	var b := face(kk + 0.5, 1.0)
	var base := _p[kk].y
	var c := (_p[kk] + _p[kk + 1]) * 0.5
	c.y = base
	var h := _r[kk]
	var conc := Color(0.14, 0.14, 0.145, 0)
	for k in 5:
		var d := 15.4 + k * 1.5
		var top := 0.75 + k * 0.75
		box("cube", b, c + h * d + Vector3(0, (top - 2.5) * 0.5, 0), Vector3(1.5, top + 2.5, 3.04), conc)
		for m in int(tier.crowd):
			var hh := 1.5 + r.f() * 0.3
			var q := 0.6 + r.f() * 0.4
			picture(c + h * (d + (r.f() - 0.5) * 0.7) + _f[kk] * (r.f() - 0.5) * 3.0 + Vector3(0, top + hh * 0.5 - 0.03, 0), (-h - _f[kk] * 0.5).normalized(), hh * 0.5, hh, Paint.uv_person(r.i(16)), Color(q, q, q, 1))
	box("cube", b, c + h * 19.3 + Vector3(0, 7.6, 0), Vector3(10.2, 0.35, 3.04), Color(0.34, 0.03, 0.02, 0))
	box("cube", b, c + h * 14.3 + Vector3(0, 7.2, 0), Vector3(0.2, 0.9, 3.04), Color(0.6, 0.6, 0.58, 0))
	box("cube", b, c + h * 23.3 + Vector3(0, 2.5, 0), Vector3(0.25, 10.2, 3.04), Color(0.055, 0.058, 0.07, 0))
	if kk % 4 == 0: box("cube", b, c + h * 14.6 + Vector3(0, 3.6, 0), Vector3(0.16, 8.0, 0.16), Color(0.24, 0.25, 0.27, 0))
