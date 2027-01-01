# The motorcycle, modelled in code. Static parts merge into one mesh; what moves stays separate: the steered front end and the
# two wheels. Model space: +Z forward, +Y up, +X is the rider's LEFT.
class_name BikeMesh

const HEAD_PIVOT := Vector3(0, 0.97, 0.507)          # steering head
const FORK_AXIS := Vector3(0, 0.9428, -0.3333)
const HUB_F := Vector3(0, 0.311, 0.74)
const HUB_R := Vector3(0, 0.32, -0.68)
const R_F := 0.311
const R_R := 0.32
const GRIP := Vector3(0.292, 0.9585, 0.429)          # centre of the left grip, bars straight
const PEG := Vector3(0.232, 0.42, -0.3)              # centre of the left footpeg

const GOLD := [0.95, 0.62, 0.16]
const ALU := [0.5, 0.52, 0.56]
const TI := [0.72, 0.68, 0.64]


# The paints of one machine: the instance's colour, white and black graphics over it, carbon and bare plastic.
static func _inks(g: Geo) -> Dictionary:
	return {
		"main": func() -> void: g.paint(1, 1, 1, 0.24, 0.25, Geo.Mode.PAINT, 1.0),
		"white": func() -> void: g.paint(0.72, 0.72, 0.7, 0.26, 0.1, Geo.Mode.PAINT),
		"black": func() -> void: g.paint(0.016, 0.016, 0.018, 0.26, 0.2, Geo.Mode.PAINT),
		"carbon": func() -> void: g.paint(0.05, 0.052, 0.056, 0.3, 0.3, Geo.Mode.CARBON),
		"plastic": func() -> void: g.paint(0.022, -1, -1, 0.6, 0.0),
		"alloy": func() -> void: g.paint(0.5, 0.51, 0.54, 0.36, 0.95, Geo.Mode.METAL),
		"steel": func() -> void: g.paint(0.72, 0.72, 0.74, 0.2, 0.95, Geo.Mode.METAL),
		"hide": func() -> void: g.paint(0.024, -1, -1, 0.7, 0.0, Geo.Mode.LEATHER),
	}


