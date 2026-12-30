# The rider in rigid parts, one mesh each: every rider on screen is drawn from the same dozen MultiMeshes.
# Limb parts hang from their upper joint: +Y runs down the limb, +Z is its front, so +X is the rider's RIGHT.
# Everything else (torso, helmet, hands, boots) has +Y up, +Z forward and +X to the rider's left. `s` is +1 for left parts.
class_name RiderMesh

const UPPER_ARM := 0.285
const FOREARM := 0.262
const THIGH := 0.44
const SHIN := 0.43
const SPINE := 0.5            # hip to chest
const SKINS := ["#c99672", "#c98a62", "#e0b089", "#8d5a3c", "#d9a27c", "#5d3b28", "#caa07e", "#b9784f", "#e6bd9a", "#a06a48"]

const BLK := 0.045
const PANT := 0.04
const BOOT := 0.022


static func skin_index(hex: String) -> int:
	return maxi(0, SKINS.find(hex))


# Seams in LEATHER mode run on the uv grid: u round the part, v along it.
static func _jacket(g: Geo, k := 1.0) -> void: g.paint(k, k, k, 0.5, 0.05, Geo.Mode.LEATHER, 1.0)
static func _leather(g: Geo, k: float) -> void: g.paint(k, -1, -1, 0.52, 0.05, Geo.Mode.LEATHER)
static func _pad(g: Geo, k: float) -> void: g.paint(k, -1, -1, 0.82, 0.0, Geo.Mode.PAD)


# Hip at the origin, spine up +Y, chest at y = SPINE. +Z is the rider's front.
static func torso() -> Geo:
	var g := Geo.new()
	var j := func() -> void: _jacket(g)
	var y := func() -> void: _jacket(g, 0.28)
	var b := func() -> void: _leather(g, BLK)
	var p := func() -> void: _leather(g, PANT)
	var at := func(f: float, back: float) -> Vector3: return Vector3(0, f * SPINE, -back)
	var bend := func(f: float) -> Vector3: return Vector3(0, SPINE + f * 0.14, f * -0.02)
	g.loft([
		[at.call(-0.12, 0.0), 0.13, 0.115, 0.095, 0], [at.call(-0.04, 0.0), 0.158, 0.13, 0.108, 0], [at.call(0.08, 0.005), 0.168, 0.128, 0.11, 0], [at.call(0.2, 0.012), 0.158, 0.118, 0.1, 1],
		[at.call(0.235, 0.014), 0.157, 0.116, 0.1, 2], [at.call(0.44, 0.028), 0.162, 0.119, 0.107, 2], [at.call(0.64, 0.034), 0.186, 0.129, 0.12, 2], [at.call(0.8, 0.032), 0.203, 0.132, 0.124, 3],
		[at.call(0.86, 0.03), 0.206, 0.131, 0.123, 3], [at.call(1.0, 0.018), 0.196, 0.118, 0.105, 3], [bend.call(0.42), 0.12, 0.094, 0.082, 1], [bend.call(0.78), 0.074, 0.072, 0.068, 1], [bend.call(0.98), 0.067, 0.066, 0.062, 1],
	], Vector3.RIGHT, [p, b, j, y], 22)
	# race hump between the shoulder blades, chest and kidney panels
	_jacket(g, 0.28)
	g.tube(Vector3(0, 0.29, -0.128), Vector3(0, 0.51, -0.142), [0.02, 0.062, 0.078, 0.066, 0.03], 12)
	_pad(g, 0.06)
	for s: float in [1.0, -1.0]:
		g.ball(Vector3(s * 0.078, 0.4, 0.088), 0.062, 1.0, 0.75, 0.42, 10, 6)
		g.ball(Vector3(s * 0.12, 0.09, -0.06), 0.055, 0.5, 1.0, 1.0, 8, 6)
	# neck
	g.paint(1, 1, 1, 0.6, 0.0, Geo.Mode.SKIN)
	g.tube(bend.call(0.8), bend.call(1.5) + Vector3(0, 0, 0.03), [0.056, 0.052, 0.054], 12)
	return g


static func upper_arm(s: float) -> Geo:
	var g := Geo.new()
	_jacket(g, 0.28)
	g.ball(Vector3.ZERO, 0.088, 1, 0.98, 1)
	_pad(g, 0.1)
	g.ball(Vector3(-s * 0.03, -0.016, 0.0), 0.08, 0.92, 0.72, 1.05)                    # shoulder cup
	_jacket(g)
	g.tube(Vector3.ZERO, Vector3(0, UPPER_ARM, 0), [0.08, 0.08, 0.071, 0.065, 0.061], 14)
	return g


