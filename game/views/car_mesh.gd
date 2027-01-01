# Civilian vehicles: one merged mesh per type, in a full and a light version. Bodies are skins stretched over stations along the
# car (views/geo.gd, hull), so they have curves and shut lines rather than corners. Paint takes the instance tint; glass is dark
# and glossy, so nothing needs sorting.
class_name CarMesh

const COLORS := ["#e8e8ea", "#b9bcc2", "#101113", "#3a3d42", "#1c3f7a", "#8b1a1a", "#25503a", "#c8a24a", "#5a6b7a", "#f2f2ee"]
# top: height of the body along its centre line, nose to tail; cab: the same for windscreen, roof and rear window; belt: where the
# side windows start; roof: first and last z of the painted roof; ly: heights of head and tail lights
const TYPES := {
	"sedan": {"wid": 1.82, "r": 0.33, "wheels": [1.42, -1.38], "ly": [0.66, 0.8], "y0": 0.22, "belt": 0.94, "roof": [0.34, -0.72], "doors": [0.98, -0.12, -1.18],
		"top": [[2.33, 0.5], [2.28, 0.64], [2.08, 0.75], [1.5, 0.85], [1.0, 0.92], [0.3, 0.94], [-1.0, 0.96], [-1.65, 0.99], [-2.05, 1.0], [-2.23, 0.95], [-2.3, 0.72]],
		"cab": [[1.1, 0.9], [0.74, 1.14], [0.34, 1.37], [-0.08, 1.44], [-0.5, 1.435], [-0.9, 1.36], [-1.32, 1.18], [-1.74, 0.97]]},
	"hatch": {"wid": 1.76, "r": 0.32, "wheels": [1.25, -1.25], "ly": [0.7, 0.92], "y0": 0.22, "belt": 0.96, "roof": [0.36, -1.44], "doors": [0.94, -0.18, -1.1],
		"top": [[1.99, 0.52], [1.94, 0.68], [1.74, 0.79], [1.3, 0.88], [0.94, 0.94], [0.2, 0.96], [-1.0, 0.98], [-1.6, 1.0], [-1.88, 0.98], [-1.96, 0.86], [-1.99, 0.62]],
		"cab": [[1.06, 0.92], [0.72, 1.17], [0.36, 1.4], [-0.1, 1.5], [-0.8, 1.49], [-1.44, 1.42], [-1.74, 1.2], [-1.9, 0.98]]},
	"suv": {"wid": 1.96, "r": 0.39, "wheels": [1.45, -1.45], "ly": [0.88, 1.06], "y0": 0.34, "belt": 1.12, "roof": [0.48, -1.96], "doors": [1.0, -0.14, -1.2], "rails": true,
		"top": [[2.33, 0.62], [2.3, 0.86], [2.16, 0.98], [1.6, 1.06], [1.06, 1.1], [0.2, 1.12], [-1.2, 1.14], [-1.95, 1.16], [-2.2, 1.13], [-2.28, 1.0], [-2.31, 0.66]],
		"cab": [[1.16, 1.08], [0.84, 1.34], [0.48, 1.6], [0.1, 1.73], [-0.9, 1.75], [-1.96, 1.69], [-2.14, 1.44], [-2.24, 1.14]]},
	"pickup": {"wid": 1.94, "r": 0.38, "wheels": [1.55, -1.6], "ly": [0.86, 0.92], "y0": 0.34, "belt": 1.1, "roof": [0.82, -0.22], "doors": [1.22, 0.12, -0.5], "bed": [-0.72, -2.42],
		"top": [[2.44, 0.62], [2.4, 0.86], [2.24, 0.98], [1.75, 1.05], [1.3, 1.08], [0.4, 1.1], [-0.6, 1.1], [-1.5, 1.1], [-2.3, 1.1], [-2.48, 1.08], [-2.54, 0.7]],
		"cab": [[1.42, 1.06], [1.12, 1.33], [0.82, 1.57], [0.5, 1.7], [0.0, 1.72], [-0.3, 1.68], [-0.5, 1.5], [-0.6, 1.1]]},
	"van": {"wid": 1.94, "r": 0.36, "wheels": [1.5, -1.5], "ly": [0.82, 1.1], "y0": 0.28, "belt": 1.2, "roof": [1.42, -2.2], "doors": [1.72, 0.62, -0.6], "panel": 0.5,
		"top": [[2.3, 0.56], [2.27, 0.84], [2.16, 1.02], [1.98, 1.12], [1.75, 1.18], [0.5, 1.2], [-1.0, 1.2], [-1.9, 1.2], [-2.24, 1.2], [-2.32, 1.1], [-2.35, 0.6]],
		"cab": [[2.1, 1.1], [1.84, 1.42], [1.42, 1.82], [1.0, 1.97], [-1.0, 2.0], [-2.16, 1.97], [-2.27, 1.7], [-2.32, 1.2]]},
	"truck": {"wid": 2.4, "r": 0.5, "wheels": [3.2, -2.3, -3.3], "ly": [0.95, 0.85], "y0": 0.5, "belt": 1.5, "roof": [3.62, 2.66], "doors": [3.62, 2.66], "box": true,
		"top": [[3.98, 0.8], [3.96, 1.2], [3.9, 1.42], [3.6, 1.5], [3.1, 1.5], [2.7, 1.5], [2.6, 1.46]],
		"cab": [[3.94, 1.42], [3.84, 1.95], [3.62, 2.42], [3.3, 2.56], [2.9, 2.56], [2.66, 2.52], [2.6, 2.1], [2.58, 1.5]]},
}


