# Mesh builder: parts go in as shapes with a paint and material, one merged ArrayMesh comes out.
# Vertex data: COLOR = square root of the linear base colour (dark plastics keep their precision in 8 bits), alpha = how much
# of the instance's tint it takes. CUSTOM0 = roughness, metal, emission / 8, surface mode / 32. UV = tread, weave, seams.
class_name Geo
extends RefCounted

enum Mode { PLAIN, TYRE, METAL, PAINT, LEATHER, PAD, SKIN, TAIL, HEAD, RED, AMBER, GREEN, FLASH, LAMP, GLOW, GLASS, CONCRETE, WOOD, STEEL, ROCK, BRICK, RENDER, SHEET, CARBON, RIBS, SHELL, SPIN, ANY }

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var u := PackedVector2Array()
var m := PackedByteArray()
var xf := Transform3D.IDENTITY

var _c := Color(1, 1, 1, 0)
var _m := PackedByteArray([128, 0, 0, 0])


# Set the paint for the shapes that follow.
func paint(r: float, g := -1.0, b := -1.0, rough := 0.6, metal := 0.0, mode := Mode.PLAIN, tint := 0.0, emit := 0.0) -> Geo:
	if g < 0.0: g = r; b = r
	_c = Color(sqrt(minf(r, 1.0)), sqrt(minf(g, 1.0)), sqrt(minf(b, 1.0)), tint)
	_m = PackedByteArray([int(clampf(rough, 0.0, 1.0) * 255.0), int(clampf(metal, 0.0, 1.0) * 255.0), int(clampf(emit / 8.0, 0.0, 1.0) * 255.0), int(mode) * 8])
	return self


func _p(p: Vector3, nn: Vector3, uv := Vector2.ZERO) -> void:
	v.append(xf * p)
	n.append((xf.basis * nn).normalized())
	c.append(_c)
	u.append(uv)
	m.append_array(_m)


# Counter-clockwise seen from outside; Godot wants clockwise, so the last two swap.
func tri(a: Vector3, b: Vector3, d: Vector3, na: Vector3, nb: Vector3, nd: Vector3, ua := Vector2.ZERO, ub := Vector2.ZERO, ud := Vector2.ZERO) -> void:
	_p(a, na, ua)
	_p(d, nd, ud)
	_p(b, nb, ub)


func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, nn: Vector3, uv := Rect2(0, 0, 1, 1)) -> void:
	var p := uv.position
	var q := uv.end
	tri(a, b, d, nn, nn, nn, p, Vector2(q.x, p.y), q)
	tri(a, d, e, nn, nn, nn, p, q, Vector2(p.x, q.y))


# Grid of points (rows x cols) with normals: the skin of every smooth shape below.
func sheet(pts: PackedVector3Array, nor: PackedVector3Array, cols: int, flip := false, uvs := PackedVector2Array()) -> void:
	var rows := pts.size() / cols
	var has := uvs.size() == pts.size()
	for r in rows - 1:
		for i in cols - 1:
			var a := r * cols + i
			var b := a + 1
			var d := a + cols
			var e := d + 1
			var ua := uvs[a] if has else Vector2.ZERO
			var ub := uvs[b] if has else Vector2.ZERO
			var ud := uvs[d] if has else Vector2.ZERO
			var ue := uvs[e] if has else Vector2.ZERO
			if flip:
				tri(pts[a], pts[d], pts[b], nor[a], nor[d], nor[b], ua, ud, ub)
				tri(pts[b], pts[d], pts[e], nor[b], nor[d], nor[e], ub, ud, ue)
			else:
				tri(pts[a], pts[b], pts[d], nor[a], nor[b], nor[d], ua, ub, ud)
				tri(pts[b], pts[e], pts[d], nor[b], nor[e], nor[d], ub, ue, ud)


