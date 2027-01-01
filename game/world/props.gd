# Street furniture and roadside objects. Local +X always faces the road, +Z runs the way that side's traffic goes, y = 0 is the ground.
class_name Props

const STEEL := [0.3, 0.31, 0.33]
const DARK := 0.02


static func build(kind: String) -> Geo:
	var g := Geo.new()
	match kind:
		"cube", "bit": g.paint(1, 1, 1, 0.84, 0.0, Geo.Mode.ANY, 1.0).box(1, 1, 1)
		"lamp":
			g.paint(0.05, 0.053, 0.06, 0.45, 0.7, Geo.Mode.METAL)
			g.tube(Vector3(0, 0, 0), Vector3(0, 0.9, 0), [0.17, 0.16, 0.11, 0.1], 8)
			g.sweep([Vector3(0, 0.8, 0), Vector3(0, 4.5, 0), Vector3(0, 7.2, 0), Vector3(0.16, 8.0, 0), Vector3(0.6, 8.42, 0), Vector3(1.4, 8.5, 0), Vector3(2.2, 8.36, 0)], [0.085, 0.07, 0.058, 0.052, 0.046, 0.04, 0.036], 7)
			g.box(0.95, 0.1, 0.34, 2.55, 8.27, 0, 0, 0, -0.06)
			g.paint(1.0, 0.72, 0.4, 0.3, 0, Geo.Mode.LAMP, 0, 2.0).box(0.72, 0.05, 0.24, 2.55, 8.2, 0, 0, 0, -0.06)
			g.paint(0.04, -1, -1, 0.6).box(0.24, 0.42, 0.2, 0.12, 1.2, 0)
		"signal":
			g.paint(0.045, 0.048, 0.05, 0.5, 0.6, Geo.Mode.METAL)
			g.tube(Vector3(0, 0, 0), Vector3(0, 6.3, 0), [0.15, 0.12, 0.1, 0.09], 8)
			g.tube(Vector3(0, 6.0, 0), Vector3(6.4, 6.5, 0), [0.075, 0.05], 7)
			for q: Array in [[2.9, 6.05], [6.0, 6.3], [0.28, 3.0]]:
				g.paint(0.62, 0.42, 0.03, 0.55).box(0.36, 1.08, 0.28, q[0], q[1], -0.05)
				g.paint(0.012, -1, -1, 0.8).box(0.62, 1.34, 0.03, q[0], q[1], 0.1)
				for k in 3:
					var y: float = q[1] + 0.34 - k * 0.34
					g.paint(0.015, -1, -1, 0.8)
					g.box(0.3, 0.03, 0.2, q[0], y + 0.15, -0.28)
					var c: Array = [[1.0, 0.05, 0.03], [1.0, 0.55, 0.05], [0.1, 1.0, 0.35]][k]
					g.paint(c[0], c[1], c[2], 0.3, 0, [Geo.Mode.RED, Geo.Mode.AMBER, Geo.Mode.GREEN][k], 0, 2.0)
					g.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(q[0], y, -0.2))
					g.disc(0.125, 0.03, 0, 0, 0, 12)
					g.xf = Transform3D.IDENTITY
			g.paint(0.05, 0.3, 0.12, 0.5).box(1.9, 0.34, 0.03, 4.5, 6.75, -0.02)
		"hydrant":
			g.paint(0.55, 0.05, 0.03, 0.45, 0.2, Geo.Mode.PAINT)
			g.tube(Vector3.ZERO, Vector3(0, 0.78, 0), [0.17, 0.12, 0.115, 0.115, 0.15, 0.13, 0.04], 9)
			g.limb(Vector3(-0.2, 0.5, 0), Vector3(0.2, 0.5, 0), 0.055, 0.055, 7)
			g.limb(Vector3(0, 0.5, 0), Vector3(0, 0.5, -0.2), 0.07, 0.07, 7)
		"bin":
			g.paint(0.03, 0.06, 0.045, 0.6, 0.3)
			g.tube(Vector3.ZERO, Vector3(0, 0.95, 0), [0.24, 0.27, 0.29, 0.3], 10)
			g.paint(0.02, -1, -1, 0.7).tube(Vector3(0, 0.94, 0), Vector3(0, 1.08, 0), [0.32, 0.31, 0.1], 10, true)
		"bench":
			g.paint(0.3, 0.17, 0.08, 0.75, 0, Geo.Mode.WOOD)
			for k in 4: g.box(0.09, 0.03, 1.8, -0.18 + k * 0.12, 0.46, 0)
			for k in 3: g.box(0.03, 0.09, 1.8, -0.27 - k * 0.03, 0.58 + k * 0.13, 0, 0, 0, -0.25)
			g.paint(DARK, -1, -1, 0.5, 0.6)
			for s: float in [-0.75, 0.75]:
				g.box(0.4, 0.04, 0.05, 0, 0.43, s)
				for x: float in [-0.18, 0.18]: g.box(0.05, 0.44, 0.05, x, 0.22, s)
				g.box(0.04, 0.5, 0.05, -0.28, 0.66, s, 0, 0, -0.25)
		"shelter":
			g.paint(0.06, 0.065, 0.075, 0.45, 0.7, Geo.Mode.METAL)
			for z: float in [-1.8, 0.0, 1.8]:
				g.box(0.07, 2.45, 0.07, -0.62, 1.22, z)
				if z != 0.0: g.box(0.07, 2.45, 0.07, 0.55, 1.22, z)
			g.box(1.5, 0.09, 4.0, 0, 2.48, 0)
			g.paint(0.05, 0.07, 0.085, 0.06, 0.2, Geo.Mode.GLASS)
			g.box(0.015, 1.7, 3.5, -0.62, 1.35, 0)
			g.box(1.1, 1.7, 0.015, 0, 1.35, 1.8)
			g.paint(0.9, 0.95, 1.0, 0.4, 0, Geo.Mode.LAMP, 0, 0.45).box(1.0, 1.5, 0.05, 0, 1.35, -1.84)
			g.paint(1.0, 0.95, 0.9, 0.4, 0, Geo.Mode.LAMP, 0, 1.4).box(0.1, 0.03, 3.0, 0, 2.42, 0)
			g.paint(0.05, -1, -1, 0.6).box(0.34, 0.05, 2.6, -0.36, 0.5, 0.2)
		"pit":            # kerbed tree pit
			g.paint(0.24, 0.23, 0.21, 0.9, 0, Geo.Mode.CONCRETE)
			for q: Array in [[1.5, 0.12, 0.0, 0.69], [1.5, 0.12, 0.0, -0.69]]: g.box(q[0], 0.14, q[1], q[2], 0.06, q[3])
			for x: float in [-0.69, 0.69]: g.box(0.12, 0.14, 1.26, x, 0.06, 0)
			g.paint(0.03, 0.022, 0.015, 1.0).box(1.3, 0.08, 1.3, 0, 0.05, 0)
		"escape":         # one storey of a fire escape, 3.6 m tall
			g.paint(0.025, 0.026, 0.028, 0.55, 0.5, Geo.Mode.METAL)
			g.box(1.15, 0.05, 4.4, 0.62, 0, 0)
			for y: float in [0.5, 0.98]:
				g.box(0.035, 0.035, 4.4, 1.18, y, 0)
				for s: float in [-2.2, 2.2]: g.box(1.15, 0.035, 0.035, 0.62, y, s)
			for k in 9: g.box(0.022, 0.98, 0.022, 1.18, 0.5, -2.2 + k * 0.55)
			for s: float in [-1.0, 1.0]: g.limb(Vector3(0.62 + s * 0.24, 0, -1.6), Vector3(0.62 + s * 0.24, 3.6, 1.2), 0.03, 0.03, 4)
			for k in 10:
				var f := (k + 0.5) / 10.0
				g.box(0.46, 0.025, 0.16, 0.62, f * 3.6, lerpf(-1.6, 1.2, f))
		"awning":
			g.paint(1, 1, 1, 0.85, 0, Geo.Mode.PLAIN, 1.0)
			var a := Vector3(0, 0.55, 0)
			var b := Vector3(1.25, 0, 0)
			for k in 8:
				g.paint(1, 1, 1, 0.85, 0, Geo.Mode.PLAIN, 1.0) if k % 2 else g.paint(0.75, 0.73, 0.68, 0.85)
				var z0 := -1.7 + k * 0.425
				var z := Vector3(0, 0, z0)
				var w := Vector3(0, 0, 0.425)
				var nn := Vector3(0.55, 1.25, 0).normalized()
				g.quad(a + z + w, b + z + w, b + z, a + z, nn)
				g.quad(a + z - Vector3(0, 0.03, 0), b + z - Vector3(0, 0.03, 0), b + z + w - Vector3(0, 0.03, 0), a + z + w - Vector3(0, 0.03, 0), -nn)
				g.quad(b + z + w, b + z + w + Vector3(0, -0.24, 0), b + z + Vector3(0, -0.24, 0), b + z, Vector3.RIGHT)
		"tank":           # rooftop water tank
			g.paint(0.17, 0.1, 0.06, 0.9, 0, Geo.Mode.WOOD)
			g.tube(Vector3(0, 1.7, 0), Vector3(0, 4.3, 0), [1.25, 1.3, 1.3, 1.25], 14, true)
			g.paint(0.05, 0.045, 0.04, 0.8).tube(Vector3(0, 4.3, 0), Vector3(0, 5.2, 0), [1.42, 0.05], 14)
			g.paint(0.05, -1, -1, 0.6, 0.4)
			for k in 4: g.box(0.12, 1.8, 0.12, cos(k * PI * 0.5 + 0.78) * 1.05, 0.9, sin(k * PI * 0.5 + 0.78) * 1.05)
			for y: float in [2.3, 3.0, 3.7]: g.tube(Vector3(0, y, 0), Vector3(0, y + 0.05, 0), [1.33, 1.33], 14)
		"rail":           # 3 m of W-beam guard rail
			g.paint(0.52, 0.54, 0.56, 0.4, 0.85, Geo.Mode.METAL)
			var pr := [[0.0, 0.42], [0.075, 0.48], [0.075, 0.54], [0.012, 0.6], [0.075, 0.66], [0.075, 0.72], [0.0, 0.78]]
			for k in pr.size() - 1:
				var p := Vector3(pr[k][0], pr[k][1], 0)
				var q := Vector3(pr[k + 1][0], pr[k + 1][1], 0)
				var nn := Vector3(q.y - p.y, p.x - q.x, 0).normalized()
				g.quad(p + Vector3(0, 0, 1.51), p - Vector3(0, 0, 1.51), q - Vector3(0, 0, 1.51), q + Vector3(0, 0, 1.51), nn)
				g.quad(p - Vector3(0.006, 0, 1.51), p + Vector3(-0.006, 0, 1.51), q + Vector3(-0.006, 0, 1.51), q - Vector3(0.006, 0, 1.51), -nn)
			g.paint(0.3, 0.305, 0.31, 0.6, 0.6, Geo.Mode.STEEL).box(0.1, 1.2, 0.13, -0.09, 0.2, 0)
			g.paint(1.0, 0.45, 0.05, 0.3, 0, Geo.Mode.HEAD, 0, 0.12).box(0.02, 0.08, 0.08, 0.085, 0.6, 0)
		"post":           # delineator with a reflector
			g.paint(0.72, 0.72, 0.7, 0.6)
			g.tube(Vector3(0, -0.2, 0), Vector3(0, 0.98, 0), [0.06, 0.055, 0.05], 7, true)
			g.paint(0.02, -1, -1, 0.6).tube(Vector3(0, 0.72, 0), Vector3(0, 0.9, 0), [0.058, 0.056], 7)
			g.paint(1, 1, 1, 0.3, 0, Geo.Mode.HEAD, 1.0, 0.25).box(0.06, 0.12, 0.012, 0, 0.81, -0.056)
		"fence":          # 6 m of post and wire
			g.paint(0.17, 0.125, 0.085, 0.95, 0, Geo.Mode.WOOD)
			for z: float in [-1.5, 1.5]: g.limb(Vector3(0, -0.3, z), Vector3(0.02, 1.22, z), 0.062, 0.05, 6)
			g.paint(0.16, 0.16, 0.16, 0.5, 0.6)
			for y: float in [0.38, 0.72, 1.06]: g.box(0.012, 0.012, 6.04, 0.03, y, 0)
		"bale":
			g.paint(0.42, 0.29, 0.1, 0.95, 0, Geo.Mode.PLAIN, 0.35)
			g.profile([[0.76, 0.02], [0.78, 0.3], [0.74, 0.56], [-0.74, 0.56], [-0.78, 0.3], [-0.76, 0.02]], 0.62, 0.05, false, Callable(), 0.7, 1)
			g.paint(0.5, 0.42, 0.2, 0.8)
			for z: float in [-0.35, 0.35]: g.box(0.635, 0.575, 0.02, 0, 0.29, z)
		"barrier":        # 3 m concrete safety barrier
			g.paint(0.4, 0.39, 0.37, 0.9, 0, Geo.Mode.CONCRETE, 0.5)
			var bp := [[0.3, 0.0], [0.28, 0.09], [0.13, 0.36], [0.09, 0.84], [-0.09, 0.84], [-0.13, 0.36], [-0.28, 0.09], [-0.3, 0.0]]
			for k in bp.size() - 1:
				var p := Vector3(bp[k][0], bp[k][1], 0)
				var q := Vector3(bp[k + 1][0], bp[k + 1][1], 0)
				var nn := Vector3(q.y - p.y, p.x - q.x, 0).normalized()
				g.quad(p + Vector3(0, 0, 1.47), p - Vector3(0, 0, 1.47), q - Vector3(0, 0, 1.47), q + Vector3(0, 0, 1.47), nn)
			for s: float in [-1.47, 1.47]:
				g.quad(Vector3(-0.3, 0, s), Vector3(0.3, 0, s), Vector3(0.11, 0.84, s), Vector3(-0.11, 0.84, s), Vector3(0, 0, signf(s))) if s > 0.0 else g.quad(Vector3(0.3, 0, s), Vector3(-0.3, 0, s), Vector3(-0.11, 0.84, s), Vector3(0.11, 0.84, s), Vector3(0, 0, signf(s)))
		"cone":
			g.paint(0.85, 0.16, 0.02, 0.6).tube(Vector3(0, 0.03, 0), Vector3(0, 0.72, 0), [0.17, 0.13, 0.09, 0.04], 9, true)
			g.box(0.42, 0.04, 0.42, 0, 0.02, 0)
			g.paint(0.85, -1, -1, 0.4).tube(Vector3(0, 0.34, 0), Vector3(0, 0.5, 0), [0.123, 0.096], 9)
		"rock0", "rock1":
			_rock(g, 3 if kind == "rock0" else 8)
		"pole":           # wooden utility pole with a crossarm and insulators
			g.paint(0.15, 0.11, 0.075, 0.95, 0, Geo.Mode.WOOD)
			g.limb(Vector3(0, -0.5, 0), Vector3(0, 9.4, 0), 0.16, 0.1, 7)
			g.box(2.5, 0.13, 0.12, 0, 8.5, 0.12)
			g.box(1.6, 0.1, 0.1, 0, 7.7, 0.12)
			g.paint(0.25, 0.32, 0.34, 0.3)
			for x: float in [-1.1, 0.0, 1.1]: g.limb(Vector3(x, 8.55, 0.12), Vector3(x, 8.75, 0.12), 0.05, 0.03, 6)
			g.paint(0.2, 0.21, 0.22, 0.5, 0.4).tube(Vector3(-0.3, 6.6, 0), Vector3(-0.3, 7.4, 0), [0.22, 0.22], 9, true)
		"house":
			_house(g)
		"pumps":          # filling station canopy
			g.paint(0.7, -1, -1, 0.5, 0, Geo.Mode.PAINT)
			g.box(7.0, 0.7, 10.0, 0, 5.0, 0)
			g.paint(1, 1, 1, 0.5, 0, Geo.Mode.PAINT, 1.0).box(7.06, 0.26, 10.06, 0, 4.86, 0)
			g.paint(1.0, 0.97, 0.9, 0.4, 0, Geo.Mode.LAMP, 0, 1.6)
			for z: float in [-3.0, 0.0, 3.0]: g.box(3.6, 0.03, 0.5, 0, 4.63, z)
			for z: float in [-3.2, 3.2]:
				g.paint(0.4, -1, -1, 0.5, 0.3).box(0.32, 4.7, 0.32, 0, 2.35, z)
				g.paint(0.3, 0.3, 0.29, 0.9, 0, Geo.Mode.CONCRETE).box(1.1, 0.2, 2.6, 0, 0.1, z)
				for s: float in [-0.9, 0.9]:
					g.paint(1, 1, 1, 0.4, 0, Geo.Mode.PAINT, 1.0).box(0.5, 1.6, 0.7, 0, 0.95, z + s)
					g.paint(0.02, -1, -1, 0.2).box(0.52, 0.4, 0.5, 0, 1.4, z + s)
		"gate":           # field gate / closed barrier arm across a side road, 7 m
			g.paint(0.75, 0.74, 0.7, 0.6, 0.1, Geo.Mode.PAINT)
			for k in 7:
				g.paint(0.75, 0.74, 0.7, 0.6) if k % 2 else g.paint(0.6, 0.04, 0.03, 0.6)
				g.box(0.09, 0.16, 1.0, 0, 1.0, -3.0 + k)
			g.paint(0.1, -1, -1, 0.6).box(0.24, 1.15, 0.24, 0, 0.57, 3.7)
			g.box(0.1, 1.0, 0.1, 0, 0.5, -3.5)
	return g


