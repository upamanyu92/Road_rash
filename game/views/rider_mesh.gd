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


# A racing suit in panels: the instance's colour for the big ones, black and white for the rest, ribbed stretch where it has to bend.
static func _jacket(g: Geo, k := 1.0) -> void: g.paint(k, k, k, 0.42, 0.05, Geo.Mode.LEATHER, 1.0)
static func _leather(g: Geo, k: float) -> void: g.paint(k, -1, -1, 0.48, 0.05, Geo.Mode.LEATHER)
static func _white(g: Geo) -> void: g.paint(0.62, 0.62, 0.6, 0.42, 0.05, Geo.Mode.LEATHER)
static func _ribs(g: Geo) -> void: g.paint(0.035, 0.035, 0.038, 0.8, 0.0, Geo.Mode.RIBS)
static func _pad(g: Geo, k: float) -> void: g.paint(k, -1, -1, 0.72, 0.0, Geo.Mode.PAD)
static func _hard(g: Geo, k: float) -> void: g.paint(k, k, k * 1.04, 0.26, 0.25, Geo.Mode.PAINT)
static func _metal(g: Geo) -> void: g.paint(0.62, 0.63, 0.66, 0.28, 0.9, Geo.Mode.METAL)


# Smooth look-up in a table of evenly spaced numbers.
static func _at(t: Array, v: float) -> float:
	var f := clampf(v, 0.0, 1.0) * (t.size() - 1)
	var i := mini(int(f), t.size() - 2)
	return cubic_interpolate(t[i], t[i + 1], t[maxi(i - 1, 0)], t[mini(i + 2, t.size() - 1)], f - i)


static func _bump(x: float, w: float) -> float: return exp(-x * x / (w * w))
static func _wrap(a: float) -> float: return wrapf(a, -PI, PI)


