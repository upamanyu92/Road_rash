# What gives a street its depth: shop fronts, cornices, window surrounds, balconies, pipes, doorways and pavement clutter.
# Same conventions as world/props.gd: local +X faces the road, +Z runs the way that side's traffic goes, y = 0 is the ground.
# Parts with tint 1 take the colour of the instance, usually the trim of the building they belong to.
class_name Street

const FRONT := 4.6             # nominal width of one shop front
const FRONT_H := 3.9


static func build(kind: String) -> Geo:
	var g := Geo.new()
	match kind:
		"front": _front(g)
		"front0":              # the same from far away: pilasters, sill, sign box, ledges
			g.paint(1, 1, 1, 0.85, 0, Geo.Mode.CONCRETE, 1.0)
			for s: float in [-1.0, 1.0]: g.box(0.32, 3.2, 0.28, 0.13, 1.6, s * 2.16)
			g.box(0.5, 0.1, 4.6, 0.22, 3.86, 0)
			g.box(0.17, 0.52, 4.06, 0.06, 0.26, 0)
			g.paint(0.02, 0.02, 0.024, 0.35, 0.3, Geo.Mode.PAINT).box(0.3, 0.72, 4.1, 0.16, 3.46, 0)
		"door": _door(g)
		"cornice":             # 1.2 m of cornice: mouldings on brackets, dentils between them
			g.paint(1, 1, 1, 0.85, 0, Geo.Mode.CONCRETE, 1.0)
			var pr := [[0.0, 0.0], [0.1, 0.0], [0.14, 0.2], [0.3, 0.27], [0.34, 0.42], [0.54, 0.48], [0.56, 0.62], [0.0, 0.66]]
			for k in pr.size() - 1: _strip(g, pr[k], pr[k + 1], 0.6)
			g.box(0.3, 0.4, 0.13, 0.17, 0.04, 0.0)
			for z: float in [-0.4, 0.0, 0.4]: g.box(0.09, 0.1, 0.2, 0.3, 0.36, z)
		"trim":                # surround of a window opening 1.5 x 2 m, centred on it
			g.paint(1, 1, 1, 0.85, 0, Geo.Mode.CONCRETE, 1.0)
			g.box(0.2, 0.13, 1.86, 0.09, -1.06, 0)
			g.box(0.14, 0.3, 1.9, 0.06, 1.14, 0)
			g.box(0.18, 0.36, 0.2, 0.08, 1.14, 0)
			for z: float in [-0.82, 0.82]: g.box(0.07, 2.1, 0.13, 0.03, 0, z)
		"balcony":             # 2.7 m wide, its floor at the origin
			g.paint(1, 1, 1, 0.85, 0, Geo.Mode.CONCRETE, 1.0)
			g.box(1.0, 0.14, 2.7, 0.5, -0.07, 0)
			for z: float in [-1.0, 1.0]: g.box(0.5, 0.3, 0.14, 0.25, -0.28, z)
			g.paint(0.025, 0.026, 0.028, 0.5, 0.6, Geo.Mode.METAL)
			g.box(0.05, 0.05, 2.66, 0.96, 1.02, 0)
			g.box(0.035, 0.035, 2.66, 0.96, 0.1, 0)
			for s: float in [-1.0, 1.0]:
				g.box(0.96, 0.05, 0.05, 0.48, 1.02, s * 1.31)
				for k in 3: _blade(g, Vector3(0.2 + k * 0.28, 0.55, s * 1.31), 0.94, 0.022, Vector3.RIGHT)
			for k in 11: _blade(g, Vector3(0.96, 0.55, -1.25 + k * 0.25), 0.94, 0.022, Vector3.BACK)
			g.paint(0.3, 0.12, 0.06, 0.9)
			g.box(0.2, 0.2, 0.8, 0.8, 0.14, 0.7)
			g.paint(0.05, 0.13, 0.03, 0.95)
			for k in 3: g.ball(Vector3(0.8, 0.36, 0.44 + k * 0.26), 0.17, 1, 1, 1, 6, 4)
		"ac":                  # air conditioner on brackets
			g.paint(0.5, 0.5, 0.48, 0.55, 0.1, Geo.Mode.STEEL)
			g.box(0.4, 0.58, 0.84, 0.26, 0, 0)
			g.paint(0.03, -1, -1, 0.7)
			g.xf = Transform3D(Basis(Vector3.UP, 0), Vector3(0.465, 0.0, -0.12))
			g.disc(0.23, 0.01, 0, 0, 0, 12)
			g.xf = Transform3D.IDENTITY
			for k in 5: g.box(0.01, 0.02, 0.2, 0.465, -0.18 + k * 0.09, 0.28)
			for z: float in [-0.3, 0.3]: g.box(0.5, 0.04, 0.04, 0.25, -0.32, z)
			g.limb(Vector3(0.05, -0.2, 0.36), Vector3(0.05, -1.4, 0.36), 0.018, 0.018, 4)
		"pipe":                # 3 m of drainpipe, stretched to the height of the wall
			g.paint(1, 1, 1, 0.6, 0.3, Geo.Mode.STEEL, 1.0)
			g.limb(Vector3(0.1, 0, 0), Vector3(0.1, 3, 0), 0.055, 0.055, 6)
			for y: float in [0.4, 1.4, 2.4]: g.limb(Vector3(0.1, y, 0), Vector3(0.1, y + 0.05, 0), 0.075, 0.075, 6)
		"bulb":                # a lamp on a wire
			g.paint(1, 1, 1, 0.3, 0, Geo.Mode.GLOW, 1.0, 2.2).ball(Vector3.ZERO, 0.5, 1, 1.1, 1, 6, 4)
		"lantern":             # wall lantern on an arm
			g.paint(0.03, 0.03, 0.033, 0.45, 0.6, Geo.Mode.METAL)
			g.box(0.05, 0.34, 0.14, 0.02, 0, 0)
			g.sweep([Vector3(0.03, 0.05, 0), Vector3(0.2, 0.2, 0), Vector3(0.34, 0.12, 0)], [0.016], 5)
			g.tube(Vector3(0.34, 0.14, 0), Vector3(0.34, 0.02, 0), [0.03, 0.13], 8)
			g.paint(1.0, 0.72, 0.4, 0.3, 0, Geo.Mode.LAMP, 0, 2.0).tube(Vector3(0.34, 0.02, 0), Vector3(0.34, -0.2, 0), [0.1, 0.09, 0.03], 8, true)
		"heap":                # rubbish night: bags, boxes, a pallet against the wall
			g.paint(0.012, 0.012, 0.015, 0.28, 0, Geo.Mode.PAD)
			for q: Array in [[0.3, 0.27, -0.3, 0.36], [0.62, 0.23, 0.16, 0.31], [0.2, 0.3, 0.42, 0.34], [0.3, 0.72, 0.06, 0.28]]:
				g.ball(Vector3(q[0], q[1], q[2]), q[3], 1.0, 0.82, 1.1, 8, 6)
				g.tube(Vector3(q[0], q[1] + q[3] * 0.7, q[2]), Vector3(q[0] + 0.03, q[1] + q[3] * 1.1, q[2]), [0.07, 0.03, 0.07], 5)
			g.paint(0.33, 0.21, 0.11, 0.9, 0, Geo.Mode.PLAIN)
			g.box(0.5, 0.4, 0.6, 0.34, 0.2, 1.1, 0, 0.2)
			g.box(0.4, 0.34, 0.44, 0.34, 0.57, 1.08, 0, -0.15)
			g.paint(0.2, 0.15, 0.1, 0.55).box(0.505, 0.02, 0.07, 0.34, 0.41, 1.1, 0, 0.2)
			g.paint(0.4, 0.29, 0.17, 0.95, 0, Geo.Mode.WOOD)
			for k in 6: g.box(0.03, 1.1, 0.13, 0.17 + 0.0, 0.56, -1.5 + k * 0.17, 0, 0, 0.16)
			for y: float in [0.1, 0.56, 1.02]: g.box(0.09, 0.09, 1.0, 0.1, y, -1.08, 0, 0, 0.16)
		"vend":                # vending machine (its picture goes on separately), a newspaper box beside it
			g.paint(1, 1, 1, 0.35, 0.1, Geo.Mode.PAINT, 1.0)
			g.box(0.78, 1.9, 1.0, 0.39, 0.97, 0)
			g.paint(0.02, -1, -1, 0.5)
			g.box(0.02, 0.24, 0.66, 0.785, 0.36, -0.12)
			g.box(0.02, 0.5, 0.16, 0.785, 1.05, 0.4)
			g.paint(0.9, 0.95, 1.0, 0.4, 0, Geo.Mode.GLOW, 0, 0.9).box(0.02, 0.05, 0.96, 0.79, 1.86, 0)
			g.paint(0.55, 0.04, 0.03, 0.45, 0.1, Geo.Mode.PAINT)
			g.box(0.46, 0.66, 0.5, 0.36, 0.72, 1.0)
			g.paint(0.05, -1, -1, 0.15, 0, Geo.Mode.GLASS).box(0.02, 0.36, 0.4, 0.595, 0.82, 1.0)
			g.paint(0.05, -1, -1, 0.6).box(0.08, 0.4, 0.08, 0.36, 0.2, 1.0)
		"tub":                 # concrete planter
			g.paint(0.3, 0.29, 0.27, 0.9, 0, Geo.Mode.CONCRETE)
			g.tube(Vector3(0, 0, 0), Vector3(0, 0.52, 0), [0.36, 0.46, 0.5], 10)
			g.tube(Vector3(0, 0.52, 0), Vector3(0, 0.6, 0), [0.56, 0.56], 10)
			g.paint(0.025, 0.018, 0.012, 1.0).tube(Vector3(0, 0.56, 0), Vector3(0, 0.58, 0), [0.54, 0.0], 10)
		"bollards":            # three posts and the chain between them, 3 m
			g.paint(0.04, 0.042, 0.046, 0.5, 0.5, Geo.Mode.STEEL)
			for z: float in [-1.4, 0.0, 1.4]:
				g.tube(Vector3(0, 0, z), Vector3(0, 0.92, z), [0.08, 0.06, 0.06, 0.055, 0.075], 8, true)
				g.ball(Vector3(0, 0.95, z), 0.06, 1, 1, 1, 8, 5)
			for s: float in [-0.7, 0.7]:
				var pts: Array = []
				for k in 7: pts.append(Vector3(0, 0.74 - 0.18 * sin(k / 6.0 * PI), s - 0.64 + k * 0.2133))
				g.sweep(pts, [0.014], 4)
		"stud":                # raised road marker
			g.paint(0.5, 0.49, 0.45, 0.6).profile([[-0.07, 0.0], [-0.04, 0.022], [0.04, 0.022], [0.07, 0.0]], 0.11, 0.004, false, Callable(), 0.3, 1)
			g.paint(1, 1, 1, 0.15, 0, Geo.Mode.HEAD, 1.0, 0.55).box(0.08, 0.013, 0.006, 0, 0.012, -0.056, 0.7)
		"truss":               # 3 m of square lattice girder along +Z, 0.5 m across
			g.paint(0.5, 0.51, 0.53, 0.4, 0.75, Geo.Mode.STEEL)
			for x: float in [-0.25, 0.25]:
				for y: float in [-0.25, 0.25]: g.limb(Vector3(x, y, -1.5), Vector3(x, y, 1.5), 0.032, 0.032, 6)
			for k in 4:
				var z0 := -1.5 + k * 0.75
				var f := 1.0 if k % 2 else -1.0
				for s: float in [-0.25, 0.25]:
					g.limb(Vector3(s, -0.25 * f, z0), Vector3(s, 0.25 * f, z0 + 0.75), 0.016, 0.016, 4)
					g.limb(Vector3(-0.25 * f, s, z0), Vector3(0.25 * f, s, z0 + 0.75), 0.016, 0.016, 4)
				for s: float in [-0.25, 0.25]:
					g.limb(Vector3(s, -0.25, z0), Vector3(s, 0.25, z0), 0.014, 0.014, 4)
					g.limb(Vector3(-0.25, s, z0), Vector3(0.25, s, z0), 0.014, 0.014, 4)
	return g