static func _rock(g: Geo, seed_: int) -> void:
	var nz := Noise2.new(seed_ * 31 + 7)
	var rows := 7
	var seg := 10
	var pts := PackedVector3Array()
	for j in rows + 1:
		var ph := float(j) / rows * PI
		for i in seg + 1:
			var th := float(i % seg) / seg * TAU
			var o := Vector3(sin(ph) * cos(th), cos(ph), sin(ph) * sin(th))
			var d := 1.0 + 0.34 * nz.fbm(o.x * 1.3 + seed_, o.y * 1.3 + o.z * 1.7, 3) + 0.16 * nz.n2(o.z * 3.0 + seed_, o.x * 3.0)
			pts.append(o * d * Vector3(1, 0.75, 1))
	g.paint(1, 1, 1, 0.92, 0, Geo.Mode.ROCK, 1.0)
	for j in rows:                      # flat facets read as broken stone
		for i in seg:
			var a := j * (seg + 1) + i
			var q := [pts[a], pts[a + 1], pts[a + seg + 2], pts[a + seg + 1]]
			for t: Array in [[0, 1, 2], [0, 2, 3]]:
				var nn: Vector3 = (q[t[1]] - q[t[0]]).cross(q[t[2]] - q[t[0]])
				if nn.length() < 1e-5: continue
				nn = nn.normalized()
				var soft := func(p: Vector3) -> Vector3: return (nn * 0.72 + p.normalized() * 0.4).normalized()
				g.tri(q[t[0]], q[t[1]], q[t[2]], soft.call(q[t[0]]), soft.call(q[t[1]]), soft.call(q[t[2]]))


