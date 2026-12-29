# Civilian cars: one merged mesh per type. Paint takes the instance tint; glass is dark and glossy so nothing needs sorting.
class_name CarMesh

const COLORS := ["#e8e8ea", "#b9bcc2", "#101113", "#3a3d42", "#1c3f7a", "#8b1a1a", "#25503a", "#c8a24a", "#5a6b7a", "#f2f2ee"]
# low: body profile up to the belt line; cab: [z0 belt, z0 roof, z1 roof, z1 belt, belt y, roof y]
const TYPES := {
	"sedan": {"wid": 1.82, "r": 0.33, "wheels": [1.42, -1.38], "ly": [0.68, 0.8], "low": [[2.28, 0.3], [2.3, 0.6], [2.08, 0.78], [0.95, 0.9], [0.9, 0.93], [-1.55, 0.93], [-1.62, 0.98], [-2.22, 0.94], [-2.3, 0.6], [-2.26, 0.3]], "cab": [0.94, 0.32, -0.88, -1.64, 0.92, 1.42]},
	"hatch": {"wid": 1.76, "r": 0.32, "wheels": [1.25, -1.25], "ly": [0.7, 0.84], "low": [[1.98, 0.3], [2.0, 0.62], [1.78, 0.82], [0.92, 0.93], [-1.92, 0.95], [-2.0, 0.62], [-1.96, 0.3]], "cab": [0.92, 0.4, -1.5, -1.93, 0.93, 1.47]},
	"suv": {"wid": 1.96, "r": 0.39, "wheels": [1.45, -1.45], "ly": [0.88, 0.98], "low": [[2.3, 0.38], [2.34, 0.86], [2.12, 1.03], [1.0, 1.1], [-2.28, 1.1], [-2.32, 0.38]], "cab": [1.0, 0.56, -2.02, -2.27, 1.08, 1.74]},
	"pickup": {"wid": 1.94, "r": 0.38, "wheels": [1.55, -1.6], "ly": [0.86, 0.92], "bed": true, "low": [[2.4, 0.4], [2.45, 0.86], [2.2, 1.0], [1.2, 1.08], [-2.5, 1.08], [-2.55, 0.4]], "cab": [1.2, 0.82, -0.3, -0.44, 1.06, 1.72]},
	"van": {"wid": 1.94, "r": 0.36, "wheels": [1.5, -1.5], "ly": [0.82, 1.0], "panel": true, "low": [[2.2, 0.35], [2.3, 0.9], [2.05, 1.22], [-2.32, 1.22], [-2.35, 0.35]], "cab": [2.04, 1.58, -2.26, -2.33, 1.2, 1.98]},
	"truck": {"wid": 2.4, "r": 0.5, "wheels": [3.2, -2.3, -3.3], "ly": [0.95, 0.85], "box": true, "low": [[3.95, 0.55], [3.98, 1.45], [2.6, 1.45], [2.6, 0.55]], "cab": [3.95, 3.84, 2.7, 2.66, 1.44, 2.5]},
}