static func _paint(g: Geo) -> void: g.paint(1, 1, 1, 0.24, 0.3, Geo.Mode.PAINT, 1.0)
static func _dark(g: Geo, k := 0.02, rough := 0.6) -> void: g.paint(k, -1, -1, rough, 0.1)
static func _chrome(g: Geo) -> void: g.paint(0.84, 0.85, 0.88, 0.14, 0.95, Geo.Mode.METAL)
static func _glass(g: Geo) -> void: g.paint(0.012, 0.016, 0.022, 0.05, 0.3, Geo.Mode.GLASS)


# Height of a polyline at z (the lists run from the front backwards).
static func _h(l: Array, z: float) -> float:
	for i in l.size() - 1:
		if z <= l[i][0] and z >= l[i + 1][0]: return lerpf(l[i][1], l[i + 1][1], (l[i][0] - z) / maxf(0.001, l[i][0] - l[i + 1][0]))
	return l[0][1] if z > l[0][0] else l[-1][1]


static func build(kind: String, lod := 0) -> Geo:
	var d: Dictionary = TYPES[kind]
	var g := Geo.new()
	var hw: float = d.wid * 0.5
	var y0: float = d.y0
	var top: Array = d.top
	var cab: Array = d.cab
	var zf: float = top[0][0]
	var zr: float = top[-1][0]
	var belt: float = d.belt
	var fine := lod == 0
	var body := func() -> void: _paint(g)
	var black := func() -> void: _dark(g, 0.022, 0.55)
	var glass := func() -> void: _glass(g)

	# --- body: bonnet, shoulder with a crease, tumblehome, sill
	var st := []
	for q: Array in top:
		var z: float = q[0]
		var y: float = q[1]
		var end := minf(clampf((zf - z) / 0.5, 0.0, 1.0), clampf((z - zr) / 0.42, 0.0, 1.0))
		var w := hw * lerpf(0.8, 1.0, sqrt(end))
		var low := y0 + 0.16 * (1.0 - end)
		var mid := lerpf(low, y, 0.6)
		st.append([z, [0, y + 0.018], [w * 0.5, y + 0.014], [w * 0.84, y - 0.012], [w * 0.975, y - 0.085], [w, mid], [w * 0.985, lerpf(low, mid, 0.4)], [w * 0.95, low]])
	g.hull(st, [body, body, body, body, body, black], [3, 5], 2 if fine else 1)
	# nose and tail panels close the ends
	for e in 2:
		var q: Array = st[0] if e == 0 else st[-1]
		var n := Vector3(0, 0, 1.0 if e == 0 else -1.0)
		body.call()
		for i in range(1, q.size() - 1):
			var a := Vector3(q[i][0], q[i][1], q[0])
			var b := Vector3(q[i + 1][0], q[i + 1][1], q[0])
			if e == 0: g.quad(Vector3(-b.x, b.y, b.z), b, a, Vector3(-a.x, a.y, a.z), n)
			else: g.quad(b, Vector3(-b.x, b.y, b.z), Vector3(-a.x, a.y, a.z), a, n)
	_dark(g, 0.012, 0.9)
	g.box(d.wid * 0.9, 0.16, zf - zr - 0.3 if not d.get("box") else 8.0, 0, y0 + 0.05, (zf + zr) * 0.5 if not d.get("box") else 0.0)

	# --- cabin: one dark bubble, then the roof and the posts on top of it
	var roof_y := 0.0
	for q: Array in cab: roof_y = maxf(roof_y, q[1])
	var rim := func(z: float, y: float) -> float: return lerpf(hw * 0.93, hw * 0.74, clampf((y - belt) / (roof_y - belt), 0.0, 1.0))
	var cs := []
	for q: Array in cab:
		var w: float = rim.call(q[0], q[1])
		var base := minf(belt - 0.02, q[1] - 0.01)
		cs.append([q[0], [0, q[1]], [w * 0.55, q[1] - 0.006], [w * 0.93, q[1] - 0.045], [lerpf(w, hw * 0.95, 0.12), lerpf(q[1] - 0.045, base, 0.14)], [hw * 0.95, base]])
	g.hull(cs, [glass], [2], 2 if fine else 1)
	var rs := []
	for k in 6:
		var z: float = lerpf(d.roof[0], d.roof[1], k / 5.0)
		var y := _h(cab, z) + 0.01
		var w: float = rim.call(z, y)
		rs.append([z, [0, y + 0.004], [w * 0.55, y], [w * 0.95, y - 0.036], [w * 1.0, y - 0.085]])
	g.hull(rs, [body], [], 1)
	for s: float in [1.0, -1.0]:
		body.call()
		var rail: Array = []
		for q: Array in cab: rail.append(Vector3(s * float(rim.call(q[0], q[1])) * 0.965, q[1] - 0.035, q[0]))
		g.sweep(rail, [0.034], 6 if fine else 4)
		var posts: Array = d.doors.slice(1, -1) if not d.get("box") else []
		if fine: _dark(g, 0.015, 0.3)
		for z: float in posts:
			var yt := _h(cab, z) - 0.06
			g.limb(Vector3(s * (hw * 0.95 + 0.004), belt - 0.02, z), Vector3(s * (float(rim.call(z, yt + 0.06)) + 0.004), yt, z), 0.04, 0.036, 5)
		body.call()
		# the solid corner behind the last window
		var za: float = d.doors[-1]
		var zb: float = cab[-1][0]
		if not d.get("box") and kind != "pickup":
			var pa := Vector3(s * (hw * 0.95 + 0.008), belt - 0.03, za - 0.12)
			var pb := Vector3(s * (hw * 0.95 + 0.008), belt - 0.03, zb + 0.04)
			var ya := _h(cab, za - 0.42)
			var pc := Vector3(s * (float(rim.call(za, ya)) + 0.012), ya - 0.05, za - 0.42)
			var n := Vector3(s, 0.25, 0).normalized()
			if s > 0.0: g.tri(pa, pb, pc, n, n, n)
			else: g.tri(pa, pc, pb, n, n, n)
		if d.has("panel"):                 # delivery van: steel from the front doors back
			var z1: float = d.panel
			for k in 5:
				var a0 := lerpf(z1, zb + 0.1, k / 5.0)
				var a1 := lerpf(z1, zb + 0.1, (k + 1) / 5.0)
				var y1 := _h(cab, a0) - 0.05
				var y2 := _h(cab, a1) - 0.05
				var w1 := float(rim.call(a0, y1)) + 0.02
				var w2 := float(rim.call(a1, y2)) + 0.02
				var b0 := Vector3(s * (hw * 0.95 + 0.012), belt - 0.04, a0)
				var b1 := Vector3(s * (hw * 0.95 + 0.012), belt - 0.04, a1)
				var t0 := Vector3(s * w1, y1, a0)
				var t1 := Vector3(s * w2, y2, a1)
				var n := Vector3(s, 0.2, 0).normalized()
				if s > 0.0: g.quad(b0, b1, t1, t0, n)
				else: g.quad(b1, b0, t0, t1, n)

	if d.has("bed"):
		_dark(g, 0.02, 0.8)
		var b: Array = d.bed
		var m := (float(b[0]) + float(b[1])) * 0.5
		g.box(hw * 1.62, 0.03, float(b[0]) - float(b[1]), 0, 1.127, m)
		body.call()
		for s: float in [1.0, -1.0]: g.box(0.13, 0.05, float(b[0]) - float(b[1]) + 0.12, s * hw * 0.9, 1.14, m)
		g.box(hw * 1.86, 0.05, 0.12, 0, 1.14, float(b[1]) - 0.02)
		_dark(g, 0.03, 0.5)
		if fine:
			for s: float in [1.0, -1.0]: g.limb(Vector3(s * hw * 0.84, 1.14, float(b[0]) + 0.04), Vector3(s * hw * 0.62, 1.66, float(b[0]) + 0.1), 0.035, 0.035, 6)
			g.limb(Vector3(-hw * 0.62, 1.66, float(b[0]) + 0.1), Vector3(hw * 0.62, 1.66, float(b[0]) + 0.1), 0.035, 0.035, 6)
	if d.get("box"): _lorry(g, fine)

	# --- wheels in dark arches with a lip
	for z: float in d.wheels:
		for s: float in [1.0, -1.0]: _wheel(g, Vector3(s * (hw - 0.11), d.r, z), s, d.r, hw, fine, not (d.get("box") and z < 0.0))

	# --- lights
	var tz := zr if not d.get("box") else -4.12
	for s: float in [1.0, -1.0]:
		var x := s * (hw - 0.34)
		if fine:
			_dark(g, 0.012, 0.2)
			g.box(0.4, 0.12, 0.08, x + s * 0.02, float(d.ly[0]) - 0.01, zf + 0.0, 0, s * 0.18, s * 0.05)
			g.box(0.4, 0.15, 0.06, s * (hw - (0.34 if not d.get("box") else 0.5)), d.ly[1], tz - 0.008, 0, s * -0.16, s * -0.04)
		g.paint(1.0, 0.95, 0.86, 0.2, 0.0, Geo.Mode.HEAD, 0.0, 1.0)
		g.box(0.24, 0.05, 0.03, x, d.ly[0] + 0.01, zf + 0.048, 0, s * 0.16, 0)
		if fine: g.box(0.3, 0.014, 0.02, x + s * 0.02, d.ly[0] - 0.05, zf + 0.04, 0, s * 0.2, s * 0.12)
		g.paint(1.0, 0.03, 0.015, 0.3, 0.0, Geo.Mode.TAIL, 0.0, 1.0)
		var xt := s * (hw - (0.34 if not d.get("box") else 0.5))
		g.box(0.3, 0.045, 0.03, xt, d.ly[1] + 0.03, tz - 0.04, 0, s * -0.16, 0)
		g.box(0.05, 0.1, 0.03, xt + s * 0.13, d.ly[1] - 0.02, tz - 0.03, 0, s * -0.3, 0)
	if kind in ["sedan", "suv", "hatch"]:            # a lit bar from side to side
		g.paint(1.0, 0.03, 0.015, 0.3, 0.0, Geo.Mode.TAIL, 0.0, 0.6).box(hw * 1.2, 0.018, 0.02, 0, d.ly[1] + 0.05, tz - 0.022)
	if fine: _trim(g, d, hw, zf, tz, rim)
	return g