# Hip at the origin, spine up +Y, chest at y = SPINE. +Z is the rider's front.
static func torso() -> Geo:
	var g := Geo.new()
	var wide := [0.12, 0.158, 0.17, 0.162, 0.148, 0.146, 0.157, 0.176, 0.194, 0.204, 0.198, 0.15, 0.082]
	var back := [0.108, 0.134, 0.135, 0.12, 0.106, 0.103, 0.11, 0.121, 0.128, 0.125, 0.112, 0.09, 0.072]
	var front := [0.09, 0.106, 0.108, 0.102, 0.097, 0.098, 0.106, 0.117, 0.122, 0.116, 0.102, 0.084, 0.068]
	var lean := [0.0, 0.0, -0.002, -0.006, -0.012, -0.018, -0.025, -0.031, -0.034, -0.032, -0.024, -0.012, 0.0]
	var y0 := -0.065
	var y1 := 0.625
	g.skin(26, 24, func(u: float, v: float) -> Vector3:
		var th := u * TAU
		var y := lerpf(y0, y1, v)
		var c := cos(th)
		var s := sin(th)
		var x := signf(c) * pow(absf(c), 0.84) * _at(wide, v)
		var d := signf(s) * pow(absf(s), 0.9)
		var z := d * (_at(front, v) if s > 0.0 else _at(back, v))
		if s < 0.0:                         # the back: shoulder blades, the channel of the spine, plates of the protector under the leather
			var a := _wrap(th - PI * 1.5)
			var q := 0.011 * (_bump(a - 0.62, 0.3) + _bump(a + 0.62, 0.3)) * _bump(y - 0.4, 0.08) - 0.006 * _bump(a, 0.1) * _bump(y - 0.27, 0.16)
			if absf(a) < 0.5 and y > 0.24 and y < 0.5: q += 0.004 - 0.0045 * _bump(fposmod(y, 0.052) - 0.026, 0.006)
			q += 0.016 * (_bump(a - 0.5, 0.4) + _bump(a + 0.5, 0.4)) * _bump(y + 0.01, 0.06)
			z -= q
		x *= 1.0 + 0.014 * sin(y * 130.0) * _bump(y - 0.21, 0.05)                 # folds at the waist
		return Vector3(x, y, z + _at(lean, v)), func(u: float, v: float) -> void:
		var a := _wrap(u * TAU - PI * 1.5)
		var y := lerpf(y0, y1, v)
		var side := absf(absf(a) - PI * 0.5)
		if y < 0.185: _leather(g, PANT) if absf(a) > 0.95 or y > 0.15 else _leather(g, 0.02)
		elif y < 0.245: _ribs(g) if absf(a) < 1.15 else _leather(g, PANT)
		elif y < 0.262: _white(g)
		elif side < 0.36 and y < 0.43: _leather(g, 0.03)
		elif y > 0.505: _leather(g, 0.03)
		elif y > 0.478: _white(g) if absf(a) > 0.34 else _leather(g, 0.03)
		else: _jacket(g), true)
	# aerodynamic hump from between the shoulder blades to behind the helmet
	var hw := [0.012, 0.045, 0.066, 0.074, 0.07, 0.058, 0.04]
	var hd := [0.0, 0.022, 0.044, 0.062, 0.074, 0.07, 0.03]
	g.skin(10, 8, func(u: float, v: float) -> Vector3:
		var t := (u * 2.0 - 1.0)
		var y := lerpf(0.3, 0.6, v)
		return Vector3(t * _at(hw, v), y, -0.13 - _at(hd, v) * pow(maxf(0.0, 1.0 - t * t), 0.6) + 0.028 * t * t + 0.012 * v * v), func(u: float, v: float) -> void:
		var t := absf(u * 2.0 - 1.0)
		if t < 0.16: _white(g)
		elif t < 0.72 and v < 0.86: _jacket(g)
		else: _leather(g, 0.03), true)
	# collar, chest pads, zip
	_leather(g, 0.03)
	g.tube(Vector3(0, 0.595, -0.008), Vector3(0, 0.655, 0.002), [0.08, 0.074, 0.07], 16)
	g.paint(0.02, -1, -1, 0.9)
	g.tube(Vector3(0, 0.61, -0.006), Vector3(0, 0.712, 0.006), [0.06, 0.056, 0.058], 12)
	_pad(g, 0.05)
	for s: float in [1.0, -1.0]: g.ball(Vector3(s * 0.076, 0.4, 0.07), 0.062, 1.0, 0.8, 0.5, 10, 6)
	_metal(g)
	g.box(0.008, 0.3, 0.006, 0, 0.4, 0.09, -0.06)
	return g


# A limb from its upper joint down +Y. `r` = radii, `swell(theta, v)` adds muscle, `ink(theta, v)` paints; theta 0 is the front (+Z),
# a quarter turn on is +X.
static func _limb(g: Geo, len: float, r: Array, swell: Callable, ink: Callable, cols := 16, rows := 11, v0 := 0.0, v1 := 1.0) -> void:
	g.skin(cols, rows, func(u: float, v: float) -> Vector3:
		var th := u * TAU
		var t := lerpf(v0, v1, v)
		var q: float = _at(r, t) + swell.call(_wrap(th), t)
		return Vector3(sin(th) * q, t * len, cos(th) * q), func(u: float, v: float) -> void: ink.call(_wrap(u * TAU), lerpf(v0, v1, v)))


static func upper_arm(s: float) -> Geo:
	var g := Geo.new()
	var out := -s * PI * 0.5                # where the side away from the body is
	_leather(g, 0.03)
	g.ball(Vector3(-s * 0.004, 0, 0), 0.087, 1, 0.98, 1, 12, 7)
	_limb(g, UPPER_ARM, [0.078, 0.084, 0.08, 0.071, 0.064, 0.061], func(th: float, v: float) -> float:
		return 0.009 * _bump(_wrap(th - PI), 0.9) * _bump(v - 0.45, 0.25) + 0.007 * _bump(th, 0.7) * _bump(v - 0.55, 0.2) + 0.0032 * sin(v * 95.0 + sin(th) * 1.5) * _bump(v - 0.95, 0.2), func(th: float, v: float) -> void:
		var o := absf(_wrap(th - out))
		if o > 2.2 and v > 0.2: _ribs(g)
		elif v > 0.34 and v < 0.43: _white(g)
		elif v > 0.43 and v < 0.5: _leather(g, 0.03)
		else: _jacket(g))
	# shoulder armour: a hard cup with a metal slider let into it
	_hard(g, 0.03)
	g.ball(Vector3(-s * 0.036, -0.014, 0.0), 0.076, 0.9, 0.8, 1.06, 14, 8)
	_metal(g)
	g.ball(Vector3(-s * 0.062, -0.022, 0.0), 0.053, 0.94, 0.72, 0.95, 12, 7)
	return g


