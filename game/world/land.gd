# Landmarks of the open country: things big enough to ride towards. Conventions as in world/props.gd (+X faces the road).
class_name Land


static func build(kind: String) -> Geo:
	var g := Geo.new()
	match kind:
		"barn":                # 11 x 17 m, hipped roof, white-framed doors towards the road
			g.paint(0.3, 0.075, 0.05, 0.9, 0, Geo.Mode.WOOD)
			g.box(11, 5.4, 17, 0, 2.1, 0)
			g.paint(0.3, 0.075, 0.05, 0.9, 0, Geo.Mode.WOOD)
			var pr := [[5.5, 4.8], [3.6, 7.6], [0.0, 9.0], [-3.6, 7.6], [-5.5, 4.8]]
			for s: float in [1.0, -1.0]:
				for k in range(1, 4):
					var a := Vector3(pr[0][0], pr[0][1], s * 8.5)
					var b := Vector3(pr[k][0], pr[k][1], s * 8.5)
					var c := Vector3(pr[k + 1][0], pr[k + 1][1], s * 8.5)
					var n := Vector3(0, 0, s)
					if s > 0.0: g.tri(a, b, c, n, n, n)
					else: g.tri(a, c, b, n, n, n)
			g.paint(0.34, 0.33, 0.32, 0.6, 0.3, Geo.Mode.SHEET)
			for k in 4:
				var p := Vector3(pr[k][0], pr[k][1], 0)
				var q := Vector3(pr[k + 1][0], pr[k + 1][1], 0)
				var d := q - p
				g.box(d.length() + 0.5, 0.14, 18.2, (p.x + q.x) * 0.5, (p.y + q.y) * 0.5 + 0.08, 0, 0, 0, atan2(d.y, d.x))
			g.paint(0.66, 0.64, 0.6, 0.8)
			for z: float in [-2.1, 0.0, 2.1]: g.box(0.12, 4.0, 0.22, 5.54, 2.0, z)
			for y: float in [0.1, 3.95]: g.box(0.12, 0.22, 4.4, 5.54, y, 0)
			for z: float in [-1.05, 1.05]:
				for e: float in [1.0, -1.0]: g.box(0.1, 4.1, 0.18, 5.53, 2.0, z, e * 0.47)
			g.paint(0.02, 0.018, 0.015, 0.9)
			for z: float in [-6.0, 6.0]: g.box(0.1, 1.2, 1.4, 5.5, 2.6, z)
		"silo":
			g.paint(0.5, 0.51, 0.52, 0.45, 0.5, Geo.Mode.SHEET)
			g.tube(Vector3(0, -1, 0), Vector3(0, 11, 0), [2.1, 2.1], 18)
			g.paint(0.6, 0.61, 0.62, 0.35, 0.6, Geo.Mode.STEEL)
			g.tube(Vector3(0, 11, 0), Vector3(0, 12.6, 0), [2.14, 1.9, 1.2, 0.05], 18)
			for y: float in [2.0, 4.5, 7.0, 9.5]: g.tube(Vector3(0, y, 0), Vector3(0, y + 0.12, 0), [2.16, 2.16], 18)
			g.box(0.1, 11.5, 0.5, 2.2, 5.6, 0)
		"turbine":             # 62 m to the hub, blades turn in the shader
			g.paint(0.72, 0.73, 0.74, 0.4, 0, Geo.Mode.PAINT)
			g.tube(Vector3(0, -2, 0), Vector3(0, 61, 0), [2.0, 1.6, 1.25, 1.0], 12)
			g.box(3.0, 3.0, 8.0, 0, 62.3, -0.6)
			var at := g.v.size()
			g.paint(0.74, 0.75, 0.76, 0.4, 0, Geo.Mode.SPIN)
			g.ball(Vector3(0, 62, 4.2), 1.5, 1, 1, 1.1, 10, 6)
			for k in 3:
				g.xf = Transform3D(Basis(Vector3.BACK, k * TAU / 3.0), Vector3(0, 62, 4.4))
				g.profile([[0.0, 0.8], [0.35, 4.0], [0.2, 12.0], [0.05, 27.0], [-0.05, 27.0], [-0.2, 12.0], [-0.35, 4.0], [-0.1, 0.8]], 1.7, 0.3, false, func(_z: float, y: float) -> float: return lerpf(1.0, 0.25, clampf(y / 27.0, 0.0, 1.0)), 0.7, 1)
			g.xf = Transform3D.IDENTITY
			_hub(g, at, Vector2(62, 0))
		"windpump":            # 9 m lattice tower with a fan, a trough at its foot
			g.paint(0.4, 0.38, 0.36, 0.6, 0.4, Geo.Mode.STEEL)
			for a: float in [-1.0, 1.0]:
				for b: float in [-1.0, 1.0]: g.limb(Vector3(a * 1.2, -0.3, b * 1.2), Vector3(a * 0.15, 9.0, b * 0.15), 0.05, 0.04, 4)
			for y: float in [1.5, 3.5, 5.5, 7.5]:
				var h := lerpf(1.2, 0.15, y / 9.0)
				for s: float in [-1.0, 1.0]:
					g.box(h * 2.0, 0.05, 0.05, 0, y, s * h)
					g.box(0.05, 0.05, h * 2.0, s * h, y, 0)
			g.box(0.05, 0.9, 1.5, 0, 9.3, -1.9)
			g.limb(Vector3(0, 9.3, -1.6), Vector3(0, 9.3, 0.6), 0.05, 0.05, 5)
			var at := g.v.size()
			g.paint(0.55, 0.54, 0.52, 0.5, 0.5, Geo.Mode.SPIN)
			for k in 14:
				g.xf = Transform3D(Basis(Vector3.BACK, k * TAU / 14.0), Vector3(0, 9.3, 0.6))
				g.box(0.3, 0.95, 0.02, 0, 0.85, 0, 0, 0.5)
			g.xf = Transform3D.IDENTITY
			_hub(g, at, Vector2(9.3, 0))
			g.paint(0.35, 0.34, 0.32, 0.8, 0, Geo.Mode.CONCRETE).box(1.1, 0.6, 3.0, 2.4, 0.25, 0)
			g.paint(0.05, 0.12, 0.14, 0.08, 0, Geo.Mode.GLASS).box(0.9, 0.02, 2.8, 2.4, 0.56, 0)
		"mast":                # 58 m radio mast with its red lamps
			for k in 10:
				g.paint(0.6, 0.05, 0.03, 0.6) if k % 2 else g.paint(0.68, 0.68, 0.66, 0.6)
				var y := k * 5.8
				for c in 3:
					var a := c * TAU / 3.0
					var p := Vector3(cos(a), 0, sin(a)) * 0.9
					var n := Vector3(cos(a + TAU / 3.0), 0, sin(a + TAU / 3.0)) * 0.9
					g.box(0.12, 5.8, 0.12, p.x, y + 2.9, p.z)
					g.limb(p + Vector3(0, y, 0), n + Vector3(0, y + 5.8, 0), 0.04, 0.04, 3)
			g.paint(1.0, 0.04, 0.02, 0.4, 0, Geo.Mode.GLOW, 0, 3.0)
			for y: float in [29.0, 58.0]: g.ball(Vector3(0, y, 0), 0.5, 1, 1, 1, 6, 4)
		"lighthouse":
			for k in 5:
				g.paint(0.72, 0.71, 0.68, 0.7, 0, Geo.Mode.RENDER) if k % 2 == 0 else g.paint(0.55, 0.045, 0.03, 0.7, 0, Geo.Mode.RENDER)
				g.tube(Vector3(0, k * 4.0, 0), Vector3(0, k * 4.0 + 4.0, 0), [3.4 - k * 0.28, 3.12 - k * 0.28], 16)
			g.paint(0.1, 0.1, 0.11, 0.5, 0.5, Geo.Mode.METAL)
			g.tube(Vector3(0, 20, 0), Vector3(0, 20.4, 0), [3.0, 3.0], 16, true)
			for k in 12: g.box(0.06, 1.1, 0.06, cos(k * TAU / 12.0) * 2.85, 20.9, sin(k * TAU / 12.0) * 2.85)
			g.tube(Vector3(0, 21.4, 0), Vector3(0, 21.46, 0), [2.9, 2.9], 16)
			g.paint(1.0, 0.85, 0.55, 0.2, 0, Geo.Mode.LAMP, 0, 3.0).tube(Vector3(0, 20.4, 0), Vector3(0, 22.8, 0), [1.3, 1.3], 12)
			g.paint(0.5, 0.04, 0.03, 0.5).tube(Vector3(0, 22.8, 0), Vector3(0, 24.4, 0), [1.9, 1.2, 0.05], 14)
			g.paint(0.7, 0.69, 0.66, 0.8, 0, Geo.Mode.RENDER).box(7, 3.2, 8, 0.5, 1.4, 7)
			g.paint(0.45, 0.06, 0.04, 0.8, 0, Geo.Mode.SHEET)
			for s: float in [1.0, -1.0]: g.box(4.4, 0.16, 8.8, 0.5 + s * 1.85, 3.9, 7, 0, 0, -s * 0.42)
		"butte": _butte(g)
		"logs":                # felled trunks waiting for the lorry
			var spots := [[0.0, 0.0], [0.86, 0.0], [-0.86, 0.0], [0.43, 0.74], [-0.43, 0.74], [0.0, 1.48]]
			for k in spots.size():
				var r := 0.4 + 0.04 * ((k * 7) % 3)
				var c := Vector3(spots[k][0], spots[k][1] + 0.4, ((k * 5) % 3 - 1) * 0.3)
				g.paint(0.13, 0.09, 0.06, 0.95, 0, Geo.Mode.ROCK).tube(c - Vector3(0, 0, 3.4), c + Vector3(0, 0, 3.4), [r, r * 0.97, r * 0.92], 10)
				for s: float in [-1.0, 1.0]:
					g.paint(0.5, 0.33, 0.17, 0.9, 0, Geo.Mode.WOOD).limb(c + Vector3(0, 0, s * 3.38), c + Vector3(0, 0, s * 3.41), r * 0.9, r * 0.9, 10)
		"boat":                # a sail on the horizon
			g.paint(0.75, 0.75, 0.73, 0.4, 0, Geo.Mode.PAINT)
			g.hull([[5.2, [0.05, 1.3], [0.04, 0.9], [0, 0.2]], [2.5, [1.1, 1.15], [0.9, 0.5], [0, -0.3]], [-2.5, [1.3, 1.05], [1.1, 0.4], [0, -0.3]], [-4.2, [1.0, 1.05], [0.9, 0.5], [0, 0.0]]], [func() -> void: pass], [1], 2)
			g.paint(0.3, 0.2, 0.1, 0.7).box(1.9, 0.06, 6.0, 0, 1.06, -1.0)
			g.paint(0.8, 0.8, 0.78, 0.5).limb(Vector3(0, 1, 0.6), Vector3(0, 13.5, 0.4), 0.09, 0.05, 5)
			g.paint(0.82, 0.8, 0.74, 0.9)
			for s: float in [1.0, -1.0]:
				var n := Vector3(s, 0.1, 0)
				var a := [Vector3(0.02 * s, 2.0, 0.3), Vector3(0.02 * s, 13.0, 0.3), Vector3(0.3 * s, 2.0, -4.6)]
				var b := [Vector3(0.02 * s, 1.6, 4.9), Vector3(0.02 * s, 11.5, 0.9), Vector3(0.35 * s, 1.9, 0.9)]
				for t: Array in [a, b]: g.tri(t[0], t[1], t[2], n, n, n) if (t[1] - t[0]).cross(t[2] - t[0]).x * s > 0.0 else g.tri(t[0], t[2], t[1], n, n, n)
	return g