static func _wheel(g: Geo, c: Vector3, s: float, r: float, hw: float, fine: bool, arch: bool) -> void:
	_dark(g, 0.006, 0.95)
	if arch:
		g.disc(r + 0.075, 0.02, s * (hw + 0.002), c.y + 0.02, c.z, 18 if fine else 12)
		if fine:
			_paint(g)
			g.ring(Vector3(s * (hw + 0.004), c.y + 0.02, c.z), r + 0.085, 0.018, 1.3, 16, 5, -1.9, 1.9)
	g.paint(0.014, -1, -1, 0.88, 0.0, Geo.Mode.PLAIN)
	g.disc(r, 0.24, c.x + s * 0.025, c.y, c.z, 20 if fine else 12)
	g.paint(0.5, 0.51, 0.54, 0.28, 0.9, Geo.Mode.METAL)
	var x := c.x + s * 0.15
	if not fine:
		_dark(g, 0.02, 0.6)
		g.disc(r * 0.66, 0.008, x - s * 0.008, c.y, c.z, 10)
		g.paint(0.46, 0.46, 0.48, 0.3, 0.9, Geo.Mode.METAL)
		for k in 5: g.box(0.016, r * 0.6, 0.06, x, c.y + cos(k / 5.0 * TAU) * r * 0.36, c.z + sin(k / 5.0 * TAU) * r * 0.36, k / 5.0 * TAU)
		return
	g.ring(Vector3(x - s * 0.006, c.y, c.z), r * 0.66, 0.02, 1.0, 18, 4)
	_dark(g, 0.02, 0.6)
	g.disc(r * 0.64, 0.01, x - s * 0.03, c.y, c.z, 14)
	g.paint(0.46, 0.46, 0.48, 0.3, 0.9, Geo.Mode.METAL)
	for k in 5:
		var a := k / 5.0 * TAU
		for e: float in [-0.13, 0.13]: g.box(0.026, r * 0.58, 0.034, x, c.y + cos(a + e) * r * 0.37, c.z + sin(a + e) * r * 0.37, a + e)
	g.disc(r * 0.16, 0.03, x, c.y, c.z, 10)