static func forearm(s: float) -> Geo:
	var g := Geo.new()
	var out := -s * PI * 0.5
	_ribs(g)
	g.ball(Vector3.ZERO, 0.0625, 1, 1, 1, 12, 7)
	_limb(g, FOREARM - 0.05, [0.06, 0.066, 0.065, 0.058, 0.05, 0.044], func(th: float, v: float) -> float:
		return 0.006 * _bump(_wrap(th - out), 0.8) * _bump(v - 0.3, 0.2) + 0.0028 * sin(v * 70.0) * _bump(v, 0.2), func(th: float, v: float) -> void:
		var o := absf(_wrap(th - out))
		if o > 2.1: _leather(g, 0.03)
		elif o < 0.5 and v > 0.25: _white(g)
		else: _jacket(g))
	_hard(g, 0.05)
	g.ball(Vector3(-s * 0.018, 0.012, -0.036), 0.047, 0.9, 1.3, 0.66, 12, 8)             # elbow cup
	g.paint(0.9, 0.35, 0.02, 0.5, 0, Geo.Mode.PAD)
	g.ball(Vector3(-s * 0.03, 0.03, -0.052), 0.03, 0.8, 1.35, 0.6, 10, 6)               # and its slider
	# glove gauntlet with its strap
	_leather(g, 0.025)
	g.tube(Vector3(0, FOREARM - 0.128, 0), Vector3(0, FOREARM - 0.028, 0), [0.05, 0.058, 0.055, 0.05, 0.045], 16)
	_white(g)
	g.tube(Vector3(0, FOREARM - 0.085, 0), Vector3(0, FOREARM - 0.066, 0), [0.0565, 0.0565], 16)
	_hard(g, 0.04)
	g.ball(Vector3(-s * 0.03, FOREARM - 0.085, -0.03), 0.026, 0.9, 1.5, 0.9, 8, 6)
	return g


# Fist round the grip: the bar runs along X through the origin; the wrist comes in from -Z. Knuckles up and forward.
static func hand(s: float) -> Geo:
	var g := Geo.new()
	_leather(g, 0.025)
	g.ball(Vector3(0, 0.02, -0.032), 0.044, 1.0, 0.62, 1.15)                          # back of the hand
	for k in 4:
		var x := (k - 1.5) * 0.0205
		var r := 0.0122 - absf(k - 1.3) * 0.0008
		g.sweep([Vector3(x, 0.03, -0.034), Vector3(x, 0.036, -0.008), Vector3(x, 0.03, 0.018), Vector3(x, 0.006, 0.034), Vector3(x, -0.02, 0.02), Vector3(x, -0.024, -0.008)], [r, r, r, r, r * 0.94, 0.003], 5)
	g.sweep([Vector3(-s * 0.03, 0.02, -0.04), Vector3(-s * 0.038, 0.004, -0.024), Vector3(-s * 0.04, -0.016, -0.004), Vector3(-s * 0.04, -0.02, 0.012)], [0.014, 0.0135, 0.012, 0.004], 6)      # thumb under the bar
	_jacket(g)
	g.ball(Vector3(0, 0.036, -0.042), 0.027, 1.1, 0.5, 0.95, 10, 6)
	_hard(g, 0.05)
	g.profile([[-0.018, 0.038], [0.012, 0.041], [0.016, 0.047], [-0.004, 0.054], [-0.018, 0.05]], 0.076, 0.006, false, Callable(), 0.5, 1)          # knuckle guard
	_metal(g)
	for k in 4: g.ball(Vector3((k - 1.5) * 0.019, 0.05, -0.004), 0.0052, 1, 1, 1.4, 6, 4)
	return g