static func _house(g: Geo) -> void:
	var w := 8.0                        # gable end faces +Z; the porch faces the road (+X)
	var d := 11.0
	var h := 3.1
	g.paint(1, 1, 1, 0.9, 0, Geo.Mode.RENDER, 1.0).box(w, h + 1.2, d, 0, h * 0.5 - 0.6, 0)
	for s: float in [1.0, -1.0]:
		var z := s * d * 0.5
		var a := Vector3(-w * 0.5, h, z)
		var b := Vector3(w * 0.5, h, z)
		var c := Vector3(0, h + 2.5, z)
		if s > 0.0: g.tri(a, b, c, Vector3.BACK, Vector3.BACK, Vector3.BACK)
		else: g.tri(b, a, c, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD)
	g.paint(0.13, 0.1, 0.085, 0.9, 0, Geo.Mode.SHEET)
	var rl := sqrt(16.0 + 6.25) + 0.6
	var ra := atan2(2.5, 4.0)
	for s: float in [1.0, -1.0]: g.box(rl, 0.16, d + 1.0, s * (w * 0.25 + 0.16), h + 1.27, 0, 0, 0, -s * ra)
	g.paint(0.3, 0.12, 0.08, 0.95, 0, Geo.Mode.BRICK).box(0.8, 2.6, 0.8, -1.6, h + 2.2, -2.6)
	for q: Array in [[w * 0.5, 1.55, -3.4, 1.2, 1.3], [w * 0.5, 1.55, 3.2, 1.7, 1.3], [-w * 0.5, 1.55, 0.0, 1.4, 1.2]]:
		g.paint(0.75, 0.74, 0.7, 0.7).box(0.08, q[4] + 0.24, q[3] + 0.24, q[0], q[1], q[2])
		g.paint(1.0, 0.72, 0.4, 0.12, 0, Geo.Mode.LAMP, 0, 0.5).box(0.1, q[4], q[3], q[0], q[1], q[2])
		g.paint(0.7, 0.69, 0.65, 0.7).box(0.13, q[4], 0.05, q[0], q[1], q[2])
		g.box(0.13, 0.05, q[3], q[0], q[1], q[2])
	for s: float in [1.0, -1.0]:
		g.paint(0.75, 0.74, 0.7, 0.7).box(1.5, 1.5, 0.08, 1.2, 1.55, s * d * 0.5)
		g.paint(1.0, 0.72, 0.4, 0.12, 0, Geo.Mode.LAMP, 0, 0.35).box(1.26, 1.26, 0.1, 1.2, 1.55, s * d * 0.5)
	g.paint(0.2, 0.06, 0.04, 0.6).box(0.1, 2.1, 1.0, w * 0.5, 1.05, 0.0)
	g.paint(0.3, 0.29, 0.27, 0.9, 0, Geo.Mode.WOOD).box(1.9, 0.24, d * 0.8, w * 0.5 + 0.9, 0.1, 0)
	g.paint(0.09, 0.075, 0.065, 0.9).box(2.3, 0.1, d * 0.84, w * 0.5 + 0.95, 2.75, 0, 0, 0, -0.14)
	g.paint(0.72, 0.71, 0.67, 0.7)
	for k in 4: g.box(0.12, 2.6, 0.12, w * 0.5 + 1.75, 1.35, -d * 0.38 + k * d * 0.253)