func box(w: float, h: float, d: float, x := 0.0, y := 0.0, z := 0.0, rx := 0.0, ry := 0.0, rz := 0.0) -> Geo:
	var t := Transform3D(Basis.from_euler(Vector3(rx, ry, rz), EULER_ORDER_XYZ), Vector3(x, y, z))
	var hw := w * 0.5
	var hh := h * 0.5
	var hd := d * 0.5
	for ax in 3:
		for sg: float in [1.0, -1.0]:
			var nn := Vector3.ZERO
			nn[ax] = sg
			var a := Vector3.ZERO
			var b := Vector3.ZERO
			a[(ax + 1) % 3] = 1.0
			b[(ax + 2) % 3] = sg
			var s := Vector3(hw, hh, hd)
			quad(t * ((nn - a - b) * s), t * ((nn + a - b) * s), t * ((nn + a + b) * s), t * ((nn - a + b) * s), t.basis * nn)
	return self


static func _frame(d: Vector3) -> Basis:
	var y := d.normalized()
	var x := Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD
	x = (x - y * y.dot(x)).normalized()
	return Basis(x, y, x.cross(y))


# Surface of revolution from A to B with radii sampled evenly along it.
func tube(a: Vector3, b: Vector3, radii: Array, seg := 12, cap := false, v0 := 0.0, v1 := 1.0) -> Geo:
	var d := b - a
	var ln := d.length()
	var f := _frame(d)
	var rows := radii.size()
	var pts := PackedVector3Array()
	var nor := PackedVector3Array()
	var uvs := PackedVector2Array()
	for r in rows:
		var t := float(r) / (rows - 1)
		var r0: float = radii[maxi(0, r - 1)]
		var r1: float = radii[mini(rows - 1, r + 1)]
		var slope := (r0 - r1) / (ln * (mini(rows - 1, r + 1) - maxi(0, r - 1)) / (rows - 1))
		for i in seg + 1:
			var th := float(i) / seg * TAU
			var o := f.x * cos(th) + f.z * sin(th)
			pts.append(a + d * t + o * float(radii[r]))
			nor.append((o + f.y * slope).normalized())
			uvs.append(Vector2(float(i) / seg, lerpf(v0, v1, t)))
	sheet(pts, nor, seg + 1, true, uvs)
	if cap:
		for e in 2:
			var q := a if e == 0 else b
			var nn := -f.y if e == 0 else f.y
			var rr: float = radii[0] if e == 0 else radii[-1]
			if rr < 0.001: continue
			for i in seg:
				var t0 := float(i) / seg * TAU
				var t1 := float(i + 1) / seg * TAU
				var p0 := q + (f.x * cos(t0) + f.z * sin(t0)) * rr
				var p1 := q + (f.x * cos(t1) + f.z * sin(t1)) * rr
				if e == 0: tri(q, p0, p1, nn, nn, nn)
				else: tri(q, p1, p0, nn, nn, nn)
	return self


func limb(a: Vector3, b: Vector3, ra: float, rb: float, seg := 10) -> Geo:
	return tube(a, b, [ra, rb], seg, true)


func ball(p: Vector3, r: float, sx := 1.0, sy := 1.0, sz := 1.0, seg := 12, rows := 8) -> Geo:
	var s := Vector3(sx, sy, sz) * r
	var pts := PackedVector3Array()
	var nor := PackedVector3Array()
	for j in rows + 1:
		var ph := float(j) / rows * PI
		for i in seg + 1:
			var th := float(i) / seg * TAU
			var o := Vector3(sin(ph) * cos(th), cos(ph), sin(ph) * sin(th))
			pts.append(p + o * s)
			nor.append((o / Vector3(sx, sy, sz)).normalized())
	sheet(pts, nor, seg + 1, false)
	return self


# Wheel-like solid with its axle along X.
func disc(r: float, w: float, x: float, y: float, z: float, seg := 20) -> Geo:
	return tube(Vector3(x - w * 0.5, y, z), Vector3(x + w * 0.5, y, z), [r, r], seg, true)


# Ring in the YZ plane, axle along X, from angle a0 to a1 (0 = up, turning towards +Z). `sx` widens it sideways.
func ring(p: Vector3, big: float, small: float, sx := 1.0, seg := 30, seg2 := 10, a0 := 0.0, a1 := TAU, tread := 0.0) -> Geo:
	var pts := PackedVector3Array()
	var nor := PackedVector3Array()
	var uvs := PackedVector2Array()
	for i in seg + 1:
		var th := lerpf(a0, a1, float(i) / seg)
		var o := Vector3(0, cos(th), sin(th))
		for j in seg2 + 1:
			var q := float(j) / seg2 * TAU
			var s := Vector3(sin(q) * sx, 0, 0) + o * cos(q)
			pts.append(p + o * big + Vector3(sin(q) * small * sx, 0, 0) + o * cos(q) * small)
			nor.append((Vector3(sin(q) / sx, 0, 0) + o * cos(q)).normalized())
			uvs.append(Vector2(float(i) / seg * tread, float(j) / seg2))
	sheet(pts, nor, seg2 + 1, false, uvs)
	return self


