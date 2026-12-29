# Procedural route: the centre-line and the terrain it cuts through, all from the track seed.
class_name Track
extends RefCounted

const STEP := 3.0        # metres between centre-line samples
const RH := 5.5          # paved half-width
const SH := 9.5          # outer edge of the shoulder
const START_S := 60.0
const CELL := 10.0       # terrain lattice

const PAL := {
	"coast": {"grass": "#76823f", "dry": "#a8935a", "rock": "#8a7862", "rock2": "#6f6050", "sand": "#d2bf96", "gravel": "#8c8474"},
	"desert": {"grass": "#c29a6a", "dry": "#cfab7c", "rock": "#a85f3c", "rock2": "#7d442e", "sand": "#d6b68a", "gravel": "#a59074"},
	"forest": {"grass": "#4b6631", "dry": "#666d3c", "rock": "#6c6862", "rock2": "#55524d", "sand": "#5a4936", "gravel": "#6c675d"},
	"city": {"grass": "#3c3e42", "dry": "#46484c", "rock": "#34363a", "rock2": "#2c2e31", "sand": "#3c3e42", "gravel": "#55575b"},
}

var def: Dictionary
var noise: Noise2
var pal := {}
var finish: float
var length: float
var n: int
var curv: PackedFloat32Array
var P: PackedFloat32Array
var T: PackedFloat32Array
var R: PackedFloat32Array
var Up: PackedFloat32Array
var xz0: float
var xz: PackedFloat32Array
var gx0: float
var gz0: float
var gw: int
var gh: int
var _gxi: PackedInt32Array      # lattice column / row of every centre-line sample
var _gzi: PackedInt32Array
var _h := {}                    # lattice heights the game thread has needed so far

# hot copies of def values
var _base_y: float
var _hill_amp: float
var _hill_len: float
var _detail: float
var _m0: float
var _m1: float
var _m2: float
var _m3: float
var _blend: float
var _desert: bool
var _sea: bool


func _init(d: Dictionary) -> void:
	def = d
	noise = Noise2.new(int(d.seed) + 101)
	for k: String in PAL[d.biome]:
		pal[k] = U.lin(PAL[d.biome][k])
	finish = d.length
	_base_y = d.baseY
	_hill_amp = d.hillAmp
	_hill_len = d.hillLen
	_detail = d.detailAmp
	_m0 = d.mtn[0]
	_m1 = d.mtn[1]
	_m2 = d.mtn[2]
	_m3 = d.mtn[3]
	_blend = d.blendEnd
	_desert = d.biome == "desert"
	_sea = d.sea
	_path()
	_grid()


func base_height(x: float, z: float) -> float:
	return _base_y + _hill_amp * noise.fbm(x / _hill_len, z / _hill_len, 3)