# An upright bar seen from two sides only, four triangles.
static func _blade(g: Geo, c: Vector3, h: float, w: float, along: Vector3) -> void:
	var x := along * w * 0.5
	var y := Vector3(0, h * 0.5, 0)
	var n := along.cross(Vector3.UP)
	g.quad(c - x - y, c + x - y, c + x + y, c - x + y, n)
	g.quad(c + x - y, c - x - y, c - x + y, c + x + y, -n)


static func _strip(g: Geo, a: Array, b: Array, half: float) -> void:
	var p := Vector3(a[0], a[1], 0)
	var q := Vector3(b[0], b[1], 0)
	var z := Vector3(0, 0, half)
	g.quad(p + z, p - z, q - z, q + z, Vector3(q.y - p.y, p.x - q.x, 0).normalized())


# Pilasters, stall riser, window frame with the door in its last bay, sign box, cornice and three lamps bent over the sign. The
# glass and what is behind it are the "shop" quad, x = 0.06, y = 0.52 .. 3.04, 4.06 m wide.
static func _front(g: Geo) -> void:
	g.paint(1, 1, 1, 0.85, 0, Geo.Mode.CONCRETE, 1.0)
	for s: float in [-1.0, 1.0]:
		g.box(0.3, 3.2, 0.25, 0.12, 1.6, s * 2.17)
		g.box(0.38, 0.44, 0.31, 0.14, 0.22, s * 2.145)
		g.box(0.38, 0.14, 0.31, 0.14, 2.98, s * 2.145)
	g.box(0.5, 0.1, 4.6, 0.22, 3.86, 0)
	g.box(0.42, 0.08, 4.6, 0.18, 3.1, 0)
	g.box(0.17, 0.46, 2.72, 0.06, 0.25, -0.68)
	g.box(0.26, 0.07, 2.74, 0.1, 0.5, -0.68)
	g.paint(0.3, 0.3, 0.3, 0.85, 0, Geo.Mode.PLAIN, 0.7)
	for k in 3: g.box(0.02, 0.28, 0.74, 0.15, 0.24, -1.56 + k * 0.88)
	g.paint(0.045, 0.046, 0.05, 0.4, 0.6, Geo.Mode.METAL)
	for z: float in [-2.0, -0.68, 0.66, 2.0]: g.box(0.09, 2.5, 0.07, 0.07, 1.78, z)
	for y: float in [2.42, 3.02]: g.box(0.09, 0.07, 4.04, 0.07, y, 0)
	# the door
	for z: float in [0.74, 1.9]: g.box(0.07, 2.3, 0.09, 0.08, 1.2, z)
	g.box(0.07, 0.42, 1.24, 0.07, 0.3, 1.32)
	g.box(0.07, 0.09, 1.24, 0.08, 2.32, 1.32)
	g.paint(0.72, 0.6, 0.32, 0.25, 0.9, Geo.Mode.METAL)
	g.box(0.04, 0.05, 1.1, 0.15, 1.05, 1.32)
	g.paint(0.32, 0.31, 0.29, 0.9, 0, Geo.Mode.CONCRETE).box(0.5, 0.1, 1.5, 0.25, 0.05, 1.32)
	# sign box and its lamps
	g.paint(0.02, 0.02, 0.024, 0.35, 0.3, Geo.Mode.PAINT).box(0.3, 0.68, 4.1, 0.16, 3.48, 0)
	for z: float in [-1.35, 0.0, 1.35]:
		g.paint(0.05, 0.05, 0.055, 0.4, 0.6, Geo.Mode.METAL)
		g.sweep([Vector3(0.3, 3.9, z), Vector3(0.5, 4.14, z), Vector3(0.78, 4.16, z), Vector3(0.9, 4.02, z)], [0.016], 4)
		g.tube(Vector3(0.93, 4.0, z), Vector3(0.86, 3.88, z), [0.03, 0.12], 7)
		g.paint(1.0, 0.8, 0.52, 0.3, 0, Geo.Mode.LAMP, 0, 2.2).limb(Vector3(0.875, 3.905, z), Vector3(0.865, 3.885, z), 0.1, 0.1, 7)