static func thigh(s: float) -> Geo:
	var g := Geo.new()
	var out := -s * PI * 0.5
	_leather(g, PANT)
	g.ball(Vector3.ZERO, 0.108, 1, 0.98, 1, 12, 7)
	_limb(g, THIGH, [0.104, 0.112, 0.11, 0.1, 0.09, 0.082, 0.078], func(th: float, v: float) -> float:
		return 0.011 * _bump(th, 0.9) * _bump(v - 0.45, 0.28) + 0.009 * _bump(_wrap(th - PI), 0.8) * _bump(v - 0.4, 0.25) + 0.0035 * sin(v * 80.0 + sin(th * 2.0)) * (_bump(v - 1.0, 0.14) + _bump(v, 0.1)), func(th: float, v: float) -> void:
		var o := absf(_wrap(th - out))
		if absf(th) < 1.1 and v > 0.7: _ribs(g)
		elif o < 0.62 and v > 0.12 and v < 0.66: _jacket(g) if o < 0.44 else _white(g)
		elif absf(_wrap(th - PI)) < 0.7: _leather(g, 0.022)
		else: _leather(g, PANT), 16, 12)
	_pad(g, 0.04)
	g.ball(Vector3(-s * 0.06, 0.02, 0.0), 0.075, 0.75, 1.15, 1.0, 10, 7)
	return g


static func shin(s: float) -> Geo:
	var g := Geo.new()
	_ribs(g)
	g.ball(Vector3.ZERO, 0.08, 1, 1, 1, 12, 7)
	_limb(g, SHIN, [0.076, 0.086, 0.088, 0.08], func(th: float, v: float) -> float:
		return 0.01 * _bump(_wrap(th - PI), 0.9) * _bump(v - 0.3, 0.18) + 0.003 * sin(v * 100.0) * _bump(v, 0.12), func(th: float, _v: float) -> void:
		_leather(g, PANT) if absf(th) < 2.0 else _ribs(g), 16, 5, 0.0, 0.5)
	# knee: cup, then the puck that touches down in corners
	_hard(g, 0.035)
	g.ball(Vector3(-s * 0.018, 0.0, 0.032), 0.064, 0.86, 1.15, 0.84, 14, 9)
	_metal(g)
	g.ball(Vector3(-s * 0.012, -0.012, 0.062), 0.034, 0.9, 1.3, 0.7, 10, 7)
	g.paint(0.85, 0.3, 0.02, 0.55, 0, Geo.Mode.PAD)
	g.profile([[-0.035, -0.045], [0.04, -0.05], [0.055, 0.0], [0.035, 0.055], [-0.03, 0.05]], 0.034, 0.008, false, Callable(), 0.5, 1)
	for i in range(g.v.size() - 1, -1, -1):                     # the puck was modelled in the middle: move it to the outside of the knee
		if g.c[i].r < 0.9: break
		g.v[i] += Vector3(-s * 0.066, 0.01, 0.018)
	# boot shaft: shin plate, buckle, calf vent
	_limb(g, SHIN, [0.0, 0.0, 0.0, 0.098, 0.091, 0.081, 0.071, 0.064, 0.061], func(th: float, v: float) -> float: return 0.005 * _bump(_wrap(th - PI), 0.6) * _bump(v - 0.6, 0.15), func(th: float, v: float) -> void:
		if v < 0.44: _white(g)
		elif absf(_wrap(th - PI)) < 0.5 and v > 0.5 and v < 0.9: _ribs(g)
		else: _leather(g, BOOT), 15, 7, 0.4, 1.0)
	_hard(g, 0.06)
	g.ball(Vector3(0, SHIN * 0.68, 0.046), 0.046, 0.95, 2.15, 0.62, 12, 8)
	_jacket(g)
	g.ball(Vector3(0, SHIN * 0.6, 0.062), 0.03, 0.7, 1.9, 0.5, 8, 6)
	_metal(g)
	g.box(0.01, 0.022, 0.05, -s * 0.07, SHIN * 0.74, 0.012, 0, 0.12)
	return g