static func body() -> Geo:
	var g := Geo.new()
	var q := _inks(g)
	# --- nose
	g.hull([
		[1.075, [0, 0.845], [0.018, 0.845], [0.042, 0.832], [0.052, 0.806], [0.04, 0.782], [0.02, 0.772], [0, 0.77]],
		[1.02, [0, 0.895], [0.045, 0.89], [0.096, 0.864], [0.12, 0.816], [0.1, 0.766], [0.05, 0.737], [0, 0.732]],
		[0.92, [0, 0.955], [0.075, 0.95], [0.155, 0.907], [0.187, 0.832], [0.165, 0.745], [0.085, 0.7], [0, 0.69]],
		[0.8, [0, 0.99], [0.1, 0.985], [0.2, 0.935], [0.235, 0.84], [0.215, 0.72], [0.12, 0.67], [0, 0.66]],
		[0.68, [0, 1.005], [0.115, 1.0], [0.222, 0.95], [0.255, 0.84], [0.238, 0.7], [0.15, 0.645], [0, 0.64]],
	], [q.white, q.main, q.main, q.black, q.black, q.plastic], [3], 2)
	# ram-air duct between the eyes
	q.plastic.call()
	g.box(0.07, 0.03, 0.03, 0, 0.812, 1.066, 0.1)
	# --- side fairings, an outer skin and the dark inside of it
	var side := [
		[0.74, [0.212, 0.962], [0.246, 0.9], [0.259, 0.8], [0.245, 0.68], [0.205, 0.56]],
		[0.58, [0.206, 0.985], [0.253, 0.9], [0.27, 0.77], [0.25, 0.62], [0.2, 0.48]],
		[0.4, [0.2, 0.955], [0.251, 0.86], [0.268, 0.72], [0.245, 0.56], [0.19, 0.42]],
		[0.22, [0.205, 0.87], [0.24, 0.78], [0.252, 0.66], [0.232, 0.5], [0.185, 0.36]],
		[0.06, [0.2, 0.79], [0.224, 0.71], [0.232, 0.6], [0.215, 0.46], [0.175, 0.33]],
		[-0.08, [0.185, 0.73], [0.202, 0.66], [0.207, 0.57], [0.195, 0.45], [0.165, 0.33]],
	]
	g.hull(side, [q.main, q.main, q.white, q.black], [2], 2)
	g.hull(side.map(func(e: Array) -> Array: return [e[0]] + e.slice(1).map(func(p: Array) -> Array: return [p[0] - 0.014, p[1]])).map(func(e: Array) -> Array:
		var r: Array = e.slice(1)
		r.reverse()
		return [e[0]] + r), [q.plastic], [], 1)
	# a second skin over the first, and the slots it lets the hot air out of
	g.hull([
		[0.95, [0.172, 0.9], [0.19, 0.874], [0.196, 0.846]],
		[0.78, [0.228, 0.91], [0.258, 0.872], [0.262, 0.82]],
		[0.58, [0.246, 0.93], [0.281, 0.87], [0.288, 0.79]],
		[0.36, [0.246, 0.87], [0.276, 0.8], [0.281, 0.735]],
		[0.16, [0.226, 0.772], [0.246, 0.732], [0.244, 0.7]],
	], [q.main, q.black], [1], 2)
	q.plastic.call()
	for s: float in [1.0, -1.0]:
		for k in 4: g.box(0.012, 0.1, 0.022, s * (0.256 - k * 0.004), 0.625 - k * 0.032, 0.43 - k * 0.07, 0.5, 0, s * 0.12)
		for k in 5: g.disc(0.007, 0.008, s * (0.272 - k * 0.011), 0.79 - k * 0.07, 0.6 - k * 0.14, 6)
	# winglets
	q.carbon.call()
	for s: float in [1.0, -1.0]:
		g.box(0.12, 0.008, 0.13, s * 0.285, 0.79, 0.74, 0.14, 0, s * -0.16)
		g.box(0.008, 0.075, 0.13, s * 0.343, 0.762, 0.74, 0.14, 0, s * 0.1)
	# --- belly pan
	g.hull([
		[0.42, [0.15, 0.46], [0.135, 0.38], [0.1, 0.31], [0.04, 0.285], [0, 0.28]],
		[0.25, [0.186, 0.46], [0.176, 0.34], [0.135, 0.245], [0.055, 0.205], [0, 0.2]],
		[0.0, [0.186, 0.45], [0.18, 0.33], [0.14, 0.235], [0.06, 0.195], [0, 0.19]],
		[-0.22, [0.165, 0.43], [0.155, 0.33], [0.12, 0.255], [0.05, 0.225], [0, 0.22]],
		[-0.33, [0.12, 0.4], [0.11, 0.34], [0.085, 0.3], [0.035, 0.285], [0, 0.28]],
	], [q.black, q.main, q.black, q.black], [1, 2], 2)
	# --- tank: a stripe down the middle, hollows for the knees, rubber where they grip
	g.hull([
		[0.42, [0, 0.935], [0.034, 0.935], [0.09, 0.93], [0.16, 0.89], [0.175, 0.83], [0.16, 0.77]],
		[0.32, [0, 1.02], [0.034, 1.019], [0.105, 1.01], [0.187, 0.955], [0.201, 0.87], [0.175, 0.78]],
		[0.16, [0, 1.06], [0.034, 1.059], [0.115, 1.045], [0.197, 0.98], [0.206, 0.885], [0.17, 0.78]],
		[0.02, [0, 1.055], [0.034, 1.054], [0.11, 1.04], [0.178, 0.97], [0.172, 0.87], [0.145, 0.78]],
		[-0.1, [0, 1.0], [0.032, 0.999], [0.085, 0.985], [0.126, 0.92], [0.126, 0.845], [0.115, 0.775]],
		[-0.19, [0, 0.9], [0.028, 0.899], [0.065, 0.89], [0.09, 0.855], [0.095, 0.81], [0.09, 0.77]],
	], [q.white, q.main, q.main, q.main, q.black], [1, 4], 3)
	g.paint(0.02, -1, -1, 0.85, 0.0, Geo.Mode.PAD)
	for s: float in [1.0, -1.0]: g.ball(Vector3(s * 0.158, 0.905, 0.0), 0.06, 0.28, 0.8, 1.5, 10, 6)
	q.steel.call()
	g.limb(Vector3(0, 1.055, 0.2), Vector3(0, 1.069, 0.2), 0.04, 0.038, 18)
	g.paint(0.03, -1, -1, 0.4, 0.6, Geo.Mode.METAL).limb(Vector3(0, 1.066, 0.2), Vector3(0, 1.072, 0.2), 0.026, 0.025, 14)
	# --- seat and the bump stop behind the rider
	g.hull([
		[-0.15, [0, 0.868], [0.06, 0.868], [0.096, 0.852], [0.1, 0.8]],
		[-0.25, [0, 0.845], [0.09, 0.845], [0.137, 0.828], [0.142, 0.78]],
		[-0.42, [0, 0.852], [0.095, 0.852], [0.142, 0.834], [0.147, 0.785]],
		[-0.54, [0, 0.89], [0.08, 0.89], [0.12, 0.872], [0.124, 0.815]],
	], [q.hide], [], 2)
	q.hide.call()
	g.profile([[-0.53, 0.88], [-0.585, 0.965], [-0.625, 0.965], [-0.62, 0.88]], 0.16, 0.015)
	# --- tail unit, sharp-edged and swept up
	g.hull([
		[-0.44, [0, 0.82], [0.03, 0.82], [0.08, 0.815], [0.122, 0.8], [0.11, 0.755], [0.06, 0.74], [0, 0.738]],
		[-0.54, [0, 0.9], [0.03, 0.9], [0.088, 0.893], [0.13, 0.853], [0.115, 0.78], [0.06, 0.757], [0, 0.754]],
		[-0.64, [0, 0.955], [0.03, 0.955], [0.08, 0.942], [0.124, 0.882], [0.108, 0.805], [0.055, 0.782], [0, 0.778]],
		[-0.84, [0, 1.0], [0.028, 1.0], [0.068, 0.986], [0.108, 0.932], [0.092, 0.865], [0.048, 0.842], [0, 0.838]],
		[-1.0, [0, 1.032], [0.024, 1.032], [0.054, 1.02], [0.086, 0.977], [0.072, 0.926], [0.038, 0.905], [0, 0.9]],
		[-1.13, [0, 1.055], [0.016, 1.055], [0.036, 1.046], [0.058, 1.018], [0.046, 0.986], [0.024, 0.973], [0, 0.97]],
	], [q.white, q.main, q.main, q.black, q.plastic, q.plastic], [1, 3], 3)
	q.carbon.call()
	for s: float in [1.0, -1.0]: g.box(0.045, 0.006, 0.1, s * 0.09, 0.985, -1.05, -0.2, s * 0.12, s * -0.34)          # blades either side of it
	g.box(0.075, 0.07, 0.014, 0, 1.012, -1.128, -0.25)
	# LED tail light: a V and a bar
	g.paint(1.0, 0.03, 0.015, 0.3, 0.0, Geo.Mode.TAIL, 0.0, 1.0)
	g.box(0.1, 0.014, 0.022, 0, 1.043, -1.136)
	for s: float in [1.0, -1.0]:
		g.box(0.012, 0.062, 0.02, s * 0.038, 1.012, -1.136, 0, 0, s * 0.62)
		g.box(0.05, 0.01, 0.014, s * 0.066, 0.972, -1.06, 0, s * 0.9, s * 0.3)
	# hanger, plate with its lamp, stalked indicators, reflector
	q.plastic.call()
	for s: float in [1.0, -1.0]: g.limb(Vector3(s * 0.03, 0.88, -0.93), Vector3(s * 0.045, 0.755, -1.06), 0.011, 0.009, 5)
	g.box(0.2, 0.016, 0.03, 0, 0.8, -1.035, -0.5)
	for s: float in [1.0, -1.0]: g.limb(Vector3(s * 0.08, 0.8, -1.035), Vector3(s * 0.15, 0.805, -1.045), 0.006, 0.006, 5)
	g.box(0.186, 0.126, 0.008, 0, 0.728, -1.073, -0.3)
	g.paint(0.72, 0.72, 0.7, 0.42).box(0.172, 0.112, 0.01, 0, 0.728, -1.077, -0.3)
	g.paint(0.05, 0.06, 0.12, 0.5)
	for k in 5: g.box(0.016, 0.056, 0.012, -0.056 + k * 0.028, 0.724, -1.0785, -0.3)
	g.paint(0.95, 0.42, 0.04, 0.25, 0, Geo.Mode.GLOW, 0, 0.25)
	for s: float in [1.0, -1.0]: g.box(0.055, 0.017, 0.024, s * 0.168, 0.806, -1.045)
	g.paint(1.0, 0.95, 0.85, 0.3, 0, Geo.Mode.HEAD, 0, 0.5).box(0.03, 0.006, 0.012, 0, 0.793, -1.055)
	# --- frame, swingarm
	g.hull([[0.4, [0.12, 0.9], [0.152, 0.865], [0.12, 0.815]], [0.1, [0.165, 0.79], [0.197, 0.72], [0.165, 0.63]], [-0.12, [0.165, 0.67], [0.195, 0.58], [0.165, 0.48]], [-0.27, [0.15, 0.57], [0.176, 0.47], [0.15, 0.37]]], [q.alloy], [1], 2)
	for s: float in [1.0, -1.0]:
		var arm := Geo.new()
		arm.paint(0.5, 0.51, 0.54, 0.36, 0.95, Geo.Mode.METAL).profile([[-0.16, 0.49], [-0.42, 0.475], [-0.7, 0.37], [-0.765, 0.325], [-0.7, 0.275], [-0.4, 0.335], [-0.16, 0.36]], 0.042, 0.009, false, Callable(), 0.5, 1)
		g.add(arm, Transform3D(Basis.IDENTITY, Vector3(s * 0.128, 0, 0)))
		q.steel.call()
		g.disc(0.03, 0.03, s * 0.152, 0.32, -0.68, 6)                                          # axle nut, chain adjuster
		g.box(0.012, 0.016, 0.1, s * 0.155, 0.32, -0.74)
		g.disc(0.022, 0.02, s * 0.185, 0.44, -0.2, 10)
	# --- engine: cases, covers with their bolts, barrels, radiator, hoses
	g.paint(0.05, 0.05, 0.054, 0.45, 0.6, Geo.Mode.METAL)
	g.box(0.29, 0.25, 0.36, 0, 0.42, 0.02)
	g.box(0.26, 0.26, 0.22, 0, 0.63, 0.17, -0.42)
	g.box(0.22, 0.1, 0.24, 0, 0.78, 0.22, -0.3)
	for s: float in [1.0, -1.0]:
		g.paint(0.16, 0.14, 0.11, 0.35, 0.85, Geo.Mode.METAL)
		g.disc(0.088, 0.03, s * 0.158, 0.42, 0.03, 20)
		g.disc(0.058, 0.03, s * 0.156, 0.49, -0.13, 16)
		q.steel.call()
		for k in 8: g.disc(0.007, 0.034, s * 0.16, 0.42 + cos(k / 8.0 * TAU) * 0.076, 0.03 + sin(k / 8.0 * TAU) * 0.076, 6)
	g.paint(0.03, -1, -1, 0.7, 0.3).box(0.32, 0.28, 0.035, 0, 0.52, 0.42, -0.3)
	g.paint(ALU[0], ALU[1], ALU[2], 0.5, 0.9, Geo.Mode.METAL)
	for k in 10: g.box(0.3, 0.008, 0.045, 0, 0.405 + k * 0.026, 0.455 - 0.31 * k * 0.026, -0.3)
	g.paint(0.015, -1, -1, 0.7)
	for s: float in [1.0, -1.0]: g.sweep([Vector3(s * 0.14, 0.64, 0.4), Vector3(s * 0.165, 0.62, 0.3), Vector3(s * 0.15, 0.55, 0.2)], [0.018], 7)
	# --- rearsets
	for s: float in [1.0, -1.0]:
		q.alloy.call()
		g.box(0.012, 0.17, 0.11, s * 0.192, 0.47, -0.27, 0.15)
		g.limb(Vector3(s * 0.175, 0.42, -0.3), Vector3(s * 0.285, 0.42, -0.3), 0.0135, 0.0125, 8)
		for k in 4: g.disc(0.0155, 0.005, s * (0.215 + k * 0.02), 0.42, -0.3, 8)
		g.sweep([Vector3(s * 0.198, 0.43, -0.3), Vector3(s * 0.212, 0.41, -0.22), Vector3(s * 0.212, 0.4, -0.15)], [0.006], 5)
		g.limb(Vector3(s * 0.212, 0.4, -0.15), Vector3(s * 0.24, 0.4, -0.15), 0.008, 0.008, 6)
		q.carbon.call()
		g.box(0.006, 0.12, 0.085, s * 0.202, 0.52, -0.37, 0.3)      # heel guard
	# --- shock: a spring you can count the turns of
	g.paint(0.9, 0.55, 0.05, 0.35, 0.3, Geo.Mode.METAL)
	var coil: Array = []
	for k in 31: coil.append(Vector3(cos(k / 6.0 * TAU) * 0.034, 0.72 - k * 0.0083, -0.3 + k * 0.0025 + sin(k / 6.0 * TAU) * 0.034))
	g.sweep(coil, [0.0065], 4)
	q.steel.call()
	g.limb(Vector3(0, 0.76, -0.31), Vector3(0, 0.43, -0.21), 0.017, 0.02, 8)
	# --- exhaust: collector, blued link pipe, six-sided can with a carbon cap, strap
	var stops := [TI, [0.82, 0.66, 0.34], [0.56, 0.32, 0.6], [0.2, 0.3, 0.74]]
	var bend := [Vector3(-0.08, 0.235, 0.16), Vector3(-0.12, 0.25, -0.05), Vector3(-0.155, 0.3, -0.22), Vector3(-0.178, 0.37, -0.36), Vector3(-0.186, 0.415, -0.44)]
	for k in 4:
		g.paint(stops[3 - k][0], stops[3 - k][1], stops[3 - k][2], 0.24, 0.95, Geo.Mode.METAL)
		g.sweep([bend[k], (bend[k] as Vector3).lerp(bend[k + 1], 0.5), bend[k + 1]], [0.029], 10)
	_can(g, Vector3(-0.185, 0.405, -0.42), Vector3(-0.212, 0.612, -0.9))
	q.steel.call()
	g.box(0.008, 0.016, 0.16, -0.16, 0.62, -0.66, 0.9)
	# --- chain, its guard, the hugger
	g.paint(0.32, 0.26, 0.14, 0.4, 0.9, Geo.Mode.METAL)
	for run: Array in [[Vector3(0.1, 0.5, -0.18), Vector3(0.1, 0.42, -0.68)], [Vector3(0.1, 0.36, -0.18), Vector3(0.1, 0.222, -0.68)]]:
		var n := 15
		for k in n:
			var p: Vector3 = (run[0] as Vector3).lerp(run[1], (k + 0.5) / n)
			g.box(0.016 if k % 2 else 0.01, 0.013, 0.03, p.x, p.y, p.z, atan2((run[0] as Vector3).y - (run[1] as Vector3).y, 0.5))
	q.carbon.call()
	g.box(0.05, 0.006, 0.34, 0.1, 0.515, -0.42, 0.16)
	g.ring(HUB_R, 0.352, 0.016, 5.4, 14, 5, -0.55, 1.0)
	# --- cockpit: top yoke, damper, clocks, cables, mirrors with real glass in them
	g.paint(0.06, 0.06, 0.066, 0.35, 0.8, Geo.Mode.METAL)
	g.box(0.27, 0.03, 0.08, 0, 0.99, 0.5)
	for s: float in [1.0, -1.0]: g.limb(Vector3(s * 0.1, 0.99, 0.5), Vector3(s * 0.1, 1.012, 0.494), 0.032, 0.032, 12)
	g.paint(GOLD[0], GOLD[1], GOLD[2], 0.25, 0.9, Geo.Mode.METAL)
	for s: float in [1.0, -1.0]: g.limb(Vector3(s * 0.1, 1.012, 0.494), Vector3(s * 0.1, 1.022, 0.49), 0.018, 0.016, 6)
	g.limb(Vector3(-0.1, 0.958, 0.42), Vector3(0.09, 0.958, 0.42), 0.011, 0.011, 8)
	q.plastic.call()
	g.box(0.18, 0.1, 0.03, 0, 1.045, 0.598, -0.5)
	g.paint(0.25, 0.75, 1.0, 0.2, 0.0, Geo.Mode.GLOW, 0.0, 0.8)
	g.box(0.15, 0.07, 0.004, 0, 1.053, 0.582, -0.5)
	g.paint(0.01, 0.012, 0.016, 0.3)
	g.box(0.07, 0.034, 0.005, -0.024, 1.053, 0.581, -0.5)
	for s: float in [1.0, -1.0]:
		q.plastic.call()
		g.sweep([Vector3(s * 0.17, 0.985, 0.72), Vector3(s * 0.26, 1.05, 0.72), Vector3(s * 0.318, 1.085, 0.7)], [0.011, 0.009, 0.009], 6)
		q.main.call()
		g.ball(Vector3(s * 0.338, 1.088, 0.698), 0.05, 1.15, 0.58, 0.5, 14, 8)
		g.paint(0.9, 0.92, 0.95, 0.02, 1.0, Geo.Mode.METAL).box(0.094, 0.044, 0.006, s * 0.338, 1.088, 0.675, 0.05)
		g.paint(0.014, -1, -1, 0.6)
		g.sweep([Vector3(s * 0.24, 0.972, 0.47), Vector3(s * 0.2, 1.0, 0.54), Vector3(s * 0.1, 0.985, 0.57), Vector3(s * 0.05, 0.9, 0.56)], [0.0055], 5)
	# --- headlights: slanted eyes with a brow of LEDs over each
	for s: float in [1.0, -1.0]:
		g.paint(0.01, 0.012, 0.015, 0.08, 0.2, Geo.Mode.GLASS).ball(Vector3(s * 0.082, 0.826, 0.985), 0.06, 1.1, 0.5, 0.62, 12, 6)
		g.paint(1.0, 0.95, 0.86, 0.2, 0.0, Geo.Mode.HEAD, 0.0, 1.0)
		g.ball(Vector3(s * 0.082, 0.822, 1.004), 0.034, 1.1, 0.6, 0.62, 10, 6)
		g.box(0.1, 0.008, 0.018, s * 0.1, 0.867, 0.97, 0, s * -0.52, s * 0.24)
	return g


