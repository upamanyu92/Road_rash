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


static func _sm(a: float, b: float, x: float) -> float: return U.sstep(a, b, x)


static func body() -> Geo:
	var g := Geo.new()
	# --- painted bodywork
	g.paint(1.0, 1.0, 1.0, 0.34, 0.35, Geo.Mode.PAINT, 1.0)
	g.profile([[1.03, 0.85], [0.9, 0.97], [0.64, 1.03], [0.44, 0.98], [0.26, 0.87], [0.1, 0.78], [-0.02, 0.6], [0.1, 0.52], [0.38, 0.56], [0.56, 0.62], [0.74, 0.68], [0.9, 0.72]],
		0.4, 0.045, true, func(z: float, _y: float) -> float: return 1.0 - 0.58 * _sm(0.5, 1.03, z))
	g.profile([[0.44, 0.95], [0.3, 1.045], [0.1, 1.065], [-0.08, 1.015], [-0.19, 0.9], [-0.17, 0.8], [0.08, 0.79], [0.3, 0.86]],
		0.37, 0.06, true, func(z: float, y: float) -> float: return lerpf(0.68, 1.0, _sm(-0.19, 0.12, z)) * (1.0 - 0.15 * exp(-((z + 0.02) * (z + 0.02)) / 0.012) * (1.0 - _sm(0.82, 0.96, y))))
	g.profile([[-0.15, 0.8], [-0.52, 0.795], [-0.6, 0.86], [-0.84, 0.955], [-1.13, 1.035], [-1.07, 0.93], [-0.8, 0.8], [-0.5, 0.7], [-0.17, 0.66]],
		0.25, 0.03, false, func(z: float, _y: float) -> float: return lerpf(1.0, 0.42, _sm(-0.7, -1.13, z)))
	for s: float in [1.0, -1.0]:
		g.ball(Vector3(s * 0.315, 1.085, 0.69), 0.045, 0.9, 0.62, 0.35, 10, 6)                # mirror caps
		g.box(0.085, 0.006, 0.12, s * 0.225, 0.8, 0.66, 0.12, 0, s * -0.38)                   # winglets
		g.box(0.006, 0.05, 0.12, s * 0.264, 0.8, 0.66, 0.12, 0, 0)
	# belly pan and lower fairing in dark paint
	g.paint(0.07, 0.07, 0.075, 0.4, 0.3, Geo.Mode.PAINT)
	g.profile([[0.56, 0.63], [0.38, 0.57], [0.1, 0.53], [-0.02, 0.61], [-0.2, 0.46], [-0.3, 0.27], [0.0, 0.19], [0.34, 0.235], [0.44, 0.42]],
		0.33, 0.04, true, func(_z: float, y: float) -> float: return lerpf(0.78, 1.0, _sm(0.2, 0.5, y)))
	# --- seat, tail and plastics
	g.paint(0.02, -1, -1, 0.72, 0.0, Geo.Mode.LEATHER)
	g.profile([[-0.15, 0.885], [-0.5, 0.825], [-0.56, 0.8], [-0.15, 0.8]], 0.25, 0.02)
	g.profile([[-0.61, 0.875], [-0.84, 0.965], [-0.96, 0.995], [-0.94, 1.015], [-0.82, 0.985], [-0.6, 0.9]], 0.15, 0.015)
	for s: float in [1.0, -1.0]: g.box(0.016, 0.11, 0.2, s * 0.138, 0.9, -0.03)               # knee grips
	g.paint(0.035, -1, -1, 0.62, 0.1)
	g.box(0.29, 0.42, 0.5, 0, 0.5, 0.04)                                                       # engine block
	g.box(0.27, 0.035, 0.075, 0, 0.99, 0.5)                                                    # top clamp
	g.ring(HUB_R, 0.352, 0.02, 4.2, 12, 5, -0.3, 1.0)                                          # hugger
	g.limb(Vector3(0, 0.92, -0.98), Vector3(0, 0.76, -1.12), 0.02, 0.016, 6)
	g.box(0.17, 0.075, 0.05, 0, 1.035, 0.6, -0.5)                                              # clocks
	g.box(0.1, 0.012, 0.3, -0.2, 0.52, -0.6, 0.44)
	g.box(0.014, 0.05, 0.28, -0.262, 0.47, -0.58, 0, 0, 0.12)                                  # heat shield
	for s: float in [1.0, -1.0]:
		g.box(0.022, 0.05, 0.2, s * 0.125, 0.5, -0.02)
		g.limb(Vector3(s * 0.15, 1.0, 0.72), Vector3(s * 0.3, 1.08, 0.7), 0.01, 0.01, 5)
		for k in 3: g.disc(0.006, 0.006, s * (0.196 - k * 0.012), 0.86 - k * 0.09, 0.5 - k * 0.2, 6)     # panel screws
	g.box(0.3, 0.26, 0.035, 0, 0.5, 0.4, -0.35)                                                # radiator
	g.paint(0.8, 0.8, 0.78, 0.5)
	g.box(0.16, 0.105, 0.012, 0, 0.72, -1.135, -0.3)                                           # number plate
	g.paint(0.95, 0.42, 0.04, 0.3)
	for s: float in [1.0, -1.0]: g.box(0.05, 0.022, 0.03, s * 0.1, 0.915, -1.04)               # indicators
	# --- metal
	for k in 11:                                                                               # radiator core / cylinder fins
		var y := 0.34 + k * 0.03
		g.paint(ALU[0], ALU[1], ALU[2], 0.5, 0.95, Geo.Mode.METAL)
		g.box(0.3, 0.011, 0.075, 0, y, 0.42 - 0.343 * (y - 0.5) + 0.02)
	g.paint(0.62, 0.64, 0.68, 0.34, 0.95, Geo.Mode.METAL)
	for s: float in [1.0, -1.0]:
		g.limb(Vector3(s * 0.16, 0.9, 0.4), Vector3(s * 0.15, 0.46, -0.2), 0.042, 0.046, 8)    # frame spars
		g.limb(Vector3(s * 0.11, 0.45, -0.2), Vector3(s * 0.11, 0.32, -0.68), 0.036, 0.03, 8)  # swingarm
		g.disc(0.085, 0.02, s * 0.15, 0.42, 0.02, 16)
		g.disc(0.06, 0.02, s * 0.15, 0.5, -0.14, 14)
		g.box(0.012, 0.17, 0.11, s * 0.19, 0.47, -0.27)                                        # rear-set plate
		g.limb(Vector3(s * 0.17, 0.42, -0.3), Vector3(s * 0.285, 0.42, -0.3), 0.0135, 0.0135, 8)   # footpeg
		g.limb(Vector3(s * 0.196, 0.43, -0.3), Vector3(s * 0.21, 0.405, -0.16), 0.006, 0.006, 5)   # brake / gear lever
	g.paint(0.82, -1, -1, 0.16, 0.95, Geo.Mode.METAL)
	g.limb(Vector3(0, 1.058, 0.2), Vector3(0, 1.072, 0.2), 0.036, 0.034, 16)                   # filler cap
	g.paint(0.9, 0.12, 0.05, 0.4, 0.3, Geo.Mode.METAL)
	g.limb(Vector3(0, 0.72, -0.3), Vector3(0, 0.45, -0.22), 0.034, 0.034, 10)                  # rear spring
	# header pipe heat-blues towards the engine: bare titanium -> straw -> purple -> blue
	var stops := [TI, [0.82, 0.66, 0.34], [0.56, 0.32, 0.6], [0.2, 0.3, 0.74]]
	for k in 4:
		var a := Vector3(-0.17, 0.33, -0.34).lerp(Vector3(-0.13, 0.27, 0.1), k / 4.0)
		var b := Vector3(-0.17, 0.33, -0.34).lerp(Vector3(-0.13, 0.27, 0.1), (k + 1) / 4.0)
		g.paint(stops[k][0], stops[k][1], stops[k][2], 0.3, 0.95, Geo.Mode.METAL)
		g.tube(a, b, [0.032, 0.032], 10)
	g.paint(TI[0], TI[1], TI[2], 0.3, 0.95, Geo.Mode.METAL)
	g.tube(Vector3(-0.185, 0.36, -0.36), Vector3(-0.2, 0.585, -0.84), [0.04, 0.058, 0.062, 0.064, 0.064, 0.06], 16)
	g.paint(0.42, 0.48, 0.72, 0.3, 0.95, Geo.Mode.METAL)
	g.tube(Vector3(-0.2, 0.572, -0.815), Vector3(-0.2, 0.586, -0.842), [0.066, 0.066, 0.05], 16)
	g.paint(0.006, -1, -1, 0.9)
	g.limb(Vector3(-0.2, 0.58, -0.83), Vector3(-0.2, 0.583, -0.836), 0.049, 0.049, 14)
	# chain runs
	g.paint(0.2, 0.17, 0.1, 0.45, 0.9, Geo.Mode.METAL)
	g.limb(Vector3(0.1, 0.5, -0.18), Vector3(0.1, 0.42, -0.68), 0.008, 0.008, 5)
	g.limb(Vector3(0.1, 0.36, -0.18), Vector3(0.1, 0.22, -0.68), 0.008, 0.008, 5)
	# --- lights: twin LED eyes under a brow, a bar at the back, the clocks
	g.paint(1.0, 0.95, 0.86, 0.2, 0.0, Geo.Mode.HEAD, 0.0, 1.0)
	for s: float in [1.0, -1.0]:
		g.ball(Vector3(s * 0.075, 0.8, 0.965), 0.058, 1.25, 0.5, 0.5, 12, 6)
		g.box(0.09, 0.008, 0.02, s * 0.085, 0.852, 0.955, 0, s * -0.35, s * 0.18)
	g.paint(1.0, 0.03, 0.015, 0.3, 0.0, Geo.Mode.TAIL, 0.0, 1.0)
	g.box(0.13, 0.022, 0.03, 0, 0.985, -1.115)
	for s: float in [1.0, -1.0]: g.box(0.012, 0.05, 0.03, s * 0.062, 0.965, -1.1, 0, 0, s * 0.3)
	g.paint(0.25, 0.75, 1.0, 0.2, 0.0, Geo.Mode.DASH, 0.0, 1.0)
	g.box(0.12, 0.042, 0.004, 0, 1.043, 0.574, -0.5)
	return g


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
	g.ring(Vector3.ZERO, big, small, 1.2 if rear else 1.15, 36, 12, 0.0, TAU, 1.0)
	g.paint(0.024, 0.025, 0.028, 0.34, 0.75, Geo.Mode.METAL)
	var w := 0.075 if rear else 0.055
	g.ring(Vector3.ZERO, 0.196, 0.024, w / 0.024, 32, 6)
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
		g.ring(Vector3(x, 0, 0), rr * 0.8, rr * 0.2, 0.18, 32, 4)
		g.paint(0.03, -1, -1, 0.5, 0.4)
		g.disc(rr * 0.52, 0.012, x, 0, 0, 16)
		for k in 14:                                        # cross-drilling
			var a := k / 14.0 * TAU
			g.disc(rr * 0.045, 0.0125, x, cos(a) * rr * 0.79, sin(a) * rr * 0.79, 5)
	if rear:
		g.paint(0.3, 0.26, 0.16, 0.4, 0.9, Geo.Mode.METAL)
		g.disc(0.1, 0.01, 0.1, 0, 0, 24)
		for k in 18: g.box(0.01, 0.012, 0.012, 0.1, cos(k / 18.0 * TAU) * 0.105, sin(k / 18.0 * TAU) * 0.105, -k / 18.0 * TAU)
	g.paint(0.7, -1, -1, 0.3, 0.9, Geo.Mode.METAL)
	g.limb(Vector3(0.02, -0.18, 0), Vector3(0.03, -0.15, 0.0), 0.005, 0.004, 5)                # valve
	return g


static func screen() -> Geo:
	var g := Geo.new()
	g.paint(0.03, 0.036, 0.045, 0.06, 0.2, Geo.Mode.GLASS)
	g.profile([[0.9, 0.975], [0.74, 1.13], [0.58, 1.235], [0.5, 1.225], [0.56, 1.1], [0.62, 1.03]], 0.3, 0.012, true, func(_z: float, y: float) -> float: return lerpf(1.0, 0.55, _sm(1.0, 1.235, y)))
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