# Ankle at the origin, sole down at y = -0.085, toes along +Z.
static func boot(s: float) -> Geo:
	var g := Geo.new()
	_leather(g, BOOT)
	g.ball(Vector3.ZERO, 0.061, 1, 1, 1, 12, 8)
	var w := [0.03, 0.041, 0.043, 0.043, 0.047, 0.05, 0.046, 0.034, 0.012]
	var up := [-0.02, 0.012, 0.02, 0.006, -0.008, -0.016, -0.024, -0.034, -0.052]
	g.skin(14, 10, func(u: float, v: float) -> Vector3:
		var th := u * TAU
		var z := lerpf(-0.086, 0.202, v)
		var top := _at(up, v)
		var mid := (top - 0.076) * 0.5
		return Vector3(cos(th) * pow(absf(cos(th)), -0.15 if absf(cos(th)) > 0.01 else 0.0) * _at(w, v), mid + sin(th) * (top - mid), z), func(u: float, v: float) -> void:
		var side := absf(cos(u * TAU))
		if v > 0.8: _hard(g, 0.05)
		elif v > 0.56 and v < 0.66 and sin(u * TAU) > 0.0: _white(g)
		elif side > 0.75 and v > 0.3 and v < 0.52: _jacket(g)
		else: _leather(g, BOOT), true)
	_hard(g, 0.05)
	g.ball(Vector3(0, -0.03, -0.058), 0.044, 0.95, 0.95, 0.72, 12, 8)                   # heel cup
	g.ball(Vector3(-s * 0.046, 0.0, 0.0), 0.03, 0.42, 1.1, 1.1, 10, 6)                  # ankle bone guard
	_metal(g)
	g.ball(Vector3(s * 0.037, -0.045, 0.15), 0.026, 0.5, 0.8, 1.5, 8, 6)                # toe slider
	g.paint(0.008, -1, -1, 0.9)
	g.profile([[-0.088, -0.064], [0.02, -0.068], [0.19, -0.066], [0.206, -0.074], [0.19, -0.086], [0.03, -0.086], [0.0, -0.092], [-0.082, -0.092]], 0.092, 0.006, false, Callable(), 0.7, 1)
	return g


# The shell of the helmet: where a direction from the middle of the skull meets it. Long and narrow, chin thrust forward, tucked in
# under the back of the head, with a ridge sweeping back from the corner of the eye port.
static func _shell(d: Vector3, off := 0.0) -> Vector3:
	var low := smoothstep(0.05, -0.75, d.y)
	var fwd := smoothstep(0.1, 0.9, d.z)
	var aft := smoothstep(0.0, -0.9, d.z)
	var r := Vector3(0.136 * (1.0 - 0.2 * low * fwd - 0.1 * low * aft), 0.143 + 0.004 * aft - 0.014 * low, 0.16 + 0.016 * low * fwd + 0.01 * aft * (1.0 - low) - 0.022 * low * aft)
	var ridge := 0.0045 * _bump(d.y - 0.34 - 0.24 * minf(d.z, 0.3), 0.08) * smoothstep(0.3, 0.8, absf(d.x)) + 0.004 * _bump(absf(d.x) - 0.3, 0.07) * smoothstep(0.55, 0.9, d.y)
	return d * (r + Vector3.ONE * (ridge + off))