# Silencer from `a` to `b`: flat-sided titanium, a band, a carbon cap with a dark hole in it.
static func _can(g: Geo, a: Vector3, b: Vector3) -> void:
	var f := Geo._frame(b - a)
	var prof := [[0.0, 0.032], [0.08, 0.052], [0.16, 0.063], [0.84, 0.069], [0.86, 0.072], [0.93, 0.07], [1.0, 0.052]]
	g.skin(18, prof.size() - 1, func(u: float, v: float) -> Vector3:
		var k: Array = prof[int(round(v * (prof.size() - 1)))]
		var th := u * TAU
		var r: float = k[1] * lerpf(1.0, 1.0 / maxf(0.87, cos(fposmod(th, TAU / 6.0) - TAU / 12.0) / cos(TAU / 12.0) * 0.98), 0.7)
		return a + (b - a) * float(k[0]) + (f.x * cos(th) * 0.84 + f.z * sin(th) * 1.08) * r, func(_u: float, v: float) -> void:
		if v > 0.66: g.paint(0.05, 0.052, 0.056, 0.3, 0.3, Geo.Mode.CARBON)
		elif v < 0.3: g.paint(0.5, 0.42, 0.62, 0.26, 0.95, Geo.Mode.METAL)
		else: g.paint(TI[0], TI[1], TI[2], 0.34, 0.95, Geo.Mode.METAL), true)
	g.paint(0.004, -1, -1, 0.95)
	g.limb(a.lerp(b, 0.992), a.lerp(b, 1.004), 0.043, 0.043, 14)
	g.paint(0.5, 0.48, 0.45, 0.3, 0.9, Geo.Mode.METAL)
	g.tube(a.lerp(b, 0.98), a.lerp(b, 1.012), [0.046, 0.047], 16)