func _path() -> void:
	var rnd := Rng.new(int(def.seed))
	var total: float = def.length + 700.0
	n = int(floorf(total / STEP)) + 1
	length = (n - 1) * STEP
	curv = PackedFloat32Array()
	curv.resize(n)
	var i := int(floorf(200.0 / STEP))
	var heading := 0.0
	var last := int(floorf((def.length - 260.0) / STEP))
	while i < last:
		i += int(floorf(lerpf(def.straight[0], def.straight[1], rnd.f()) / STEP))
		var rad := lerpf(def.radius[0], def.radius[1], pow(rnd.f(), 1.4))
		var ang := lerpf(def.turn[0], def.turn[1], rnd.f())
		var dir := -1.0 if rnd.f() < 0.5 else 1.0
		if absf(heading + dir * ang) > def.maxHeading:
			dir = -1.0 if heading > 0.0 else 1.0
		var arc := ang * rad
		var ease_ := minf(70.0, arc * 0.5)
		var len_ := arc + ease_
		var m := int(ceilf(len_ / STEP))
		if i + m >= last:
			break
		for k in m:
			var t := k * STEP
			var w := minf(minf(1.0, t / ease_), (len_ - t) / ease_)
			curv[i + k] = dir * (w * w * (3.0 - 2.0 * w)) / rad
		heading += dir * ang
		i += m
	var px := PackedFloat32Array()
	var pz := PackedFloat32Array()
	px.resize(n)
	pz.resize(n)
	var x := 0.0
	var z := 0.0
	var h := 0.0
	for j in n:
		px[j] = x
		pz[j] = z
		h += curv[j] * STEP
		x += sin(h) * STEP
		z += cos(h) * STEP
	var py := PackedFloat32Array()
	py.resize(n)
	for j in n:
		py[j] = base_height(px[j], pz[j])
	py = _blur(py, U.jround(def.roadSmooth / STEP), 3)
	P = PackedFloat32Array(); P.resize(n * 3)
	T = PackedFloat32Array(); T.resize(n * 3)
	R = PackedFloat32Array(); R.resize(n * 3)
	Up = PackedFloat32Array(); Up.resize(n * 3)
	var bank: float = def.bank
	for j in n:
		var a := maxi(0, j - 1)
		var b := mini(n - 1, j + 1)
		var tx := px[b] - px[a]
		var ty := py[b] - py[a]
		var tz := pz[b] - pz[a]
		var tl := 1.0 / sqrt(tx * tx + ty * ty + tz * tz)
		tx *= tl
		ty *= tl
		tz *= tl
		var rx := -tz
		var rz := tx
		var rl := 1.0 / sqrt(rx * rx + rz * rz)
		rx *= rl
		rz *= rl
		var ux := -rz * ty
		var uy := rz * tx - rx * tz
		var uz := rx * ty
		var bk := clampf(curv[j] * bank, -0.075, 0.075)
		var cb := cos(bk)
		var sb := sin(bk)
		var o := j * 3
		P[o] = px[j]; P[o + 1] = py[j]; P[o + 2] = pz[j]
		T[o] = tx; T[o + 1] = ty; T[o + 2] = tz
		R[o] = rx * cb + ux * sb; R[o + 1] = uy * sb; R[o + 2] = rz * cb + uz * sb
		Up[o] = ux * cb - rx * sb; Up[o + 1] = uy * cb; Up[o + 2] = uz * cb - rz * sb
	# road x as a function of world z (heading stays below 90 degrees, so z only ever grows)
	xz0 = pz[0] - 600.0
	var zn := pz[n - 1] + 600.0
	var m2 := int(ceilf((zn - xz0) / 4.0)) + 1
	xz = PackedFloat32Array()
	xz.resize(m2)
	var kk := 0
	for j in m2:
		var zq := xz0 + j * 4.0
		while kk < n - 2 and pz[kk + 1] < zq:
			kk += 1
		var dz := pz[kk + 1] - pz[kk]
		var t2 := clampf((zq - pz[kk]) / (dz if dz != 0.0 else 1.0), 0.0, 1.0)
		xz[j] = lerpf(px[kk], px[kk + 1], t2)


static func _blur(src: PackedFloat32Array, radius: int, passes: int) -> PackedFloat32Array:
	var a := src.duplicate()
	var b := PackedFloat32Array()
	var cnt := src.size()
	b.resize(cnt)
	for ps in passes:
		for i in cnt:
			var s := 0.0
			var i0 := maxi(0, i - radius)
			var i1 := mini(cnt - 1, i + radius)
			for k in range(i0, i1 + 1):
				s += a[k]
			b[i] = s / (i1 - i0 + 1)
		var t := a
		a = b
		b = t
	return a


func road_x_at(z: float) -> float:
	var f := clampf((z - xz0) / 4.0, 0.0, xz.size() - 1.001)
	var i := int(f)
	return lerpf(xz[i], xz[i + 1], f - i)