# Centre of the skull at the origin, looking along +Z. Shell takes the helmet tint, with black and white graphics.
static func helmet() -> Geo:
	var g := Geo.new()
	g.paint(1, 1, 1, 0.14, 0.12, Geo.Mode.SHELL, 1.0)                   # its graphics are drawn by shaders/solid.gdshader
	var segs := 32
	var rows := 20
	var dir := func(i: int, j: int) -> Vector3:
		var ph := float(j) / rows * PI
		var th := float(i) / segs * TAU
		return Vector3(sin(ph) * cos(th), cos(ph), sin(ph) * sin(th))
	var tilt := func(d: Vector3) -> Vector3:
		var e := 0.01
		var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		var y := x.cross(d)
		return (_shell((d + y * e).normalized()) - _shell((d - y * e).normalized())).cross(_shell((d + x * e).normalized()) - _shell((d - x * e).normalized())).normalized()
	for j in rows:
		for i in segs:
			var q: Array[Vector3] = []
			for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]: q.append(dir.call(i + d.x, j + d.y))
			var m := (q[0] + q[1] + q[2] + q[3]).normalized()
			if (m.z > 0.42 and m.y > -0.1 and m.y < 0.4) or m.y < -0.86: continue                       # eye port and neck hole
			var nn := q.map(func(e: Vector3) -> Vector3:
				var t: Vector3 = tilt.call(e)
				return t if t.dot(e) > 0.0 else -t)
			var pp := q.map(func(e: Vector3) -> Vector3: return _shell(e))
			if pp[0].distance_to(pp[1]) > 1e-4: g.tri(pp[0], pp[1], pp[2], nn[0], nn[1], nn[2])
			if pp[2].distance_to(pp[3]) > 1e-4: g.tri(pp[0], pp[2], pp[3], nn[0], nn[2], nn[3])
	# spoiler at the back, with a slot under it
	g.paint(1, 1, 1, 0.16, 0.12, Geo.Mode.PAINT, 1.0)
	g.profile([[-0.06, 0.143], [-0.16, 0.098], [-0.222, 0.05], [-0.226, 0.036], [-0.17, 0.06], [-0.09, 0.104]], 0.13, 0.012, false, func(z: float, _y: float) -> float: return lerpf(0.72, 1.0, smoothstep(-0.05, -0.2, z)), 0.5, 2)
	g.paint(0.01, -1, -1, 0.8)
	g.box(0.1, 0.016, 0.02, 0, 0.032, -0.172, 0.5)
	# intakes on the brow, chin vent, pivots of the visor, rubber round the neck and the port
	for s: float in [1.0, -1.0]:
		g.box(0.034, 0.012, 0.05, s * 0.036, 0.135, 0.052, 0.34, 0, s * -0.2)
		g.box(0.03, 0.014, 0.02, s * 0.03, -0.085, 0.14, 0.2, s * 0.25)
		g.paint(0.3, 0.3, 0.32, 0.3, 0.8, Geo.Mode.METAL).disc(0.017, 0.008, s * 0.136, 0.018, 0.045, 14)
		g.paint(0.01, -1, -1, 0.8)
	g.tube(Vector3(0, -0.132, -0.004), Vector3(0, -0.104, -0.004), [0.09, 0.108, 0.1], 20)
	g.paint(0.02, -1, -1, 0.9).ball(Vector3(0, -0.01, 0.006), 0.118, 0.94, 1.0, 1.06, 12, 8)
	return g


# Mirror visor: gold at the top running to blue at the bottom.
static func visor() -> Geo:
	var g := Geo.new()
	g.skin(14, 6, func(u: float, v: float) -> Vector3:
		var th := PI * 0.5 - 1.16 + u * 2.32
		var y := lerpf(0.43, -0.13, v)
		var k := sqrt(1.0 - y * y)
		return _shell(Vector3(cos(th) * k, y, sin(th) * k), 0.0035), func(_u: float, v: float) -> void:
		var a := Color(0.9, 0.42, 0.08).lerp(Color(0.5, 0.12, 0.3), smoothstep(0.0, 0.5, v)).lerp(Color(0.06, 0.16, 0.5), smoothstep(0.45, 1.0, v))
		g.paint(a.r, a.g, a.b, 0.05, 0.85, Geo.Mode.GLASS))
	# skin() joins its edges as if the shape went all the way round; here the ends are open, so take the normals from the shell
	for i in g.v.size():
		var d := g.v[i].normalized()
		g.n[i] = Vector3(d.x / 0.14, d.y / 0.145, d.z / 0.168).normalized()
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
