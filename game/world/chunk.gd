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
var glint := false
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
	glint = q.glint and def.wet and def.night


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


# A point on a city pavement: level from the kerb outwards, whatever the camber of the road.
func walk(k: float, x: float) -> Vector3:
	return pt(k, signf(x) * Track.RH) + _row(k, _r) * (x - signf(x) * Track.RH) + Vector3(0, KERB, 0)


# +X towards the road for something standing on side `sg` (1 = right, -1 = left).
func face(k: float, sg: float, yaw := 0.0) -> Basis:
	var f := _row(k, _f).normalized()
	var b := Basis(Vector3(f.z, 0, -f.x) * sg, Vector3.UP, f * sg)
	return b * Basis(Vector3.UP, yaw) if yaw != 0.0 else b


# A box of "cube" concrete, "plate" steel, or "bit", something small and plain that is not drawn far away.
func box(kind: String, b: Basis, o: Vector3, size: Vector3, c: Color) -> void:
	c.a = {"cube": Geo.Mode.CONCRETE, "plate": Geo.Mode.STEEL}.get(kind, 0)
	lot("bit" if kind == "bit" else "bulb" if kind == "bulb" else "cube").put(Basis(b.x * size.x, b.y * size.y, b.z * size.z), o, c)


func hit(k: float, x: float, rad: float) -> void:
	obstacles.append(Vector3(s0 + k * Track.STEP, x, rad))


# A picture, `w` x `h` metres, facing `n`.
func picture(o: Vector3, n: Vector3, w: float, h: float, uv: Color, tint := Color(1, 1, 1, 0), up := Vector3.UP) -> void:
	var x := up.cross(n).normalized()
	lot("print").put2(Basis(x * w, up * h, n), o, tint, uv)
	if glint and tint.a > 0.2 and tint.a < 0.9: _twin(o, x * w, up * h, n, tint.a * 2.2, uv)


# The same picture upside down below the road, drawn out (shaders/glint.gdshader).
func _twin(o: Vector3, x: Vector3, y: Vector3, n: Vector3, a: float, uv: Color) -> void:
	var k := clampf((o - _p[0]).dot(_row(10.0 if rows > 10 else 0.0, _f)) / 3.0, 0.0, rows)
	var road_y := _row(k, _p).y
	var tall := absf(y.y) > absf(x.y)
	lot("glint").put2(Basis(Vector3(x.x, -x.y * (1.0 if tall else 2.4), x.z), Vector3(y.x, -y.y * (2.4 if tall else 1.0), y.z), n), Vector3(o.x, 2.0 * road_y - o.y, o.z), Color(o.y - road_y, 0, 0, a), uv)


func in_zone(s: float) -> bool:
	for z in zones:
		if s >= z.x and s < z.y: return true
	return false


# Middle of the chunk on the centre line and the heading there (shaders/common.gdshaderinc, road_axes).
func frame() -> Vector4:
	var k := minf(10.0, rows)
	var o := _row(k, _p)
	var f := _row(k, _f)
	if rows < ROWS: o += f * (30.0 - k * 3.0)
	return Vector4(o.x, o.y, o.z, atan2(f.x, f.z))


# Small things of which a chunk has one or two of each kind would cost a draw call per kind. They are welded into one mesh per
# chunk instead, here on the worker thread: kind -> arrays of its mesh, filled by world.gd.
static var loose := {}
var clutter: ArrayMesh