# Fills `o` with position, tangent, right, up and curvature at distance s.
func sample(s: float, o: TrackSample) -> TrackSample:
	var f := clampf(s / STEP, 0.0, n - 1.001)
	var i := int(f)
	var t := f - i
	var a := i * 3
	var b := a + 3
	o.x = P[a] + (P[b] - P[a]) * t; o.y = P[a + 1] + (P[b + 1] - P[a + 1]) * t; o.z = P[a + 2] + (P[b + 2] - P[a + 2]) * t
	o.tx = T[a] + (T[b] - T[a]) * t; o.ty = T[a + 1] + (T[b + 1] - T[a + 1]) * t; o.tz = T[a + 2] + (T[b + 2] - T[a + 2]) * t
	o.rx = R[a] + (R[b] - R[a]) * t; o.ry = R[a + 1] + (R[b + 1] - R[a + 1]) * t; o.rz = R[a + 2] + (R[b + 2] - R[a + 2]) * t
	o.ux = Up[a] + (Up[b] - Up[a]) * t; o.uy = Up[a + 1] + (Up[b + 1] - Up[a + 1]) * t; o.uz = Up[a + 2] + (Up[b + 2] - Up[a + 2]) * t
	o.curv = curv[i] + (curv[i + 1] - curv[i]) * t
	return o


# --------------------------------------------------------------- terrain
func terrain_h(x: float, z: float, dist: float, road_y: float) -> float:
	var h := base_height(x, z)
	if _detail != 0.0:
		h += noise.fbm(x / 38.0, z / 38.0, 3) * _detail * U.sstep(12.0, 60.0, dist)
	if _m2 > 0.0 or _m3 > 0.0:
		var k := U.sstep(_m0, _m1, dist)
		var f := noise.fbm(x / 230.0 + 7.3, z / 230.0 - 2.1, 4)
		h += k * (_m2 + _m3 * (U.sstep(-0.12, 0.2, f) if _desert else 0.5 + 0.5 * f))
	if _sea:
		h = lerpf(h, -14.0, U.sstep(15.0, 78.0, x - road_x_at(z)))
	return lerpf(road_y - 0.6, h, U.sstep(11.0, _blend, dist))


func _grid() -> void:
	var min_x := 1e9
	var max_x := -1e9
	var min_z := 1e9
	var max_z := -1e9
	for i in n:
		var x := P[i * 3]
		var z := P[i * 3 + 2]
		if x < min_x: min_x = x
		if x > max_x: max_x = x
		if z < min_z: min_z = z
		if z > max_z: max_z = z
	gx0 = min_x - 470.0
	gz0 = min_z - 470.0
	gw = int(ceilf((max_x - min_x + 940.0) / CELL)) + 1
	gh = int(ceilf((max_z - min_z + 940.0) / CELL)) + 1
	_gxi = PackedInt32Array()
	_gzi = PackedInt32Array()
	_gxi.resize(n)
	_gzi.resize(n)
	for i in n:
		_gxi[i] = U.jround((P[i * 3] - gx0) / CELL)
		_gzi[i] = U.jround((P[i * 3 + 2] - gz0) / CELL)