# Everything that turns with the bars, in model space with the bars straight.
static func front() -> Geo:
	var g := Geo.new()
	for s: float in [1.0, -1.0]:
		g.paint(GOLD[0], GOLD[1], GOLD[2], 0.16, 0.95, Geo.Mode.METAL)
		g.limb(Vector3(s * 0.1, 0.63, 0.627), Vector3(s * 0.1, 0.99, 0.5), 0.03, 0.03, 12)
		g.paint(0.95, -1, -1, 0.12, 0.95, Geo.Mode.METAL)
		g.limb(Vector3(s * 0.1, 0.311, 0.74), Vector3(s * 0.1, 0.63, 0.627), 0.021, 0.021, 12)
		g.paint(GOLD[0], GOLD[1], GOLD[2], 0.32, 0.9, Geo.Mode.METAL)
		g.box(0.036, 0.1, 0.055, s * 0.112, 0.262, 0.652, 0.35)                                # radial caliper
		g.paint(0.03, -1, -1, 0.6)
		g.limb(Vector3(s * 0.112, 0.3, 0.64), Vector3(s * 0.12, 0.6, 0.6), 0.005, 0.005, 4)    # brake line
		g.limb(Vector3(s * 0.1, 0.975, 0.5), Vector3(s * 0.24, 0.9665, 0.447), 0.013, 0.013, 8)
		g.paint(0.014, -1, -1, 0.85, 0.0, Geo.Mode.PAD)
		g.tube(Vector3(s * 0.236, 0.9618, 0.4484), Vector3(s * 0.348, 0.9552, 0.4096), [0.0, 0.0195, 0.0185, 0.0185, 0.0195, 0.021, 0.0], 12)
		g.paint(0.8, -1, -1, 0.2, 0.95, Geo.Mode.METAL)
		g.limb(Vector3(s * 0.2, 0.968, 0.475), Vector3(s * 0.345, 0.956, 0.462), 0.006, 0.0045, 6)   # lever
	g.paint(0.04, -1, -1, 0.5, 0.3)
	g.box(0.25, 0.03, 0.07, 0, 0.72, 0.6, -0.34)                                               # lower clamp
	g.paint(1.0, 1.0, 1.0, 0.34, 0.35, Geo.Mode.PAINT, 1.0)
	g.ring(HUB_F, 0.345, 0.024, 3.0, 16, 6, -1.0, 0.62)                                        # mudguard
	return g