static func smooth(pts: Array, sub := 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	var k := pts.size()
	for i in k:
		var p0 := Vector2(pts[(i - 1 + k) % k][0], pts[(i - 1 + k) % k][1])
		var p1 := Vector2(pts[i][0], pts[i][1])
		var p2 := Vector2(pts[(i + 1) % k][0], pts[(i + 1) % k][1])
		var p3 := Vector2(pts[(i + 2) % k][0], pts[(i + 2) % k][1])
		for j in sub: out.append(p1.cubic_interpolate(p2, p0, p3, float(j) / sub))
	return out


# Side profile ([z, y] points) extruded across the width with rounded edges. `taper(z, y)` narrows it.
func profile(pts: Array, width: float, bevel: float, spline := false, taper := Callable(), crease := 0.7, bseg := 3) -> Geo:
	var poly := smooth(pts) if spline else PackedVector2Array(pts.map(func(q: Array) -> Vector2: return Vector2(q[0], q[1])))
	var k := poly.size()
	var area := 0.0
	for i in k: area += poly[i].cross(poly[(i + 1) % k])
	if area < 0.0: poly.reverse()
	var en: Array[Vector2] = []                     # outward normal of the edge leaving each point
	for i in k: en.append((poly[(i + 1) % k] - poly[i]).orthogonal().normalized())
	if (en[0].dot((poly[1] - poly[0]).rotated(-PI / 2))) < 0.0:
		for i in k: en[i] = -en[i]
	var miter: Array[Vector2] = []
	for i in k:
		var a := en[(i - 1 + k) % k]
		var b := en[i]
		var h := (a + b).normalized() if (a + b).length() > 0.01 else b
		miter.append(h / maxf(0.45, h.dot(b)))
	var hw := width * 0.5
	var bw := minf(bevel, hw)
	var rings: Array = []                            # [x, inset, how far the normal has turned to the side]
	for j in bseg + 1:
		var th := float(j) / bseg * PI * 0.5
		rings.append([hw - bw + bw * sin(th), bevel * 0.8 * (1.0 - cos(th)), th])
	var place := func(q: Vector2, x: float) -> Vector3:
		return Vector3(x * (taper.call(q.x, q.y) if taper.is_valid() else 1.0), q.y, q.x)
	for i in k:
		var i1 := (i + 1) % k
		var na := en[i]
		var nb := en[i]
		if absf(en[(i - 1 + k) % k].angle_to(en[i])) < crease: na = (en[(i - 1 + k) % k] + en[i]).normalized()
		if absf(en[i].angle_to(en[i1])) < crease: nb = (en[i] + en[i1]).normalized()
		var strip: Array = []
		for j in range(rings.size() - 1, -1, -1): strip.append([-rings[j][0], rings[j][1], -rings[j][2]])
		for j in rings.size(): strip.append(rings[j])
		for j in strip.size() - 1:
			var s0: Array = strip[j]
			var s1: Array = strip[j + 1]
			if absf(s0[0] - s1[0]) < 1e-5 and absf(s0[1] - s1[1]) < 1e-5: continue
			var pa: Vector3 = place.call(poly[i] - miter[i] * s0[1], s0[0])
			var pb: Vector3 = place.call(poly[i1] - miter[i1] * s0[1], s0[0])
			var pc: Vector3 = place.call(poly[i1] - miter[i1] * s1[1], s1[0])
			var pd: Vector3 = place.call(poly[i] - miter[i] * s1[1], s1[0])
			var q0 := Vector3(sin(s0[2]), na.y * cos(s0[2]), na.x * cos(s0[2]))
			var q1 := Vector3(sin(s0[2]), nb.y * cos(s0[2]), nb.x * cos(s0[2]))
			var q2 := Vector3(sin(s1[2]), nb.y * cos(s1[2]), nb.x * cos(s1[2]))
			var q3 := Vector3(sin(s1[2]), na.y * cos(s1[2]), na.x * cos(s1[2]))
			if (pb - pa).cross(pc - pa).dot(q0 + q1 + q2 + q3) >= 0.0:
				tri(pa, pb, pc, q0, q1, q2)
				tri(pa, pc, pd, q0, q2, q3)
			else:
				tri(pa, pc, pb, q0, q2, q1)
				tri(pa, pd, pc, q0, q3, q2)
	var cap := PackedVector2Array()
	for i in k: cap.append(poly[i] - miter[i] * float(rings[-1][1]))
	var idx := Geometry2D.triangulate_polygon(poly)          # same corners as the inset face, and never self-crossing
	for sg: float in [1.0, -1.0]:
		var nn := Vector3(sg, 0, 0)
		for t in range(0, idx.size(), 3):
			var a: Vector3 = place.call(cap[idx[t]], hw * sg)
			var b: Vector3 = place.call(cap[idx[t + 1]], hw * sg)
			var d: Vector3 = place.call(cap[idx[t + 2]], hw * sg)
			if (b - a).cross(d - a).x * sg >= 0.0: tri(a, b, d, nn, nn, nn)
			else: tri(a, d, b, nn, nn, nn)
	return self


# Skin over elliptical ribs: [centre, half width, back depth, front depth, colour index]. `side` is the rib's width axis.
func loft(ribs: Array, side: Vector3, colours: Array, seg := 18) -> Geo:
	var cols := seg + 1
	var pts := PackedVector3Array()
	var uvs := PackedVector2Array()
	for r in ribs.size():
		var up: Vector3 = (ribs[mini(r + 1, ribs.size() - 1)][0] - ribs[maxi(r - 1, 0)][0]).normalized()
		var back := side.cross(up).normalized()
		if back.z > 0.0: back = -back
		for i in cols:
			var th := float(i) / seg * TAU
			var s := sin(th)
			pts.append(ribs[r][0] + side * cos(th) * float(ribs[r][1]) + back * s * float(ribs[r][2] if s >= 0.0 else ribs[r][3]))
			uvs.append(Vector2(float(i) / seg, float(r) / (ribs.size() - 1)))
	var nor := PackedVector3Array()
	for r in ribs.size():
		for i in cols:
			var i0 := (i - 1 + seg) % seg
			var i1 := (i + 1) % seg
			var du := pts[r * cols + i1] - pts[r * cols + i0]
			var dv := pts[mini(r + 1, ribs.size() - 1) * cols + i] - pts[maxi(r - 1, 0) * cols + i]
			var q := du.cross(dv).normalized()
			if q.dot(pts[r * cols + i] - ribs[r][0]) < 0.0: q = -q
			nor.append(q)
	for r in ribs.size() - 1:
		(colours[ribs[r][4]] as Callable).call()
		var a := pts.slice(r * cols, (r + 2) * cols)
		var b := nor.slice(r * cols, (r + 2) * cols)
		var out := (a[1] - a[0]).cross(a[cols] - a[0]).dot(b[0]) < 0.0
		sheet(a, b, cols, out, uvs.slice(r * cols, (r + 2) * cols))
	return self


# Free-form skin. `at(u, v)` gives the point for u round the shape and v along it, both 0..1; `ink(u, v)` sets the paint of each cell.
# Seen from outside, u runs anticlockwise when v points towards you; `flip` for shapes wound the other way.
func skin(cols: int, rows: int, at: Callable, ink := Callable(), flip := false) -> Geo:
	var pts := PackedVector3Array()
	var w := cols + 1
	for r in rows + 1: for i in w: pts.append(at.call(float(i) / cols, float(r) / rows))
	var nor := PackedVector3Array()
	for r in rows + 1:
		for i in w:
			var du := pts[r * w + (i + 1 if i < cols else 1)] - pts[r * w + (i - 1 if i > 0 else cols - 1)]
			var dv := pts[mini(r + 1, rows) * w + i] - pts[maxi(r - 1, 0) * w + i]
			var q := du.cross(dv)
			if q.length_squared() < 1e-14: q = (pts[mini(r + 1, rows) * w + i] - pts[maxi(r - 1, 0) * w + i]) * (-1.0 if r == 0 else 1.0) if r in [0, rows] else Vector3.UP
			nor.append(q.normalized() * (-1.0 if flip else 1.0))
	for r in rows:
		for i in cols:
			if ink.is_valid(): ink.call((i + 0.5) / cols, (r + 0.5) / rows)
			var a := r * w + i
			var ua := Vector2(float(i) / cols, float(r) / rows)
			var ue := Vector2((i + 1.0) / cols, (r + 1.0) / rows)
			if flip:
				tri(pts[a], pts[a + w], pts[a + 1], nor[a], nor[a + w], nor[a + 1], ua, Vector2(ua.x, ue.y), Vector2(ue.x, ua.y))
				tri(pts[a + 1], pts[a + w], pts[a + w + 1], nor[a + 1], nor[a + w], nor[a + w + 1], Vector2(ue.x, ua.y), Vector2(ua.x, ue.y), ue)
			else:
				tri(pts[a], pts[a + 1], pts[a + w], nor[a], nor[a + 1], nor[a + w], ua, Vector2(ue.x, ua.y), Vector2(ua.x, ue.y))
				tri(pts[a + 1], pts[a + w + 1], pts[a + w], nor[a + 1], nor[a + w + 1], nor[a + w], Vector2(ue.x, ua.y), ue, Vector2(ua.x, ue.y))
	return self


# Bodywork. Stations run along z, each [z, [x, y], [x, y] ...] from the top down one side, all with the same number of points; the
# other side is a mirror image. `inks[i]` paints the strip below point i, `sharp` lists the points that are creases, `sub` adds
# smooth stations in between.
func hull(st: Array, inks: Array, sharp := [], sub := 1, sides := [1.0, -1.0]) -> Geo:
	var n: int = st[0].size() - 1
	var rows: Array = []
	for j in st.size():
		for k in (sub if j < st.size() - 1 else 1):
			var t := float(k) / sub
			var row := PackedVector3Array()
			for i in n:
				var f := func(q: int) -> Vector3:
					var e: Array = st[clampi(q, 0, st.size() - 1)]
					return Vector3(e[i + 1][0], e[i + 1][1], e[0])
				row.append(f.call(j) if t == 0.0 else (f.call(j) as Vector3).cubic_interpolate(f.call(j + 1), f.call(j - 1), f.call(j + 2), t))
			rows.append(row)
	var m0 := rows.size()
	var face := func(i: int, j: int, at: int) -> Vector3:          # normal of strip i at station j, seen from its point `at`
		var along: Vector3 = rows[mini(j + 1, m0 - 1)][at] - rows[maxi(j - 1, 0)][at]
		var down: Vector3 = rows[j][i + 1] - rows[j][i]
		if down.length_squared() < 1e-10: down = rows[clampi(j + (1 if j == 0 else -1), 0, m0 - 1)][i + 1] - rows[clampi(j + (1 if j == 0 else -1), 0, m0 - 1)][i]
		return along.cross(down).normalized()
	var out := 1.0
	var mid: Vector3 = face.call(n / 2 - 1 if n > 2 else 0, m0 / 2, n / 2)
	var c := Vector3.ZERO
	for q: Vector3 in rows[m0 / 2]: c += q / n
	if mid.dot(Vector3(maxf(rows[m0 / 2][n / 2].x, 0.01), rows[m0 / 2][n / 2].y - c.y, 0)) < 0.0: out = -1.0
	for sg: float in sides:
		var fl := Vector3(sg, 1, 1)
		for i in n - 1:
			(inks[mini(i, inks.size() - 1)] as Callable).call()
			for j in m0 - 1:
				var q: Array = []
				for e: Array in [[j, i], [j, i + 1], [j + 1, i + 1], [j + 1, i]]:
					var v0: Vector3 = face.call(i, e[0], e[1])
					if e[1] == i and i > 0 and i not in sharp: v0 = (v0 + face.call(i - 1, e[0], e[1])).normalized()
					elif e[1] == i + 1 and i + 1 < n - 1 and (i + 1) not in sharp: v0 = (v0 + face.call(i + 1, e[0], e[1])).normalized()
					q.append([(rows[e[0]][e[1]] as Vector3) * fl, v0 * out * fl, Vector2(float(e[0]) / (m0 - 1), float(e[1]) / (n - 1))])
				if ((q[1][0] - q[0][0]) as Vector3).cross(q[2][0] - q[0][0]).dot(q[0][1] + q[1][1] + q[2][1] + q[3][1]) < 0.0: q = [q[0], q[3], q[2], q[1]]
				if (q[0][0] as Vector3).distance_squared_to(q[1][0]) > 1e-10 and (q[1][0] as Vector3).distance_squared_to(q[2][0]) > 1e-10: tri(q[0][0], q[1][0], q[2][0], q[0][1], q[1][1], q[2][1], q[0][2], q[1][2], q[2][2])
				if (q[2][0] as Vector3).distance_squared_to(q[3][0]) > 1e-10 and (q[3][0] as Vector3).distance_squared_to(q[0][0]) > 1e-10: tri(q[0][0], q[2][0], q[3][0], q[0][1], q[2][1], q[3][1], q[0][2], q[2][2], q[3][2])
	return self


func add(o: Geo, t := Transform3D.IDENTITY) -> Geo:
	for i in o.v.size():
		v.append(xf * (t * o.v[i]))
		n.append((xf.basis * (t.basis * o.n[i])).normalized())
	c.append_array(o.c)
	u.append_array(o.u)
	m.append_array(o.m)
	if t.basis.determinant() * xf.basis.determinant() < 0.0:       # mirrored: turn the new triangles round again
		for i in range(v.size() - o.v.size(), v.size(), 3):
			var a := v[i + 1]; v[i + 1] = v[i + 2]; v[i + 2] = a
			a = n[i + 1]; n[i + 1] = n[i + 2]; n[i + 2] = a
			var q := c[i + 1]; c[i + 1] = c[i + 2]; c[i + 2] = q
			var w := u[i + 1]; u[i + 1] = u[i + 2]; u[i + 2] = w
			for k in 4:
				var e := m[(i + 1) * 4 + k]; m[(i + 1) * 4 + k] = m[(i + 2) * 4 + k]; m[(i + 2) * 4 + k] = e
	return self


func tris() -> int:
	return v.size() / 3


# Merged, indexed mesh. Tangents only when the material will use a normal map.
func mesh(material: Material = null, tangents := false) -> ArrayMesh:
	var am := ArrayMesh.new()
	if v.is_empty(): return am
	var cnt := v.size()
	var mf := PackedFloat32Array()
	mf.resize(cnt * 4)
	for i in cnt * 4: mf[i] = m[i]
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_CUSTOM0] = mf
	var st := SurfaceTool.new()
	st.create_from_arrays(a)             # SurfaceTool welds float data; the material bytes are packed again below
	st.index()
	if tangents: st.generate_tangents()
	var b := st.commit_to_arrays()
	mf = b[Mesh.ARRAY_CUSTOM0]
	var mb := PackedByteArray()
	mb.resize(mf.size())
	for i in mf.size(): mb[i] = int(mf[i])
	b[Mesh.ARRAY_CUSTOM0] = mb
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	if material != null: am.surface_set_material(0, material)
	return am


# Tube bent along a path: fingers, chain links, pipes.
func sweep(path: Array, radii: Array, seg := 6, closed := false) -> Geo:
	var pts := PackedVector3Array()
	var nor := PackedVector3Array()
	var k := path.size()
	var ref := Vector3.ZERO
	for r in k + (1 if closed else 0):
		var i := r % k
		var a: Vector3 = path[(i - 1 + k) % k] if closed else path[maxi(0, i - 1)]
		var b: Vector3 = path[(i + 1) % k] if closed else path[mini(k - 1, i + 1)]
		var d := (b - a).normalized()
		if ref == Vector3.ZERO: ref = _frame(d).x
		ref = (ref - d * ref.dot(d)).normalized()
		var z := ref.cross(d)
		for j in seg + 1:
			var th := float(j) / seg * TAU
			var o := ref * cos(th) + z * sin(th)
			pts.append(path[i] + o * float(radii[mini(i, radii.size() - 1)]))
			nor.append(o)
	sheet(pts, nor, seg + 1, true)
	return self