# What one only sees up close: shut lines, handles, mirrors, grille, bumpers, plates, wipers, exhausts.
static func _trim(g: Geo, d: Dictionary, hw: float, zf: float, tz: float, rim: Callable) -> void:
	var y0: float = d.y0
	var belt: float = d.belt
	var lorry: bool = d.get("box", false)
	for s: float in [1.0, -1.0]:
		var zs: Array = d.doors
		_dark(g, 0.008, 0.8)
		for z: float in zs: g.box(0.008, belt - y0 - 0.2, 0.012, s * hw * 1.0, (belt + y0) * 0.5 - 0.02, z, 0, 0, s * 0.02)
		if not lorry: g.box(0.01, 0.012, float(zs[0]) - float(zs[-1]), s * hw * 0.99, y0 + 0.15, (float(zs[0]) + float(zs[-1])) * 0.5)
		_chrome(g)
		for z: float in zs.slice(0, -1): g.box(0.022, 0.018, 0.13, s * (hw + 0.006), belt - 0.16, z - 0.86 if zs.size() > 2 else z - 0.7)
		_dark(g, 0.02, 0.5)
		g.box(0.012, 0.022, float(zs[0]) - float(d.cab[-1][0]) - 0.3, s * (hw * 0.955), belt - 0.018, (float(zs[0]) + float(d.cab[-1][0])) * 0.5 + 0.1)
		# mirror
		var zm: float = float(zs[0]) - 0.08
		g.limb(Vector3(s * hw * 0.93, belt + 0.03, zm), Vector3(s * (hw + 0.1), belt + 0.08, zm + 0.02), 0.014, 0.012, 5)
		_paint(g)
		g.ball(Vector3(s * (hw + 0.14), belt + 0.11, zm + 0.02), 0.085, 1.0, 0.72, 0.6, 10, 6)
		g.paint(0.9, 0.92, 0.95, 0.02, 1.0, Geo.Mode.METAL).box(0.13, 0.085, 0.01, s * (hw + 0.14), belt + 0.11, zm - 0.03)
		if d.get("rails"):
			_dark(g, 0.03, 0.4)
			g.limb(Vector3(s * hw * 0.68, 1.8, 0.2), Vector3(s * hw * 0.68, 1.8, -1.7), 0.018, 0.018, 6)
			for z: float in [0.2, -0.75, -1.7]: g.limb(Vector3(s * hw * 0.68, 1.72, z), Vector3(s * hw * 0.68, 1.8, z), 0.014, 0.014, 5)
	# nose
	_dark(g, 0.012, 0.5)
	g.box(hw * 1.02, 0.13, 0.05, 0, float(d.ly[0]) - 0.06, zf + 0.01)
	g.box(hw * 1.5, 0.13, 0.06, 0, y0 + 0.13, zf + 0.0)
	_chrome(g)
	for k in 3: g.box(hw * 0.96, 0.01, 0.014, 0, float(d.ly[0]) - 0.1 + k * 0.04, zf + 0.04)
	g.ball(Vector3(0, float(d.ly[0]) + 0.02, zf + 0.03), 0.045, 1, 1, 0.3, 10, 5)
	_dark(g, 0.02, 0.6)
	g.box(hw * 1.66, 0.03, 0.1, 0, y0 + 0.05, zf - 0.02)
	# tail
	g.box(hw * 1.5, 0.16, 0.05, 0, y0 + 0.14, tz + 0.01)
	if not lorry:
		_chrome(g)
		for s: float in [1.0, -1.0]: g.tube(Vector3(s * hw * 0.58, y0 + 0.08, tz + 0.1), Vector3(s * hw * 0.58, y0 + 0.08, tz - 0.05), [0.034, 0.036], 10)
		_dark(g, 0.004, 0.9)
		for s: float in [1.0, -1.0]: g.limb(Vector3(s * hw * 0.58, y0 + 0.08, tz + 0.02), Vector3(s * hw * 0.58, y0 + 0.08, tz - 0.046), 0.03, 0.03, 8)
	g.paint(0.78, 0.78, 0.75, 0.45)
	g.box(0.48, 0.11, 0.016, 0, y0 + 0.2, zf + 0.045)
	g.box(0.48, 0.11, 0.016, 0, 0.95 if lorry else float(d.ly[1]) - 0.16, tz - 0.02)
	g.paint(0.04, 0.05, 0.1, 0.5)
	for e: Array in [[y0 + 0.2, zf + 0.0535], [0.95 if lorry else float(d.ly[1]) - 0.16, tz - 0.0285]]:
		for k in 6: g.box(0.034, 0.055, 0.004, (k - 2.5) * 0.062, e[0], e[1])
	# wipers
	_dark(g, 0.01, 0.6)
	var a := Vector3(0.1, _h(d.cab, float(d.cab[0][0]) - 0.02) + 0.02, float(d.cab[0][0]) - 0.02)
	for s: float in [0.0, 1.0]: g.limb(a + Vector3(s * hw * 0.5 - hw * 0.3, 0, 0), a + Vector3(s * hw * 0.5 + hw * 0.12, 0.05, -0.05), 0.008, 0.006, 4)