# Wheel about its hub, axle along X. `rear` is wider, with one disc and the sprocket.
static func wheel(rear: bool) -> Geo:
	var g := Geo.new()
	var big := 0.232 if rear else 0.243
	var small := 0.088 if rear else 0.068
	g.paint(0.016, -1, -1, 0.86, 0.0, Geo.Mode.TYRE)
	g.ring(Vector3.ZERO, big, small, 1.2 if rear else 1.15, 30, 9, 0.0, TAU, 1.0)
	g.paint(0.024, 0.025, 0.028, 0.34, 0.75, Geo.Mode.METAL)
	var w := 0.075 if rear else 0.055
	g.ring(Vector3.ZERO, 0.196, 0.024, w / 0.024, 28, 5)
	g.limb(Vector3(-w, 0, 0), Vector3(w, 0, 0), 0.05, 0.05, 14)
	for k in 5:                                             # five Y-spokes
		var a := k / 5.0 * TAU
		var o := Vector3(0, cos(a), sin(a))
		var q := Vector3(0, -sin(a), cos(a))
		g.limb(o * 0.03, o * 0.11, 0.021, 0.015, 6)
		g.limb(o * 0.1, o * 0.185 + q * 0.045, 0.014, 0.012, 6)
		g.limb(o * 0.1, o * 0.185 - q * 0.045, 0.014, 0.012, 6)
	var sides := [-1.0] if rear else [1.0, -1.0]
	for s: float in sides:
		var rr := 0.105 if rear else 0.13
		var x := s * (0.1 if rear else 0.085)
		g.paint(0.62, 0.63, 0.66, 0.26, 0.95, Geo.Mode.METAL)
		g.ring(Vector3(x, 0, 0), rr * 0.8, rr * 0.2, 0.18, 24, 4)
		g.paint(0.03, -1, -1, 0.5, 0.4)
		g.disc(rr * 0.52, 0.012, x, 0, 0, 16)
		for k in 10:                                        # cross-drilling
			var a := k / 10.0 * TAU
			g.disc(rr * 0.045, 0.0125, x, cos(a) * rr * 0.79, sin(a) * rr * 0.79, 5)
	if rear:
		g.paint(0.3, 0.26, 0.16, 0.4, 0.9, Geo.Mode.METAL)
		g.disc(0.1, 0.01, 0.1, 0, 0, 24)
		for k in 18: g.box(0.01, 0.012, 0.012, 0.1, cos(k / 18.0 * TAU) * 0.105, sin(k / 18.0 * TAU) * 0.105, -k / 18.0 * TAU)
	g.paint(1, 1, 1, 0.3, 0.1, Geo.Mode.PAINT, 1.0)
	for s: float in [1.0, -1.0]: g.ring(Vector3(s * w * 0.99, 0, 0), 0.204, 0.004, 0.6, 24, 3)
	g.paint(0.7, -1, -1, 0.3, 0.9, Geo.Mode.METAL)
	g.limb(Vector3(0.02, -0.18, 0), Vector3(0.03, -0.15, 0.0), 0.005, 0.004, 5)                # valve
	return g