static func build(kind: String, lod := 0) -> Geo:
	var d: Dictionary = TYPES[kind]
	var g := Geo.new()
	var paint := func() -> void: g.paint(1, 1, 1, 0.34, 0.45, Geo.Mode.PAINT, 1.0)
	var dark := func(k: float, rough := 0.6) -> void: g.paint(k, -1, -1, rough, 0.1)
	var chrome := func() -> void: g.paint(0.84, 0.85, 0.88, 0.16, 0.95, Geo.Mode.METAL)
	var wid: float = d.wid
	var cab: Array = d.cab
	var yb: float = cab[4]
	var yt: float = cab[5]
	var hb := wid * 0.45
	var ht := hb * 0.86
	var tum := func(_z: float, y: float) -> float: return lerpf(1.0, 0.86, U.sstep(yb, yt, y))
	var bs := 1 if lod else 3
	paint.call()
	g.profile(d.low, wid, 0.09, false, Callable(), 0.5, bs)
	g.profile([[cab[1] + 0.05, yt - 0.075], [cab[1] - 0.06, yt], [cab[2] + 0.06, yt], [cab[2] - 0.05, yt - 0.075]], ht * 2.0 + 0.05, 0.03, false, Callable(), 0.7, 1)
	if d.get("panel"): g.box(hb * 2.0 + 0.03, yt - yb - 0.1, 2.3, 0, (yb + yt) / 2.0 - 0.02, -1.1)
	g.paint(0.012, 0.016, 0.022, 0.05, 0.3, Geo.Mode.GLASS)
	g.profile([[cab[0], yb - 0.02], [cab[1], yt - 0.05], [cab[2], yt - 0.05], [cab[3], yb - 0.02]], hb * 2.0, 0.03, false, tum, 0.7, 1)
	var zf := -9.0
	var zr := 9.0
	for q: Array in d.low:
		zf = maxf(zf, q[0])
		zr = minf(zr, q[0])
	if d.get("box"): zr = -4.1
	var y0: float = d.low[0][1]
	if d.get("box"):
		g.paint(0.9, -1, -1, 0.5, 0.1, Geo.Mode.PAINT)
		g.box(2.44, 2.9, 6.3, 0, 2.2, -0.95)
		dark.call(0.03)
		g.box(1.1, 0.5, 6.4, 0, 0.72, -0.9)
		dark.call(0.2)
		g.box(2.47, 0.06, 6.34, 0, 0.78, -0.9)
	if d.get("bed"):
		dark.call(0.03)
		g.box(wid - 0.22, 0.04, 1.9, 0, 1.09, -1.45)
	dark.call(0.02, 0.8)
	g.box(wid * 0.94, 0.2, zf - zr - 0.14, 0, y0 + 0.02, (zf + zr) / 2.0)
	for z: float in d.wheels:
		for s: float in [1.0, -1.0]:
			var x := s * (wid / 2.0 - 0.12)
			dark.call(0.012, 0.9)
			g.disc(d.r + 0.07, 0.03, s * (wid / 2.0 - 0.005), d.r + 0.02, z, 10 if lod else 20)
			dark.call(0.016, 0.88)
			g.disc(d.r, 0.25, x, d.r, z, 10 if lod else 22)
			g.paint(0.45, 0.47, 0.5, 0.35, 0.9, Geo.Mode.METAL)
			if lod: g.disc(d.r * 0.6, 0.02, x + s * 0.125, d.r, z, 8)
			else:
				g.ring(Vector3(x + s * 0.12, d.r, z), d.r * 0.62, 0.02, 1.0, 20, 5)
				for k in 5:
					var a := k / 5.0 * TAU
					g.limb(Vector3(x + s * 0.126, d.r, z), Vector3(x + s * 0.12, d.r + cos(a) * d.r * 0.6, z + sin(a) * d.r * 0.6), 0.03, 0.022, 5)
	for s: float in [1.0, -1.0]:
		g.paint(1.0, 0.95, 0.86, 0.2, 0.0, Geo.Mode.HEAD, 0.0, 1.0)
		g.box(0.36, 0.1, 0.06, s * (wid / 2.0 - 0.33), d.ly[0], zf - 0.005)
		g.paint(1.0, 0.03, 0.015, 0.3, 0.0, Geo.Mode.TAIL, 0.0, 1.0)
		g.box(0.32, 0.09, 0.06, s * (wid / 2.0 - (0.5 if d.get("box") else 0.3)), d.ly[1], zr + 0.005)
	if lod: return g
	# --- trim you can only see up close
	for s: float in [1.0, -1.0]:
		paint.call()
		g.limb(Vector3(s * (hb - 0.02), yb - 0.02, cab[0]), Vector3(s * (ht - 0.01), yt - 0.04, cab[1]), 0.045, 0.04, 6)
		g.limb(Vector3(s * (hb - 0.02), yb - 0.02, cab[3]), Vector3(s * (ht - 0.01), yt - 0.04, cab[2]), 0.05, 0.045, 6)
		if cab[1] - cab[2] > 1.4:
			var zm: float = (cab[1] + cab[2]) / 2.0 + 0.1
			g.limb(Vector3(s * (hb + 0.005), yb - 0.02, zm), Vector3(s * (ht + 0.012), yt - 0.04, zm), 0.04, 0.04, 6)
		g.box(0.16, 0.1, 0.07, s * (hb + 0.13), yb + 0.1, cab[0] - 0.12)
		dark.call(0.02)
		g.limb(Vector3(s * (hb - 0.02), yb + 0.03, cab[0] - 0.04), Vector3(s * (hb + 0.07), yb + 0.09, cab[0] - 0.12), 0.012, 0.011, 5)
		g.box(0.44, 0.15, 0.05, s * (wid / 2.0 - 0.33), d.ly[0], zf - 0.025)
		g.box(0.4, 0.14, 0.05, s * (wid / 2.0 - (0.5 if d.get("box") else 0.3)), d.ly[1], zr + 0.025)
		if not d.get("box"):
			var ys := y0 + 0.16
			var zs := [cab[0] - 0.12, (cab[1] + cab[2]) / 2.0 + 0.1, maxf(cab[3] + 0.1, cab[2] - 0.1)]
			for z: float in zs: g.box(0.012, yb - ys - 0.06, 0.018, s * (wid / 2.0 + 0.001), (yb + ys) / 2.0, z)
			g.box(0.012, 0.012, zs[0] - zs[2], s * (wid / 2.0 + 0.001), ys + 0.05, (zs[0] + zs[2]) / 2.0)
			chrome.call()
			g.box(0.01, 0.016, zs[0] - zs[2] - 0.1, s * (wid / 2.0 + 0.003), yb - 0.03, (zs[0] + zs[2]) / 2.0)
			for z: float in zs.slice(0, 2): g.box(0.02, 0.014, 0.1, s * (wid / 2.0 + 0.008), yb - 0.15, z - 0.12)
	dark.call(0.035)
	g.box(wid * 0.99, 0.17, 0.12, 0, y0 + 0.1, zf - 0.02)
	g.box(wid * 0.99, 0.17, 0.12, 0, y0 + 0.1, zr + 0.02)
	dark.call(0.012)
	g.box(wid * 0.5, 0.15, 0.04, 0, d.ly[0] - 0.02, zf + 0.005)
	chrome.call()
	for k in 4: g.box(wid * 0.44, 0.011, 0.014, 0, d.ly[0] - 0.075 + k * 0.045, zf + 0.03)
	g.box(wid * 0.74, 0.018, 0.03, 0, y0 + 0.165, zf + 0.045)
	g.box(wid * 0.7, 0.018, 0.03, 0, y0 + 0.165, zr - 0.045)
	g.paint(0.8, 0.8, 0.78, 0.5)
	g.box(0.46, 0.12, 0.02, 0, y0 + 0.13, zf + 0.05)
	g.box(0.46, 0.12, 0.02, 0, 0.9 if d.get("box") else y0 + 0.3, zr - 0.05)
	return g