static func forearm(s: float) -> Geo:
	var g := Geo.new()
	_jacket(g)
	g.ball(Vector3.ZERO, 0.0615)
	g.tube(Vector3.ZERO, Vector3(0, FOREARM - 0.05, 0), [0.06, 0.063, 0.056, 0.048, 0.043], 14)
	_pad(g, 0.3)
	g.ball(Vector3(-s * 0.016, 0.012, -0.034), 0.046, 0.9, 1.25, 0.66)                 # elbow cup and slider
	_leather(g, BLK)
	g.tube(Vector3(0, FOREARM - 0.115, 0), Vector3(0, FOREARM - 0.03, 0), [0.049, 0.053, 0.051, 0.046], 14)       # gauntlet
	return g


# Fist round the grip: the bar runs along X through the origin; the wrist comes in from -Z. Knuckles up and forward.
static func hand(s: float) -> Geo:
	var g := Geo.new()
	_leather(g, 0.03)
	g.ball(Vector3(0, 0.02, -0.032), 0.044, 1.0, 0.62, 1.15)                          # back of the hand
	for k in 4:
		var x := (k - 1.5) * 0.0205
		var r := 0.0122 - absf(k - 1.3) * 0.0008
		g.sweep([Vector3(x, 0.03, -0.034), Vector3(x, 0.036, -0.008), Vector3(x, 0.03, 0.018), Vector3(x, 0.006, 0.034), Vector3(x, -0.018, 0.024), Vector3(x, -0.026, 0.002), Vector3(x, -0.024, -0.008)], [r, r, r, r, r * 0.96, r * 0.9, 0.003], 6)
	g.sweep([Vector3(-s * 0.03, 0.02, -0.04), Vector3(-s * 0.038, 0.004, -0.024), Vector3(-s * 0.04, -0.016, -0.004), Vector3(-s * 0.04, -0.02, 0.012)], [0.014, 0.0135, 0.012, 0.004], 6)      # thumb under the bar
	_pad(g, 0.16)
	g.box(0.074, 0.013, 0.026, 0, 0.0425, -0.004, 0.25)                                # knuckle guard
	return g


static func thigh(s: float) -> Geo:
	var g := Geo.new()
	_leather(g, PANT)
	g.ball(Vector3.ZERO, 0.108, 1, 0.98, 1)
	g.tube(Vector3.ZERO, Vector3(0, THIGH, 0), [0.106, 0.11, 0.101, 0.09, 0.08], 14)
	g.paint(0.5, 0.5, 0.52, 0.52, 0.05, Geo.Mode.LEATHER)
	g.box(0.01, 0.2, 0.05, -s * 0.1, 0.2, 0.0, 0, 0, -s * 0.05)                        # stripe down the seam
	return g


static func shin(s: float) -> Geo:
	var g := Geo.new()
	_leather(g, PANT)
	g.ball(Vector3.ZERO, 0.0815)
	g.tube(Vector3.ZERO, Vector3(0, SHIN * 0.55, 0), [0.078, 0.085, 0.082, 0.074], 14)
	_pad(g, 0.2)
	g.ball(Vector3(-s * 0.03, 0.0, 0.034), 0.058, 0.62, 1.05, 0.9)                       # knee slider
	_leather(g, BOOT)
	g.tube(Vector3(0, SHIN * 0.42, 0), Vector3(0, SHIN, 0), [0.081, 0.078, 0.069, 0.06, 0.058], 14)                # boot shaft
	_pad(g, 0.3)
	g.ball(Vector3(0, SHIN * 0.66, 0.05), 0.042, 0.9, 2.0, 0.5)
	return g


# Ankle at the origin, sole down at y = -0.085, toes along +Z.
static func boot(s: float) -> Geo:
	var g := Geo.new()
	_leather(g, BOOT)
	g.ball(Vector3.ZERO, 0.061)
	g.ball(Vector3(0, -0.035, -0.035), 0.052, 0.92, 0.85, 1.05)
	g.tube(Vector3(0, -0.026, -0.02), Vector3(0, -0.047, 0.165), [0.05, 0.057, 0.054, 0.046, 0.03], 12, true)
	g.ball(Vector3(0, -0.047, 0.16), 0.041, 1.05, 0.72, 1.1)
	_pad(g, 0.3)
	g.ball(Vector3(s * 0.035, -0.045, 0.15), 0.026, 0.5, 0.8, 1.5, 8, 6)                # toe slider
	g.paint(0.008, -1, -1, 0.9)
	g.profile([[-0.085, -0.066], [0.02, -0.07], [0.19, -0.068], [0.2, -0.076], [0.18, -0.086], [0.03, -0.086], [0.0, -0.092], [-0.08, -0.092]], 0.084, 0.006, false, Callable(), 0.7, 1)
	return g