# Nearest centre-line sample to a lattice point: every sample counts within 70 m, every third one out to 460 m.
# Returns (index or -1, distance).
func nearest(ix: int, iz: int) -> Vector2:
	var x := ix * CELL + gx0
	var z := iz * CELL + gz0
	# z only grows along the route: start where it matches and walk both ways until it cannot get closer
	var lo := 0
	var hi := n - 1
	while lo < hi:
		var mid := (lo + hi) >> 1
		if P[mid * 3 + 2] < z: lo = mid + 1
		else: hi = mid
	var best := 1e12
	var bi := -1
	var k := lo - lo % 3
	var i := k
	while i >= 0:
		var dz := P[i * 3 + 2] - z
		if dz * dz > best or _gzi[i] < iz - 46: break
		if absi(_gzi[i] - iz) <= 46 and absi(_gxi[i] - ix) <= 46:
			var dx := P[i * 3] - x
			var d2 := dx * dx + dz * dz
			if d2 < best or (d2 == best and i < bi): best = d2; bi = i
		i -= 3
	i = k + 3
	while i < n:
		var dz := P[i * 3 + 2] - z
		if dz * dz > best or _gzi[i] > iz + 46: break
		if absi(_gzi[i] - iz) <= 46 and absi(_gxi[i] - ix) <= 46:
			var dx := P[i * 3] - x
			var d2 := dx * dx + dz * dz
			if d2 < best: best = d2; bi = i
		i += 3
	if best < 12000.0:
		i = maxi(0, lo - 40)
		while i < n and _gzi[i] <= iz + 7:
			if _gzi[i] >= iz - 7 and absi(_gxi[i] - ix) <= 7:
				var dx := P[i * 3] - x
				var dz := P[i * 3 + 2] - z
				var d2 := dx * dx + dz * dz
				if d2 < best: best = d2; bi = i
			i += 1
	return Vector2(bi, 470.0 if bi < 0 else sqrt(best))


func lattice(ix: int, iz: int) -> float:
	var q := nearest(ix, iz)
	return terrain_h(ix * CELL + gx0, iz * CELL + gz0, q.y, 0.0 if q.x < 0.0 else P[int(q.x) * 3 + 1])


# Ground height anywhere, from the lattice. Builder threads pass their own cache.
func height_at(x: float, z: float, cache: Dictionary = _h) -> float:
	var fx := clampf((x - gx0) / CELL, 0.0, gw - 1.001)
	var fz := clampf((z - gz0) / CELL, 0.0, gh - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var a := lerpf(_cached(cache, ix, iz), _cached(cache, ix + 1, iz), tx)
	return lerpf(a, lerpf(_cached(cache, ix, iz + 1), _cached(cache, ix + 1, iz + 1), tx), tz)


func _cached(cache: Dictionary, ix: int, iz: int) -> float:
	var k := iz * gw + ix
	var v = cache.get(k)
	if v == null:
		v = Vector2(lattice(ix, iz), 0.0).x      # heights are stored in single precision
		cache[k] = v
	return v


func road_dist(x: float, z: float) -> float:
	return nearest(clampi(U.jround((x - gx0) / CELL), 0, gw - 1), clampi(U.jround((z - gz0) / CELL), 0, gh - 1)).y


func terrain_color(x: float, z: float, y: float, ny: float) -> Color:
	var n1 := noise.fbm(x / 90.0, z / 90.0, 2) * 0.5 + 0.5
	var nb := noise.n2(x / 17.0, z / 17.0) * 0.5 + 0.5
	var c: Color = pal.grass.lerp(pal.dry, U.sstep(0.32, 0.72, n1)) * (0.82 + 0.34 * nb)
	var rock := U.sstep(0.88, 0.66, ny)
	if _desert:
		rock = maxf(rock, U.sstep(0.93, 0.8, ny))
	if rock > 0.0:
		var band := 0.5 + 0.5 * sin(y * 0.6 + n1 * 4.0)
		c = c.lerp(pal.rock.lerp(pal.rock2, band) * (0.85 + 0.3 * nb), rock)
	if _sea:
		c = c.lerp(pal.sand * (0.7 if y < 0.8 else 1.0), U.sstep(5.0, 1.6, y))
	c.a = 1.0
	return c


# Ground under a rider at lateral offset x: the banked road, then the shoulder, then the hillside.
func ground_y(o: TrackSample, x: float) -> float:
	var ax := absf(x)
	if ax <= RH:
		return o.y + o.ry * x
	var e := o.y + o.ry * signf(x) * RH
	if def.city:
		return e + 0.16
	var th := height_at(o.x + o.rx * x, o.z + o.rz * x)
	return th if ax >= SH else lerpf(e, th, (ax - RH) / (SH - RH))