# The way up to the flats: steps, columns, a hood and a panelled door between two lights.
static func _door(g: Geo) -> void:
	g.paint(1, 1, 1, 0.85, 0, Geo.Mode.CONCRETE, 1.0)
	for k in 3: g.box(1.2 - k * 0.34, 0.16, 2.3 - k * 0.1, 0.6 - k * 0.17, 0.08 + k * 0.16, 0)
	for s: float in [-1.0, 1.0]:
		g.box(0.34, 2.5, 0.28, 0.17, 1.72, s * 0.86)
		g.box(0.42, 0.14, 0.36, 0.2, 2.98, s * 0.86)
	g.box(0.56, 0.22, 2.3, 0.26, 3.16, 0)
	g.box(0.7, 0.1, 2.5, 0.33, 3.32, 0)
	g.paint(0.05, 0.1, 0.08, 0.4, 0.1, Geo.Mode.PAINT)
	g.box(0.08, 2.2, 1.44, 0.06, 1.58, 0)
	g.paint(0.09, 0.17, 0.14, 0.35, 0.1, Geo.Mode.PAINT)
	for s: float in [-0.35, 0.35]:
		for y: float in [0.95, 1.65]: g.box(0.03, 0.56, 0.5, 0.11, y, s)
	g.paint(1.0, 0.76, 0.46, 0.2, 0, Geo.Mode.LAMP, 0, 0.5)
	for s: float in [-0.35, 0.35]: g.box(0.03, 0.44, 0.44, 0.11, 2.36, s)
	g.paint(0.7, 0.56, 0.25, 0.25, 0.9, Geo.Mode.METAL).ball(Vector3(0.14, 1.5, 0.08), 0.04, 1, 1, 1, 6, 4)
	for s: float in [-1.0, 1.0]:
		g.paint(0.03, 0.03, 0.033, 0.45, 0.6, Geo.Mode.METAL).box(0.1, 0.26, 0.1, 0.38, 2.34, s * 0.86)
		g.paint(1.0, 0.72, 0.4, 0.3, 0, Geo.Mode.LAMP, 0, 2.0).box(0.15, 0.2, 0.15, 0.42, 2.14, s * 0.86)


# A civilian car with everything switched off.
static func parked(kind: String) -> Geo:
	var g := CarMesh.build(kind, 1)
	for k in range(3, g.m.size(), 4):
		if g.m[k] in [Geo.Mode.HEAD * 8, Geo.Mode.TAIL * 8]: g.m[k] = Geo.Mode.GLASS * 8
	return g