# Centre of the skull at the origin, looking along +Z. Shell takes the helmet tint; there is a face behind the visor.
static func helmet() -> Geo:
	var g := Geo.new()
	var sc := Vector3(1, 1.03, 1.2)
	g.paint(1, 1, 1, 0.22, 0.12, Geo.Mode.PAINT, 1.0)
	var segs := 32
	var rows := 18
	for j in rows:
		for i in segs:
			var q: Array[Vector3] = []
			for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var ph := float(j + d.y) / rows * PI
				var th := float(i + d.x) / segs * TAU
				q.append(Vector3(sin(ph) * cos(th), cos(ph), sin(ph) * sin(th)))
			var mid := (q[0] + q[1] + q[2] + q[3]) * 0.25 * 0.139 * sc
			if (mid.z > 0.09 and mid.y > -0.004 and mid.y < 0.062 and absf(mid.x) < 0.112) or mid.y < -0.118: continue          # eye port and neck hole
			var stripe := mid.y > -0.1 and mid.y < -0.066
			g._c.a = 0.0 if stripe else 1.0
			if stripe: g._c.r = 0.27; g._c.g = 0.27; g._c.b = 0.28
			else: g._c.r = 1.0; g._c.g = 1.0; g._c.b = 1.0
			var nn := q.map(func(e: Vector3) -> Vector3: return (e / sc).normalized())
			var pp := q.map(func(e: Vector3) -> Vector3: return e * 0.139 * sc)
			g.tri(pp[0], pp[1], pp[2], nn[0], nn[1], nn[2])
			g.tri(pp[0], pp[2], pp[3], nn[0], nn[2], nn[3])
	g.paint(1, 1, 1, 0.22, 0.12, Geo.Mode.PAINT, 1.0)
	g.ball(Vector3(0, -0.074, 0.072), 0.098, 1.1, 0.5, 0.82, 16, 8)                    # chin bar
	g.profile([[-0.05, 0.128], [-0.19, 0.06], [-0.2, 0.03], [-0.13, 0.06], [-0.04, 0.1]], 0.1, 0.008)                # spoiler
	g.paint(0.03, -1, -1, 0.6)
	g.box(0.05, 0.012, 0.09, 0, 0.142, 0.03)
	for s: float in [1.0, -1.0]: g.box(0.012, 0.02, 0.05, s * 0.045, -0.07, 0.13)
	g.tube(Vector3(0, -0.13, 0.004), Vector3(0, -0.108, 0.004), [0.098, 0.112, 0.1], 20)
	# face
	g.paint(1, 1, 1, 0.55, 0.0, Geo.Mode.SKIN)
	g.ball(Vector3(0, -0.005, 0.012), 0.112, 0.92, 1.08, 1.06, 14, 10)
	g.ball(Vector3(0, 0.0, 0.128), 0.017, 0.8, 1.5, 1.0, 8, 6)
	for s: float in [1.0, -1.0]:
		g.paint(1, 1, 1, 0.55, 0.0, Geo.Mode.SKIN)
		g.ball(Vector3(s * 0.04, -0.012, 0.1), 0.03, 1, 0.8, 0.6, 8, 6)
		g.paint(0.85, 0.85, 0.83, 0.25)
		g.ball(Vector3(s * 0.037, 0.022, 0.1185), 0.0135, 1.5, 0.75, 0.5, 8, 6)
		g.paint(0.02, 0.015, 0.012, 0.15)
		g.ball(Vector3(s * 0.037, 0.022, 0.1238), 0.0072, 1, 1, 0.5, 7, 5)
		g.paint(0.06, 0.04, 0.03, 0.8)
		g.box(0.036, 0.006, 0.01, s * 0.038, 0.04, 0.113, 0, 0, -s * 0.12)
	return g


static func visor() -> Geo:
	var g := Geo.new()
	var sc := Vector3(1, 1.03, 1.2) * 0.1415
	var pts := PackedVector3Array()
	var nor := PackedVector3Array()
	var cols := 15
	for j in 9:
		var ph := 1.08 + j / 8.0 * 0.56
		for i in cols:
			var th := PI / 2 - 1.02 + i / float(cols - 1) * 2.04
			var o := Vector3(sin(ph) * cos(th), cos(ph), sin(ph) * sin(th))
			pts.append(o * sc)
			nor.append((o / sc).normalized())
	for j in 8:        # lighter, sky-blue band across the top fading to near black
		var t := clampf(1.0 - j / 7.0, 0.0, 1.0)
		g.paint(lerpf(0.02, 0.16, t * t), lerpf(0.026, 0.22, t * t), lerpf(0.036, 0.3, t * t), 0.05, 0.25, Geo.Mode.GLASS)
		g.sheet(pts.slice(j * cols, (j + 2) * cols), nor.slice(j * cols, (j + 2) * cols), cols, false)
	return g