func _weld() -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var m := PackedByteArray()
	var t := PackedByteArray()
	var ix := PackedInt32Array()
	for k: String in loose:
		if not lots.has(k): continue
		var l: Lot = lots[k]
		lots.erase(k)
		var a: Array = loose[k]
		var cnt: int = a[Mesh.ARRAY_VERTEX].size()
		for i in l.n:
			var q := i * 16
			var b := l.b
			var xf := Transform3D(Basis(Vector3(b[q], b[q + 4], b[q + 8]), Vector3(b[q + 1], b[q + 5], b[q + 9]), Vector3(b[q + 2], b[q + 6], b[q + 10])), Vector3(b[q + 3], b[q + 7], b[q + 11]))
			var at := v.size()
			v.append_array(xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			n.append_array(Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			c.append_array(a[Mesh.ARRAY_COLOR])
			u.append_array(a[Mesh.ARRAY_TEX_UV])
			m.append_array(a[Mesh.ARRAY_CUSTOM0])
			var tint := PackedInt32Array()
			tint.resize(cnt)
			tint.fill(Color(b[q + 12] * 0.5, b[q + 13] * 0.5, b[q + 14] * 0.5, 0).to_abgr32())
			t.append_array(tint.to_byte_array())
			var part: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var s := ix.size()
			ix.append_array(part)
			for e in range(s, ix.size()): ix[e] += at
	if v.is_empty(): return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = u
	arr[Mesh.ARRAY_CUSTOM0] = m
	arr[Mesh.ARRAY_CUSTOM1] = t
	arr[Mesh.ARRAY_INDEX] = ix
	clutter = ArrayMesh.new()
	clutter.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)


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
	else:
		_country()
		_landmarks()
	_studs()
	_race_day()
	_weld()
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
# Window openings by kind of building, as shaders/facade.gdshader draws them: left, sill, right, head as shares of a bay, and how
# many windows a bay has.
const WINDOWS := [[0.24, 0.24, 0.76, 0.8, 1], [0.17, 0.24, 0.83, 0.8, 2], [0.1, 0.2, 0.9, 0.86, 1], [0.27, 0.12, 0.73, 0.86, 1], [0.22, 0.22, 0.78, 0.86, 1], [0.13, 0.28, 0.87, 0.78, 1]]
enum Wall { BRICK, ASHLAR, STUCCO, CLADDING, TOWER = 7 }
const WALLS := [
	[Color(0.2, 0.072, 0.045), Color(0.25, 0.12, 0.075), Color(0.13, 0.062, 0.05), Color(0.3, 0.14, 0.08), Color(0.15, 0.13, 0.125), Color(0.26, 0.1, 0.05), Color(0.19, 0.1, 0.085)],
	[Color(0.27, 0.23, 0.18), Color(0.2, 0.19, 0.18), Color(0.3, 0.26, 0.21), Color(0.16, 0.13, 0.11)],
	[Color(0.33, 0.25, 0.14), Color(0.14, 0.2, 0.2), Color(0.32, 0.18, 0.13), Color(0.36, 0.32, 0.25), Color(0.13, 0.16, 0.22), Color(0.3, 0.12, 0.09), Color(0.22, 0.24, 0.16)],
	[Color(0.14, 0.15, 0.16), Color(0.1, 0.13, 0.15), Color(0.17, 0.12, 0.09)],
]
const KERB := 0.16
const BULBS := [Color(1.0, 0.5, 0.16), Color(1.0, 0.12, 0.06), Color(0.1, 0.7, 1.0), Color(0.2, 1.0, 0.3), Color(1.0, 0.1, 0.6)]


func _city() -> void:
	var open := junction.y > 0.0
	var night: bool = def.night
	# lamps: right side at 15 m, left side at 45 m, the places the road shader lights (shaders/common.gdshaderinc)
	for q: Array in [[5.0, 1.0], [15.0, -1.0]]:
		var o := walk(q[0], q[1] * 6.35)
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
	_cables(open)
	_ironwork(open)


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
		var q := r.f()
		var kind: int = Wall.TOWER if r.f() < (0.55 if tall else 0.1) else Wall.BRICK if q < 0.46 else Wall.ASHLAR if q < 0.64 else Wall.STUCCO if q < 0.92 else Wall.CLADDING
		var glass := kind == Wall.TOWER
		var sh := 3.5 + r.f() * 0.6
		var floors := 9 + r.i(9) if tall else 3 + r.i(5)
		var h := sh * floors + 1.0
		var depth := 15.0 + r.f() * 4.0
		var b := face(k, sg)
		var front := Track.RH + 7.4 + (r.f() * 0.5)
		var c := _row(k, _p) + _row(k, _r) * sg * (front + depth * 0.5)
		c.y = walk(k, sg * 12.0).y - 0.56
		var wall: Color = WALLS[kind][r.i(WALLS[kind].size())] if not glass else Color(0.05, 0.06, 0.075)
		wall = Color(wall.r * (0.8 + r.f() * 0.4), wall.g * (0.8 + r.f() * 0.4), wall.b * (0.8 + r.f() * 0.4), kind / 8.0)
		var lit := (0.26 + r.f() * 0.3) if night else 0.05
		var seed_ := r.f()
		var bw := 1.7 + r.f() * 0.5 if glass else 2.5 + r.f() * 0.9
		lot("facade").put2(Basis(b.x * depth, b.y * h, b.z * (w + 0.02)), c, wall, Color(seed_, lit, sh, bw))
		var stone := Color(0.24, 0.225, 0.2, 0) if kind in [Wall.BRICK, Wall.CLADDING] else Color(wall.r * 1.15 + 0.03, wall.g * 1.15 + 0.03, wall.b * 1.15 + 0.03, 0) if not glass else Color(0.07, 0.075, 0.082, 0)
		var fx := c + b.x * (depth * 0.5)
		if not glass: _dress(b, fx, w, sh, floors, h, seed_, bw, stone, tall)
		else:
			for z: float in [-0.5, 0.5]: box("plate", b, fx + b.z * z * (w - 0.3) + Vector3(0, h * 0.5, 0), Vector3(0.5, h, 0.3), stone)
		box("cube", b, fx + Vector3(0, 4.56, 0) - b.x * 0.05, Vector3(0.5, 0.2, w + 0.02), stone)
		# roof clutter
		if not tall and r.f() < 0.35: lot("tank").put(b, c + Vector3(0, h, 0) + b.z * (r.f() - 0.5) * w * 0.5 + b.x * 2.0, Color(1, 1, 1, 0))
		for m in r.i(3): box("plate", b, c + Vector3(0, h + 0.6, 0) + b.z * (r.f() - 0.5) * w * 0.7 + b.x * (r.f() * 5.0), Vector3(1.4 + r.f(), 1.3, 1.6 + r.f()), Color(0.2, 0.205, 0.21, 0))
		_ground_floor(k, sg, b, fx, w, stone, night)
		_signs(b, fx, sg, w, h, floors, night)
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
			var wall := Color(0.05 * g, 0.06 * g, 0.075 * g, Wall.TOWER / 8.0) if glass else Color(0.16 * g, 0.13 * g, 0.11 * g, float(Wall.STUCCO) / 8.0)
			lot("facade").put2(Basis(b.x * 20.0, b.y * h, b.z * (w - 1.0)), c, wall, Color(r.f(), 0.3 if night else 0.05, 3.6, 1.9 if glass else 2.6))
			if h > 60.0:            # a smaller storey on top, a mast, a red light for the aircraft
				lot("facade").put2(Basis(b.x * 12.0, b.y * 9.0, b.z * (w * 0.6)), c + Vector3(0, h - 0.2, 0), wall, Color(r.f(), 0.5 if night else 0.05, 3.6, 2.2))
				if night: lot("halo").put(Basis.from_scale(Vector3.ONE * 5.0), c + Vector3(0, h + 15.0, 0), Color(1.0, 0.06, 0.03, 0.8))
				box("plate", b, c + Vector3(0, h + 12.0, 0), Vector3(0.25, 7.0, 0.25), Color(0.1, 0.1, 0.1, 0))
		z2 += w


# Cornice, window surrounds, balconies, air conditioners, pipes and fire escapes on the street side. `o` = foot of the wall.
func _dress(b: Basis, o: Vector3, w: float, sh: float, floors: int, h: float, seed_: float, bw: float, stone: Color, tall: bool) -> void:
	var relief: int = tier.relief
	var n := maxi(3, int(w / 1.2))
	if relief > 0:
		for q in n: lot("cornice").put(Basis(b.x, b.y, b.z * (w / n / 1.2)), o + Vector3(0, h - 0.5, 0) + b.z * ((q + 0.5) / n - 0.5) * w, stone)
	box("cube", b, o + Vector3(0, h - 0.12, 0) - b.x * 0.05, Vector3(0.7, 0.5, w + 0.1), stone)          # all there is of it from afar
	if relief == 0: return
	var kind := mini(5, int(seed_ * 6.0))
	var win: Array = WINDOWS[kind]
	var bays: int = maxi(1, int(floorf((w + 0.02) / bw + 0.5))) * win[4]
	var cell := (w + 0.02) / bays
	var ow: float = (win[2] - win[0]) * cell
	var oh: float = (win[3] - win[1]) * sh
	var at := func(bay: int, storey: int, v: float) -> Vector3: return o + Vector3(0, (storey + v) * sh, 0) + b.z * ((w + 0.02) * 0.5 - (bay + (win[0] + win[2]) * 0.5) * cell)
	for f in range(1, mini(floors, 1 + relief)):
		for q in bays: lot("trim").put(Basis(b.x, b.y * (oh / 2.0), b.z * (ow / 1.5)), at.call(q, f, (win[1] + win[3]) * 0.5), stone)
	if kind == 3 or r.f() < 0.22:
		var every := 1 + r.i(2)
		for f in range(2, mini(floors, 2 + relief)):
			for q in range(0, bays, every): lot("balcony").put(Basis(b.x * (0.55 if kind == 3 else 1.0), b.y, b.z * (minf(cell * 0.96, 3.2) / 2.7)), at.call(q, f, win[1]) - Vector3(0, 0.1, 0), stone)
	elif relief > 1:
		for f in range(2, mini(floors, 3 + relief)):
			for q in bays: if r.f() < 0.15: lot("ac").put(b, at.call(q, f, win[1]) - Vector3(0, 0.52, 0), Color(1, 1, 1, 0))
	for z: float in [-0.5, 0.5]: if r.f() < 0.7: lot("pipe").put(Basis(b.x, b.y * ((h - 5.0) / 3.0), b.z), o + Vector3(0, 4.6, 0) + b.z * z * (w - 0.5), Color(0.1, 0.1, 0.105, 0) if r.f() < 0.5 else stone)
	if not tall and floors > 3 and r.f() < 0.35:
		var z := (r.f() - 0.5) * (w - 6.0)
		for q in mini(floors - 2, 5): lot("escape").put(b, o + b.z * z + Vector3(0, 0.4 + sh * (q + 1.0) + 0.6, 0), Color(1, 1, 1, 0))


# A row of shops, now and then the door to the flats above, each at the height of the pavement before it. `o` = foot of the wall.
func _ground_floor(k: float, sg: float, b: Basis, o: Vector3, w: float, stone: Color, night: bool) -> void:
	var mods := maxi(1, int(w / 4.7))
	var ww := w / mods
	var sc := ww / Street.FRONT
	var cell := r.i(6)
	var way := r.i(mods) if mods > 2 and r.f() < 0.45 else -1
	var fascia := Color(stone.r * 0.9, stone.g * 0.9, stone.b * 0.9, 0) if r.f() < 0.5 else [Color(0.05, 0.1, 0.08, 0), Color(0.16, 0.03, 0.025, 0), Color(0.03, 0.05, 0.12, 0), Color(0.05, 0.05, 0.055, 0), Color(0.2, 0.13, 0.06, 0)][r.i(5)] as Color
	for q in mods:
		var z := ((q + 0.5) / mods - 0.5) * w
		var p := o + b.z * z
		p.y = walk(clampf(k + z * sg / 3.0, 0.0, rows), sg * 12.0).y
		if q == way:
			lot("door").put(b, p, stone)
			if night: lot("halo").put(Basis.from_scale(Vector3.ONE * 2.4), p + b.x * 0.5 + Vector3(0, 2.1, 0), Color(1.0, 0.6, 0.28, 0.35))
			continue
		var shop := (cell + q) % 6
		var bright := r.f() < 0.84
		var glow := (0.3 + r.f() * 0.34) if night else 0.04
		var tone: Color = [Color(1.0, 0.72, 0.42), Color(0.95, 0.9, 0.82), Color(0.72, 0.86, 1.0), Color(1.0, 0.6, 0.45)][r.i(4)]
		var tag: Color = BULBS[r.i(5)]
		for f: String in ["front", "front0"]: lot(f).put(Basis(b.x, b.y, b.z * sc), p, fascia)
		var x := b.y.cross(b.x)
		lot("shop").put2(Basis(x * 4.06 * sc, b.y * 2.52, b.x), p + b.x * 0.06 + Vector3(0, 1.78, 0), Color(tone.r, tone.g, tone.b, glow) if bright else Color(tag.r, tag.g, tag.b, 0.0), Color(shop, 4.06 * sc, 2.52, r.f()))
		picture(p + b.x * 0.325 + Vector3(0, 3.48, 0), b.x, 3.95 * sc, 0.62, Paint.uv_fascia(shop), Color(1, 1, 1, (0.42 if night else 0.05) if bright else 0.03))
		if bright and glint: _twin(p + Vector3(0, 1.78, 0), x * 4.06 * sc, b.y * 2.52, b.x, glow * 1.6, Color(Paint.SHOP_PIC.x * shop, Paint.SHOP_BACK.y, Paint.SHOP_PIC.x, Paint.SHOP_PIC.y))
		if bright and night: lot("spill").put2(Basis(-b.z * 5.4 * sc, -b.x * 5.2, b.y), p + b.x * 2.6 + Vector3(0, 0.014, 0), Color(tone.r, tone.g, tone.b, glow * 1.3), Color(0, 0, 0, r.f()))
		if r.f() < 0.42:
			var ac: Color = [Color(0.35, 0.03, 0.03), Color(0.03, 0.14, 0.07), Color(0.03, 0.06, 0.2), Color(0.25, 0.12, 0.02), Color(0.04, 0.04, 0.045)][r.i(5)]
			lot("awning").put(Basis(b.x, b.y, b.z * (sc * 1.24)), p + b.x * 0.34 + Vector3(0, 2.56, 0), Color(ac.r, ac.g, ac.b, 0))


# Neon hung out over the pavement square to the traffic, flat signs on the wall, hoardings on the low roofs.
func _signs(b: Basis, o: Vector3, sg: float, w: float, h: float, floors: int, night: bool) -> void:
	var f := b.z * sg
	var dark := Color(0.02, 0.02, 0.025, 0)
	var arm := Color(0.05, 0.05, 0.055, 0)
	for turn in 2:
		if r.f() > ((0.62 if turn == 0 else 0.42) if night else 0.3): continue
		var cellN := r.i(12)
		var tall := turn == 1                       # second sign of a building: the same tube stood on end
		var nw := (3.2 + r.f() * 1.6) if tall else (2.3 + r.f() * 1.1)
		var nh := nw * 0.5 if tall else nw * 0.56
		var ny := (7.0 + r.f() * maxf(0.5, minf(8.0, h - 13.0))) if tall else 5.4 + r.f() * minf(4.0, h - 9.0)
		var out := (nh if tall else nw) * 0.5 + 0.4
		var p := o + b.x * out + b.z * (r.f() - 0.5) * (w - 2.0) + Vector3(0, ny, 0)
		var glow := 0.56 if night else 0.3
		for e: float in [-1.0, 1.0]:
			picture(p + f * 0.09 * e, f * e, nw, nh, Paint.uv_neon(cellN), Color(1, 1, 1, glow), Vector3.UP if not tall else b.x)
		box("plate", b, p, Vector3(nh + 0.1, nw + 0.1, 0.15) if tall else Vector3(nw + 0.08, nh + 0.08, 0.15), dark)
		var half := nw if tall else nh
		for e: float in [-0.3, 0.3]: box("bit", b, p - b.x * (out - 0.2) + Vector3(0, e * half, 0), Vector3(0.5, 0.05, 0.05), arm)
		var nc := Color(Paint.NEON_COLS[cellN % 6]).srgb_to_linear()
		if night: lot("halo").put(Basis.from_scale(Vector3.ONE * nw * 1.9), p, Color(nc.r, nc.g, nc.b, 0.34))
	if floors <= 5 and r.f() < 0.3:                 # hoarding on the roof, turned towards the traffic
		var n := (-f * 0.9 + b.x * 0.45).normalized()
		var p := o - b.x * 3.0 + Vector3(0, h + 3.2, 0)
		var ad := r.i(6)
		picture(p + n * 0.2, n, 8.6, 3.76, Paint.uv_ad(ad), Color(1, 1, 1, 0.3 if night else 0.02))
		var bb := Basis(n, Vector3.UP, n.cross(Vector3.UP))
		box("plate", bb, p, Vector3(0.24, 4.0, 8.9), dark)
		for e: float in [-3.2, 0.0, 3.2]: box("plate", bb, p + bb.z * e - Vector3(0, 2.6, 0), Vector3(0.16, 1.6, 0.16), arm)


func _pavement(sg: float, open: bool) -> void:
	var white := Color(1, 1, 1, 0)
	var relief: int = tier.relief
	var k := 1.1 + r.f() * 0.5
	while k < rows - 0.5:
		var clear := (not open or absf(k - 10.0) > 3.6) and not zone_at(k)
		var side := _row(k, _r) * sg
		var lamp_near := absf(k - (5.0 if sg > 0.0 else 15.0)) < 1.15
		var roll := r.f()
		if clear:
			var b := face(k, sg)
			if roll < 0.3 and not lamp_near and relief > 0:          # parked half on the kerb
				var car := r.i(3)
				var turn := 0.0 if r.f() < 0.75 else PI
				var p := walk(k, sg * 7.25)
				lot("park%d" % car).put(b * Basis(Vector3.UP, turn + (r.f() - 0.5) * 0.05), p, U.lin(CarMesh.COLORS[r.i(10)]))
				lot("shade").put(Basis(b.x * 2.3, Vector3.UP, b.z * 4.9), p + Vector3(0, 0.012, 0), white)
			elif roll < 0.55 and not lamp_near:
				var kind: String = ["street", "street2"][r.i(2)]
				var t := 0.62 + r.f() * 0.25
				lot("pit").put(b, walk(k, sg * 8.0), white)
				lot("t_" + kind).put2(face(k, sg, r.f() * TAU).scaled(Vector3.ONE * (0.85 + r.f() * 0.4)), walk(k, sg * 8.0), Color(t, t * (0.92 + r.f() * 0.12), t * 0.95, 1), Color(0, 0, 0.1, r.f()))
			elif roll < 0.66:
				lot("bench").put(b, walk(k, sg * 8.0), white)
				_tub(walk(k + 0.6, sg * 8.0))
			elif roll < 0.74:
				lot("hydrant").put(b, walk(k, sg * 6.6), white)
				lot("bin").put(b, walk(k + 0.5, sg * 7.2), white)
			elif roll < 0.81 and not open and not lamp_near: _shelter(walk(k, sg * 7.6), b)
			elif relief > 0 and not lamp_near: lot("bollards").put(Basis(b.x, b.y, b.z * 1.3), walk(k, sg * 6.15), white)
			if r.f() < 0.2 + 0.1 * relief: _by_the_wall(k + r.f(), sg, b)
		if clear and r.f() < 0.62:                # people walking home
			for q in 1 + r.i(2):
				var c := 0.55 + r.f() * 0.4
				var hh := 1.62 + r.f() * 0.25
				picture(walk(k + r.f() * 1.6, sg * (8.8 + r.f() * 2.8)) + Vector3(0, hh * 0.5, 0), _row(k, _f) * (-1.0 if r.f() < 0.8 else 1.0), hh * 0.5, hh, Paint.uv_person(6 + r.i(10) if def.wet else r.i(10)), Color(c, c, c, 0))
		k += 2.0 + r.f() * 0.5


func _shelter(o: Vector3, b: Basis) -> void:
	lot("shelter").put(b, o, Color(1, 1, 1, 0))
	var ad := r.i(3)
	for e: float in [-1.0, 1.0]: picture(o + Vector3(0, 1.35, 0) + b.z * (-1.84 + 0.035 * e), b.z * e, 0.94, 1.42, Paint.uv_poster(ad), Color(1, 1, 1, 0.34 if def.night else 0.04))


func _tub(o: Vector3) -> void:
	lot("tub").put(Basis.IDENTITY, o, Color(1, 1, 1, 0))
	var t := 0.6 + r.f() * 0.3
	lot("card").put2(Basis(Vector3.UP, r.f() * TAU).scaled(Vector3(1.15, 1.1, 1.15)), o + Vector3(0, 0.5, 0), Color(t, t, t * 0.9, 1), Color(0.25 * r.i(2), 0.75, 0.04, r.f()))


func _by_the_wall(k: float, sg: float, b: Basis) -> void:
	if zone_at(k): return
	var o := walk(k, sg * 12.5)
	if r.f() < 0.45:
		var c: Color = [Color(0.6, 0.03, 0.03, 0), Color(0.03, 0.12, 0.45, 0), Color(0.05, 0.3, 0.16, 0), Color(0.5, 0.5, 0.52, 0)][r.i(4)]
		lot("vend").put(b, o, c)
		picture(o + b.x * 0.79 + b.z * -0.12 + Vector3(0, 1.17, 0), b.x, 0.68, 1.26, Paint.uv_goods(r.f() * 0.6, 0.3), Color(1, 1, 1, 0.4 if def.night else 0.1))
		if def.night: lot("spill").put2(Basis(-b.z * 2.2, -b.x * 2.6, b.y), o + b.x * 2.0 + Vector3(0, 0.016, 0), Color(0.75, 0.88, 1.0, 0.45), Color(0, 0, 0, r.f()))
	else: lot("heap").put(b * Basis(Vector3.UP, (r.f() - 0.5) * 0.3), o, Color(1, 1, 1, 0))


# Wires from wall to wall: some carry strings of bulbs, some just sag.
func _cables(open: bool) -> void:
	for q in 1 + mini(2, tier.relief):
		var k := 1.5 + q * 6.0 + r.f() * 4.5
		if k > rows - 1.0 or (open and absf(k - 10.0) < 4.0) or minf(absf(k - 5.0), absf(k - 15.0)) < 0.8: continue
		var y := 7.2 + r.f() * 2.6
		var a := pt(k, -13.0) + Vector3(0, y + r.f(), 0)
		var e := pt(k + (r.f() - 0.5) * 2.0, 13.0) + Vector3(0, y + r.f(), 0)
		var lit := r.f() < 0.6
		var one: Color = BULBS[0] if r.f() < 0.6 else BULBS[1]
		var many := r.f() < 0.4
		var seg := 14
		var prev := a
		for m in seg:
			var t := (m + 1.0) / seg
			var p := a.lerp(e, t) - Vector3(0, 4.0 * t * (1.0 - t) * 1.1, 0)
			var z := p - prev
			var x := Vector3.UP.cross(z).normalized() * 0.018
			lot("bit").put(Basis(x, Vector3(0, 0.018, 0), z), (prev + p) * 0.5, Color(0.006, 0.006, 0.006, 0))
			if lit and m < seg - 1:
				var c: Color = BULBS[r.i(5)] if many else one
				lot("bulb").put(Basis.from_scale(Vector3.ONE * (0.15 if many else 0.3)), p - Vector3(0, 0.12, 0), Color(c.r, c.g, c.b, 0))
			prev = p


# Gullies at the kerb, covers in the lanes, reflecting studs between the lines.
func _ironwork(open: bool) -> void:
	var lie := func(k: float, x: float, w: float, l: float, kind: float) -> void:
		lot("decal").put2(Basis(_row(k, _b) * w, _row(k, _f) * l, _row(k, _u)), pt(k, x) + Vector3(0, 0.008, 0), Color(1, 1, 1, 0), Color(-kind, 0, 0, r.f()))
	for sg: float in [-1.0, 1.0]:
		for k: float in [1.0, 11.0 if not open else 15.0]: lie.call(k, sg * 5.24, 0.42, 0.62, 2.0)
	for q in 2: lie.call(1.0 + r.f() * (rows - 2.0), (2.75 if r.f() < 0.5 else -2.75) + (r.f() - 0.5) * 1.6, 0.8, 0.8, 1.0)


func _studs() -> void:
	var open := junction.y > 0.0
	for m in 5:
		var k := (8.0 + 12.0 * m) / 3.0
		if k > rows or (open and absf(k - 10.0) * 3.0 < junction.y + 5.0): continue
		var b := Basis(_row(k, _b), _row(k, _u), -_row(k, _f))
		lot("stud").put(b, pt(k, 0.0), Color(1.0, 0.72, 0.2, 0))
		for sg: float in [-1.0, 1.0]: lot("stud").put(b, pt(k, sg * 5.3), Color(1, 1, 1, 0) if sg < 0.0 else Color(1.0, 0.16, 0.08, 0))


func _corner(sg: float) -> void:
	var white := Color(1, 1, 1, 1)
	var up := Vector3(0, KERB, 0)
	var k := 10.0 - (junction.y + 1.0) / 3.0 * sg          # each side's lights stand before the crossing for its own traffic
	lot("signal").put(face(k, sg), walk(k, sg * 6.5), white)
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


# Everything from here on is drawn from its own run of random numbers, so that what riders can crash into stays where 1.x had it.
# Nothing solid goes closer than 27 m: that is as far off the road as one can ride.
func _landmarks() -> void:
	var d := Rng.new(int(def.seed) * 977 + ci * 6151 + 5)
	var biome: String = def.biome
	var white := Color(1, 1, 1, 0)
	var spot := func(k: float, x: float, foot: float) -> Vector3:          # lowest ground under something `foot` metres wide, or INF where it cannot stand
		var o := gpt(k, x)
		if absf(o.x - track.road_x_at(o.z)) < 26.0 or track.road_dist(o.x, o.z) < absf(x) * 0.6: return Vector3.INF
		for e: Vector2 in [Vector2(foot, 0), Vector2(-foot, 0), Vector2(0, foot), Vector2(0, -foot)]: o.y = minf(o.y, track.height_at(o.x + e.x, o.z + e.y, cache))
		return Vector3.INF if def.sea and o.y < 2.6 else o
	var side := 1.0 if def.sea or d.f() < 0.5 else -1.0
	var k := d.f() * (rows - 1)
	var open := junction.y > 0.0
	var roll := d.f()
	var put := func(kind: String, k_: float, x: float, foot: float, s: float, yaw: float, c: Color) -> bool:
		var o: Vector3 = spot.call(k_, x, foot)
		if o == Vector3.INF or (open and absf(k_ - 10.0) * 3.0 < junction.y + foot + 3.0): return false
		lot(kind).put(face(k_, signf(x), yaw).scaled(Vector3.ONE * s), o, c)
		return true
	if biome == "desert":
		if roll < 0.34:
			var c: Color = track.pal.rock.lerp(track.pal.rock2, d.f()) * (0.95 + d.f() * 0.3)
			put.call("butte", k, side * (130.0 + d.f() * 130.0), 10.0, 0.7 + d.f() * 1.1, d.f() * TAU, Color(c.r, c.g, c.b, 0))
		elif roll < 0.42: put.call("windpump", k, side * (34.0 + d.f() * 22.0), 1.5, 1.0, d.f() * 0.8 - 0.4, white)
		elif roll < 0.46: put.call("mast", k, side * (110.0 + d.f() * 60.0), 1.0, 1.0, 0.0, white)
	elif biome == "forest":
		if roll < 0.16: put.call("logs", k, side * (28.0 + d.f() * 6.0), 2.5, 1.0, (d.f() - 0.5) * 0.3, white)
		elif roll < 0.21: put.call("mast", k, side * (120.0 + d.f() * 60.0), 1.0, 1.0, 0.0, white)
		elif roll < 0.25: put.call("barn", k, side * (44.0 + d.f() * 20.0), 7.0, 0.8, (d.f() - 0.5) * 0.6, white)
	else:
		if roll < 0.13:
			if put.call("barn", k, side * (42.0 + d.f() * 26.0), 7.0, 0.85 + d.f() * 0.2, (d.f() - 0.5) * 0.7, white) and d.f() < 0.8:
				put.call("silo", clampf(k + 4.2, 0.0, rows), side * (46.0 + d.f() * 16.0), 2.0, 0.8 + d.f() * 0.3, 0.0, white)
		elif roll < 0.33: for q in 1 + d.i(2): put.call("turbine", d.f() * rows, side * (150.0 + d.f() * 130.0), 3.0, 0.85 + d.f() * 0.25, PI * 0.5 * side + (d.f() - 0.5) * 0.5, white)
		if def.sea:
			for q in 2:            # stacks in the surf, where the cliff has lost a piece
				if d.f() > 0.5: continue
				var o := _row(d.f() * rows, _p) - _row(10.0 if rows > 10 else 0.0, _r) * (58.0 + d.f() * 120.0)
				if track.height_at(o.x, o.z, cache) > -0.5 or track.road_dist(o.x, o.z) < 46.0: continue
				var s := 3.0 + pow(d.f(), 2.0) * 12.0
				var c: Color = track.pal.rock.lerp(track.pal.rock2, d.f()) * 0.8
				lot("rock%d" % d.i(2)).put(Basis.from_euler(Vector3(0, d.f() * TAU, 0)).scaled(Vector3(s, s * (1.1 + d.f() * 0.9), s * (0.7 + d.f() * 0.5))), Vector3(o.x, -s * 0.2, o.z), Color(c.r, c.g, c.b, 0))
			if d.f() < 0.1:
				var o := _row(10.0 if rows > 10 else 0.0, _p) - _row(10.0 if rows > 10 else 0.0, _r) * (260.0 + d.f() * 260.0)
				if track.height_at(o.x, o.z, cache) < -2.0: lot("boat").put(Basis(Vector3.UP, d.f() * TAU).scaled(Vector3.ONE * (1.0 + d.f())), Vector3(o.x, 0, o.z), white)
			if ci % 23 == int(def.seed) % 23: put.call("lighthouse", 10.0, 44.0, 5.0, 1.0, 0.0, white)
	# grass in drifts along the verge, with flowers where the soil is good
	if biome != "city" and tier.grass > 0:
		var lush := 0.35 if biome == "desert" else 1.0
		for kk in rows:
			for sg: float in [-1.0, 1.0]:
				if def.sea and sg < 0.0: continue
				if open and absf(kk - 10.0) * 3.0 < junction.y + 3.0: continue
				var thick := track.noise.n2((s0 + kk * 3.0) / 21.0 + sg * 40.0, 11.3) * 0.5 + 0.55
				for q in int(tier.grass * 1.6 * lush * thick + d.f()):
					var x := 7.6 + pow(d.f(), 1.8) * 16.0
					var kq := kk + d.f()
					var o := gpt(kq, sg * x)
					o.y -= 0.05
					var h := 0.34 + d.f() * 0.5
					var t := 0.7 + d.f() * 0.4
					lot("grass").put2(Basis(Vector3.UP, d.f() * TAU).scaled(Vector3(h * 1.5, h, h * 1.5)), o, Color(t, t * (0.93 + d.f() * 0.12), t * 0.92, 1), Color((2 if d.f() < 0.66 else 3) * 0.25, 0.75, 0.05 + h * 0.03, d.f()))
	if biome != "city" and tier.turf > 0: _turf(biome, open)


# Blades of grass (shaders/turf.gdshader) from the gravel outwards, thicker and taller away from the road, in the colour of the ground.
const FLOWERS := [Color(0.75, 0.72, 0.62), Color(0.72, 0.5, 0.05), Color(0.34, 0.2, 0.6), Color(0.6, 0.09, 0.05)]


func _turf(biome: String, open: bool) -> void:
	var g := Rng.new(int(def.seed) * 577 + ci * 3907 + 3)
	var much: float = tier.turf * {"desert": 0.2, "coast": 0.85, "forest": 1.0}[biome]
	for kk in rows:
		if in_zone(s0 + kk * 3.0) or open and absf(kk + 0.5 - 10.0) * 3.0 < junction.y + 3.5: continue
		for sg: float in [-1.0, 1.0]:
			var soil := gpt(kk + 0.5, sg * 11.0)
			if def.sea and soil.y < 2.4: continue
			var c := track.terrain_color(soil.x, soil.z, soil.y, 1.0)
			if biome == "desert": c = c.lerp(Color(0.2, 0.19, 0.07), 0.55)
			var w := track.noise.n2((s0 + kk * 3.0) / 17.0 + sg * 23.0, 4.7)
			var bloom: Color = FLOWERS[g.i(4)] if biome != "desert" and w > 0.3 and g.f() < 0.5 else Color.BLACK
			for q in int(much * (0.75 + 0.6 * w) + g.f()):
				var x := 7.9 + pow(g.f(), 1.4) * 8.5
				var o := gpt(kk + g.f(), sg * x)
				o.y -= 0.03
				var h := (0.2 + 0.24 * g.f()) * lerpf(0.65, 1.3, clampf((x - 7.9) / 3.5, 0.0, 1.0))
				var t := 0.82 + 0.36 * g.f()
				var s := 1.1 + 0.6 * g.f()
				lot("turf").put2(Basis(Vector3.UP, g.f() * TAU).scaled(Vector3(s, h, s)), o, Color(c.r * t, c.g * t, c.b * t, 1), bloom if g.f() < 0.5 else Color.BLACK)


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
			lot("bit").put(Basis(x, Vector3(0, 0.022, 0), z), (prev + e) * 0.5, Color(0.006, 0.006, 0.006, 0))
			prev = e


func _billboard(kk: int) -> void:
	var sg := 1.0 if def.sea or r.f() < 0.5 else -1.0
	var q := gpt(kk, sg * 19.0)
	var b := face(kk, 1.0)
	var o := q + Vector3(0, 7.6, 0)
	picture(o - _f[kk] * 0.02, -_f[kk], 10.4, 4.55, Paint.uv_ad(r.i(6)), Color(1, 1, 1, 0.2 if def.night else 0.0))
	box("plate", b, o + _f[kk] * 0.2, Vector3(10.8, 4.95, 0.34), Color(0.08, 0.08, 0.085, 0))
	for e: float in [-3.5, 3.5]: box("plate", b, q + b.x * e + _f[kk] * 0.35 + Vector3(0, 2.4, 0), Vector3(0.34, 6.6, 0.34), Color(0.13, 0.13, 0.135, 0))
	box("plate", b, q - _f[kk] * 0.55 + Vector3(0, 5.1, 0), Vector3(10.0, 0.08, 0.7), Color(0.14, 0.14, 0.145, 0))
	for e: float in [-3.6, 0.0, 3.6]:                 # lamps on arms below the picture
		box("bit", b, q + b.x * e - _f[kk] * 0.85 + Vector3(0, 5.25, 0), Vector3(0.05, 0.05, 1.3), Color(0.05, 0.05, 0.05, 0))
		if def.night: lot("halo").put(Basis.from_scale(Vector3.ONE * 1.5), q + b.x * e - _f[kk] * 1.5 + Vector3(0, 5.3, 0), Color(1.0, 0.85, 0.6, 0.5))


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
				box("plate", b, sp + Vector3(0, 3.0, 0), Vector3(0.3, 7.0, 0.3), Color(0.12, 0.12, 0.13, 0))
				for f: float in [-1.0, 1.0]: picture(sp + Vector3(0, 6.6, 0) + _row(kh, _f) * f * 0.17, _row(kh, _f) * f, 3.6, 1.6, Paint.uv_ad(1), Color(1, 1, 1, 0.35 if night else 0.08))
				box("plate", b, sp + Vector3(0, 6.6, 0), Vector3(3.7, 1.7, 0.28), Color(0.04, 0.04, 0.045, 0))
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
				picture(p + Vector3(0, hh * 0.5 - 0.03, 0), look, hh * 0.5, hh, Paint.uv_person(r.i(16) if def.wet else r.i(10)), Color(c, c, c, 1))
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
	var white := Color(1, 1, 1, 0)
	var c := _p[kk]
	for sg: float in [-1.0, 1.0]:
		var p := gpt(kk, sg * 7.6) if not def.city else pt(kk, sg * 7.6) + Vector3(0, KERB, 0)
		var up := c.y + 7.9 - p.y
		for q in 3: lot("truss").put(Basis(b.z, b.x, Vector3(0, up / 9.0, 0)), p + Vector3(0, (q + 0.5) * up / 3.0, 0), white)
		box("plate", b, p + Vector3(0, 0.03, 0), Vector3(1.1, 0.1, 1.1), Color(0.2, 0.2, 0.21, 0))
		hit(kk, sg * 7.6, 0.45)
	for q in 5:
		for y: float in [7.9, 6.1]: lot("truss").put(Basis(b.y, b.z, b.x * (15.7 / 15.0)), c + b.x * ((q - 2.0) * 3.14) + Vector3(0, y, 0), white)
	for e in 9: box("bulb", b, c + b.x * ((e - 4.0) * 1.7) - _f[kk] * 0.42 + Vector3(0, 8.2, 0), Vector3(0.24, 0.24, 0.24), Color(1.0, 0.82, 0.55, 0) * (1.0 if def.night else 0.25))
	box("plate", b, c - _f[kk] * 0.28 + Vector3(0, 7.0, 0), Vector3(15.3, 1.5, 0.05), Color(0.05, 0.05, 0.055, 0))
	picture(c - _f[kk] * 0.32 + Vector3(0, 7.0, 0), -_f[kk], 15.0, 1.4, Paint.uv_gantry(finish), Color(1, 1, 1, 0.3 if def.night else 0.06))
	if not finish: box("plate", b, c - _f[kk] * 0.5 + Vector3(0, 5.55, 0), Vector3(3.5, 0.82, 0.28), Color(0.012, 0.012, 0.013, 0))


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
			picture(c + h * (d + (r.f() - 0.5) * 0.7) + _f[kk] * (r.f() - 0.5) * 3.0 + Vector3(0, top + hh * 0.5 - 0.03, 0), (-h - _f[kk] * 0.5).normalized(), hh * 0.5, hh, Paint.uv_person(r.i(16) if def.wet else r.i(10)), Color(q, q, q, 1))
	box("plate", b, c + h * 19.3 + Vector3(0, 7.6, 0), Vector3(10.2, 0.35, 3.04), Color(0.34, 0.03, 0.02, 0))
	box("plate", b, c + h * 14.3 + Vector3(0, 7.2, 0), Vector3(0.2, 0.9, 3.04), Color(0.6, 0.6, 0.58, 0))
	box("plate", b, c + h * 23.3 + Vector3(0, 2.5, 0), Vector3(0.25, 10.2, 3.04), Color(0.055, 0.058, 0.07, 0))
	if kk % 4 == 0: box("plate", b, c + h * 14.6 + Vector3(0, 3.6, 0), Vector3(0.16, 8.0, 0.16), Color(0.24, 0.25, 0.27, 0))