# The box of the lorry: ribbed sides, doors with their bars, bumper, side guards, marker lamps, flaps.
static func _lorry(g: Geo, fine: bool) -> void:
	g.paint(0.72, 0.72, 0.7, 0.5, 0.1, Geo.Mode.SHEET)
	g.box(2.44, 2.9, 6.5, 0, 2.3, -0.9)
	_dark(g, 0.02, 0.8)
	g.box(1.0, 0.36, 7.0, 0, 0.74, -0.6)
	g.box(2.3, 0.1, 0.1, 0, 0.5, -4.1)
	if not fine: return
	g.paint(0.45, 0.46, 0.48, 0.4, 0.7, Geo.Mode.STEEL)
	for x: float in [-1.2, 1.2]:
		for z: float in [2.34, -4.14]: g.box(0.09, 2.96, 0.09, x, 2.3, z)
	for y: float in [0.86, 3.75]:
		g.box(2.5, 0.09, 0.08, 0, y, -4.15)
		for x: float in [-1.22, 1.22]: g.box(0.06, 0.09, 6.5, x, y, -0.9)
	for x: float in [-0.5, -0.16, 0.16, 0.5]: g.limb(Vector3(x, 0.95, -4.18), Vector3(x, 3.66, -4.18), 0.02, 0.02, 5)
	_dark(g, 0.01, 0.8)
	g.box(0.02, 2.8, 0.02, 0, 2.3, -4.16)
	for x: float in [-0.95, 0.95]: g.box(0.5, 0.42, 0.02, x, 0.5, -3.95)
	g.paint(0.5, 0.5, 0.5, 0.5, 0.5, Geo.Mode.STEEL)
	for s: float in [1.0, -1.0]: for y: float in [0.55, 0.8]: g.box(0.03, 0.1, 3.2, s * 1.14, y, 0.5)
	g.paint(1.0, 0.45, 0.05, 0.3, 0, Geo.Mode.GLOW, 0, 0.6)
	for s: float in [1.0, -1.0]: for k in 4: g.box(0.02, 0.05, 0.08, s * 1.235, 0.95, 1.8 - k * 1.7)
	g.paint(1.0, 0.03, 0.015, 0.3, 0.0, Geo.Mode.TAIL, 0.0, 0.8)
	for s: float in [1.0, -1.0]: g.box(0.1, 0.05, 0.03, s * 1.1, 3.66, -4.18)