# Weapons: grip at the origin, business end along +Y.
static func weapon(kind: String) -> Geo:
	var g := Geo.new()
	match kind:
		"bat":
			g.paint(0.05, 0.05, 0.055, 0.8, 0.0, Geo.Mode.PAD)
			g.tube(Vector3(0, -0.065, 0), Vector3(0, 0.2, 0), [0.0, 0.026, 0.016, 0.015, 0.0145], 14)
			g.paint(0.52, 0.3, 0.13, 0.5)
			g.tube(Vector3(0, 0.2, 0), Vector3(0, 0.805, 0), [0.0145, 0.017, 0.022, 0.029, 0.033, 0.034, 0.033, 0.028, 0.0], 14)
		"machete":
			g.paint(0.5, 0.52, 0.55, 0.3, 0.95, Geo.Mode.METAL)
			g.xf = Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3.ZERO)
			g.profile([[-0.012, 0.11], [0.02, 0.11], [0.03, 0.3], [0.05, 0.5], [0.046, 0.58], [0.0, 0.64], [-0.02, 0.6], [-0.014, 0.3]], 0.007, 0.003, false, Callable(), 0.4, 1)
			g.xf = Transform3D.IDENTITY
			g.paint(0.05, 0.035, 0.025, 0.7, 0.0, Geo.Mode.PAD)
			g.box(0.034, 0.14, 0.026, 0, 0.035, 0)
			g.paint(0.3, 0.26, 0.16, 0.4, 0.8, Geo.Mode.METAL)
			g.box(0.05, 0.014, 0.03, 0, 0.108, 0)
		"katana":
			var pts := []
			for i in 13: pts.append([0.016 - 0.05 * pow(i / 12.0, 2) - (0.012 if i == 12 else 0.0), 0.15 + i / 12.0 * 0.74])
			for i in range(12, -1, -1): pts.append([-0.014 - 0.05 * pow(i / 12.0, 2), 0.15 + i / 12.0 * 0.74 - (0.03 if i == 12 else 0.0)])
			g.paint(0.62, 0.64, 0.68, 0.18, 0.95, Geo.Mode.METAL)
			g.xf = Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3.ZERO)
			g.profile(pts, 0.008, 0.0035, false, Callable(), 0.4, 1)
			g.xf = Transform3D.IDENTITY
			g.paint(0.03, 0.03, 0.035, 0.7, 0.0, Geo.Mode.PAD)
			g.limb(Vector3(0, -0.135, 0), Vector3(0, 0.135, 0), 0.0165, 0.0155, 10)
			g.paint(0.6, 0.5, 0.24, 0.35, 0.9, Geo.Mode.METAL)
			g.limb(Vector3(0, 0.138, 0), Vector3(0, 0.146, 0), 0.04, 0.04, 18)
			g.limb(Vector3(0, -0.153, 0), Vector3(0, -0.133, 0), 0.016, 0.018, 10)
		"chain":                                              # hanging still: far riders and the menu
			for i in 24:
				var l := link(0.036)
				g.add(l, Transform3D(Basis(Vector3.UP, PI * 0.5 * (i & 1)), Vector3(0, -0.03 - 0.036 * i, 0)))
		_:                                                    # police baton
			g.paint(0.03, -1, -1, 0.5, 0.2)
			g.limb(Vector3(0, -0.06, 0), Vector3(0, 0.56, 0), 0.019, 0.019, 12)
			g.limb(Vector3(-0.005, 0.08, 0), Vector3(0.105, 0.08, 0), 0.014, 0.014, 10)
	return g


# One link, stretched along Y so neighbours interlock.
static func link(pitch: float) -> Geo:
	var g := Geo.new()
	g.paint(0.55, 0.57, 0.6, 0.32, 0.95, Geo.Mode.METAL)
	var r := 0.0062
	var hw := 0.0135
	var hl := pitch * 0.5 + r * 0.6 - hw + 0.004
	var path: Array[Vector3] = []
	for i in 7: path.append(Vector3(cos(i / 6.0 * PI) * hw, hl + sin(i / 6.0 * PI) * hw, 0))
	for i in 7: path.append(Vector3(-cos(i / 6.0 * PI) * hw, -hl - sin(i / 6.0 * PI) * hw, 0))
	g.sweep(path, [r], 6, true)
	return g