static func screen() -> Geo:
	var g := Geo.new()
	g.hull([
		[0.91, [0, 0.972], [0.05, 0.969], [0.1, 0.952], [0.13, 0.925]],
		[0.78, [0, 1.072], [0.07, 1.062], [0.135, 1.02], [0.172, 0.962]],
		[0.66, [0, 1.152], [0.08, 1.136], [0.15, 1.08], [0.197, 0.985]],
		[0.57, [0, 1.196], [0.085, 1.18], [0.155, 1.12], [0.206, 1.0]],
	], [func() -> void: g.paint(0.02, 0.025, 0.032, 0.05, 0.25, Geo.Mode.GLASS)], [], 3)
	g.paint(0.03, -1, -1, 0.5)
	for s: float in [1.0, -1.0]: for k in 3: g.disc(0.007, 0.01, s * (0.166 + k * 0.014), 0.955 + k * 0.012, 0.8 - k * 0.09, 6)
	return g


# Bike and rider as one light mesh, for anyone far enough away that a wheel is a few pixels.
static func far() -> Geo:
	var g := Geo.new()
	g.paint(1, 1, 1, 0.4, 0.3, Geo.Mode.PAINT, 1.0)
	g.profile([[1.0, 0.85], [0.64, 1.03], [0.1, 1.05], [-0.18, 0.88], [-0.6, 0.86], [-1.12, 1.02], [-1.0, 0.86], [-0.2, 0.62], [0.5, 0.55]], 0.34, 0.02, false, Callable(), 0.7, 1)
	g.paint(0.03, -1, -1, 0.8)
	g.disc(R_F, 0.13, 0, R_F, 0.74, 12)
	g.disc(R_R, 0.17, 0, R_R, -0.68, 12)
	g.box(0.28, 0.5, 0.6, 0, 0.45, 0.02)
	g.paint(0.05, -1, -1, 0.6)
	for s: float in [1.0, -1.0]:
		g.limb(Vector3(s * 0.11, 0.93, -0.36), Vector3(s * 0.26, 0.78, 0.02), 0.1, 0.08, 6)
		g.limb(Vector3(s * 0.26, 0.78, 0.02), Vector3(s * 0.22, 0.46, -0.36), 0.08, 0.06, 6)
	g.paint(0.9, 0.9, 0.9, 0.55, 0.05, Geo.Mode.PLAIN, 0.6)
	g.tube(Vector3(0, 0.86, -0.4), Vector3(0, 1.38, 0.04), [0.13, 0.17, 0.2, 0.18, 0.08], 8, true)
	for s: float in [1.0, -1.0]:
		g.limb(Vector3(s * 0.2, 1.3, 0.0), Vector3(s * 0.36, 1.08, 0.18), 0.075, 0.06, 6)
		g.limb(Vector3(s * 0.36, 1.08, 0.18), Vector3(s * 0.29, 0.97, 0.42), 0.055, 0.045, 6)
	g.paint(0.55, 0.55, 0.57, 0.3, 0.1, Geo.Mode.PAINT)
	g.ball(Vector3(0, 1.53, 0.17), 0.14, 1, 1.03, 1.18, 8, 6)
	g.paint(1.0, 0.03, 0.015, 0.3, 0.0, Geo.Mode.TAIL, 0.0, 1.0)
	g.box(0.13, 0.03, 0.03, 0, 0.985, -1.115)
	g.paint(1.0, 0.95, 0.86, 0.2, 0.0, Geo.Mode.HEAD, 0.0, 1.0)
	g.box(0.2, 0.05, 0.03, 0, 0.8, 0.99)
	return g