# For parts that turn: the vertex shader spins them about a line along Z through this height (and x).
static func _hub(g: Geo, from: int, hub: Vector2) -> void:
	for i in range(from, g.u.size()): g.u[i] = Vector2(hub.y, hub.x)


# A table mountain: sheer bands of harder rock between scree slopes.
static func _butte(g: Geo) -> void:
	var nz := Noise2.new(77)
	var prof := [[0.0, 1.5], [0.16, 1.16], [0.24, 1.0], [0.25, 0.94], [0.46, 0.89], [0.5, 0.92], [0.52, 0.87], [0.74, 0.83], [0.78, 0.85], [0.8, 0.81], [0.96, 0.79], [1.0, 0.72], [1.01, 0.0]]
	g.paint(1, 1, 1, 0.95, 0, Geo.Mode.ROCK, 1.0)
	g.skin(40, prof.size() - 1, func(u: float, v: float) -> Vector3:
		var k := int(round(v * (prof.size() - 1)))
		var th := u * TAU
		var c := Vector2(cos(th), sin(th))
		var r: float = prof[k][1] * (1.0 + 0.34 * nz.fbm(c.x * 1.4 + 5.0, c.y * 1.4, 3) - (0.16 * pow(1.0 - absf(nz.n2(c.x * 4.4 + 20.0, c.y * 4.4)), 5.0) if k > 1 else 0.0) + 0.05 * nz.n2(c.x * 9.0 + k * 0.5, c.y * 9.0))
		return Vector3(c.x * r * 16.0, prof[k][0] * 26.0 + (2.0 * nz.n2(c.x * 3.0, c.y * 3.0) if k > 8 else 0.0), c.y * r * 12.0), Callable(), true)
