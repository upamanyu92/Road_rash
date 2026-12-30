# The chain as a rope of 24 links: Verlet integration on a fixed 120 Hz step, pinned to the fist, bouncing off its owner, the
# rider being hit and the road. Every array is allocated once. Links are drawn as one MultiMesh for all chains.
class_name ChainRig
extends Node3D

const N := 24                         # links
const P := N + 1                      # points
const PITCH := 0.036                  # metres between link centres: 24 of them reach 0.86 m
const STEP := 1.0 / 120.0
const MAX_STEPS := 6                  # a long frame slows the chain down rather than exploding it


# One simulated chain. Positions are in the owner's bike space, so 60 m/s of road speed never enters the numbers; the
# bike's own acceleration comes back in as an inertial force.
class Rope:
	extends RefCounted
	var p := PackedVector3Array()
	var q := PackedVector3Array()      # previous positions
	var acc := 0.0                     # time not simulated yet
	var fresh := true
	var hand := Vector3.ZERO
	var frame := Transform3D.IDENTITY
	var vel := Vector3.ZERO            # bike velocity in the world last frame, for the inertial force
	var ang := Vector3.ZERO

	func _init() -> void:
		p.resize(P)
		q.resize(P)


var iters := 8
var max_chains := 1
var ropes := {}                       # Cast.Rig -> Rope
var mm := MultiMesh.new()

var _sph := PackedVector3Array()      # collision spheres, bike space: centre list ...
var _rad := PackedFloat32Array()      # ... and radii
var _ns := 0


func setup(tier: Dictionary, solid: Material) -> void:
	iters = tier.chain_iters
	max_chains = tier.chains
	_sph.resize(24)
	_rad.resize(24)
	mm.transform_format = MultiMesh.TRANSFORM_3D
	Mats.whiten(mm)
	mm.use_custom_data = true
	mm.mesh = RiderMesh.link(PITCH).mesh(solid)
	mm.custom_aabb = Cast.FAR
	mm.instance_count = N * max_chains
	Mats.fill_white(mm)
	mm.visible_instance_count = 0
	for i in mm.instance_count: mm.set_instance_custom_data(i, Color(1, 1, 1, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if tier.shadow > 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# Chooses who gets a live chain: the player first, then the nearest armed riders, as many as the tier allows.
func pick(cast: Cast) -> void:
	var want: Array[Cast.Rig] = []
	for g in cast.near:
		if g.b.weapon == "chain" and g.on_bike: want.append(g)
	if want.size() > max_chains:
		want.sort_custom(func(a: Cast.Rig, b: Cast.Rig) -> bool: return (a == cast.me) if (a == cast.me) != (b == cast.me) else a.dist < b.dist)
		want.resize(max_chains)
	for g: Cast.Rig in ropes.keys(): if g not in want: ropes.erase(g)
	for g in want: if not ropes.has(g): ropes[g] = Rope.new()
	cast.live_chains = ropes


func update(dt: float, cast: Cast) -> void:
	var c := 0
	for g: Cast.Rig in ropes:
		var r: Rope = ropes[g]
		_advance(r, g, dt, cast)
		for i in N:
			var a := r.p[i]
			var b := r.p[i + 1]
			var y := a - b
			var l := y.length()
			y = y / l if l > 1e-6 else Vector3.UP
			# neighbouring links are turned a quarter round each other
			var x := y.cross(Vector3(0.3, 0.1, 1.0))
			x = x.normalized() if x.length_squared() > 1e-6 else Vector3.RIGHT
			var z := x.cross(y)
			if i & 1:
				var t := x
				x = z
				z = -t
			mm.set_instance_transform(c, r.frame * Transform3D(Basis(x, y, z), (a + b) * 0.5))
			c += 1
	mm.visible_instance_count = c


# Lay the chain out hanging from the fist.
func _hang(r: Rope) -> void:
	for i in P:
		r.p[i] = r.hand + Vector3(0, -PITCH * i, 0)
		r.q[i] = r.p[i]
	r.fresh = false
	r.acc = 0.0


# What the chain can touch, as spheres in the owner's bike space: his own leg, hip, chest, tank and front wheel, and the
# upper body of whoever is close enough to be hit.
func _bodies(g: Cast.Rig, cast: Cast, inv: Transform3D) -> void:
	_ns = 0
	var ps := g.pose.p
	for k: int in [Pose.THIGH_R, Pose.SHIN_R, Pose.THIGH_L]:
		var t := ps[k]
		_add(t * Vector3(0, 0.12, 0), 0.088)
		_add(t * Vector3(0, 0.32, 0), 0.075)
	_add(ps[Pose.TORSO] * Vector3(0, 0.1, 0), 0.16)
	_add(ps[Pose.TORSO] * Vector3(0, 0.36, 0), 0.17)
	_add(ps[Pose.HELMET].origin, 0.15)
	_add(Vector3(0, 0.86, 0.12), 0.17)
	_add(Vector3(0, 0.72, 0.42), 0.2)
	var best: Cast.Rig = null
	var bd := 2.6
	for o in cast.near:
		if o == g or not o.on_bike: continue
		var d := o.root.origin.distance_to(g.root.origin)
		if d < bd:
			bd = d
			best = o
	if best != null:
		var t := inv * best.rider
		_add(t * (best.pose.p[Pose.TORSO] * Vector3(0, 0.12, 0)), 0.17)
		_add(t * (best.pose.p[Pose.TORSO] * Vector3(0, 0.4, 0)), 0.19)
		_add(t * best.pose.p[Pose.HELMET].origin, 0.16)
		_add(t * (best.pose.p[Pose.UARM_L] * Vector3(0, 0.14, 0)), 0.075)
		_add(t * (best.pose.p[Pose.UARM_R] * Vector3(0, 0.14, 0)), 0.075)


func _add(c: Vector3, r: float) -> void:
	if _ns >= _rad.size(): return
	_sph[_ns] = c
	_rad[_ns] = r + 0.012
	_ns += 1


func _advance(r: Rope, g: Cast.Rig, dt: float, cast: Cast) -> void:
	var was := r.frame
	r.frame = g.tilt
	var inv := g.tilt.affine_inverse()
	var hand0 := r.hand
	r.hand = g.pose.hand_pos[0 if g.swing > 0.0 else 1]
	if r.fresh or r.hand.distance_to(hand0) > 1.2:
		_hang(r)
		r.vel = g.tilt.basis.z * g.b.v
		return
	if dt <= 0.0: return
	_bodies(g, cast, inv)
	# gravity and the bike's acceleration, seen from the saddle; and what the frame's own turning does to resting links
	var vel := g.tilt.basis.z * g.b.v + g.tilt.basis.x * (-g.b.vx)
	var a := inv.basis * (Vector3(0, -9.81, 0) - ((vel - r.vel) / dt).limit_length(30.0))
	a.z -= minf(g.b.v * g.b.v * 0.0028, 11.0)          # wind
	r.vel = vel
	var turn := inv.basis * was.basis                    # last frame's axes in this frame's
	if not turn.is_equal_approx(Basis.IDENTITY):
		for i in P: r.q[i] = r.p[i] - turn * (r.p[i] - r.q[i])
	# the ground in bike space
	var up := inv.basis * Vector3(0, 1, 0)
	var gd := up.dot(inv * (g.root.origin + Vector3(0, 0.012, 0)))
	r.acc = minf(r.acc + dt, STEP * MAX_STEPS)
	var steps := int(r.acc / STEP)
	r.acc -= steps * STEP
	for s in steps: _tick(r, hand0.lerp(r.hand, (s + 1.0) / steps), a, up, gd)
	r.p[0] = r.hand


func _tick(r: Rope, hand: Vector3, a: Vector3, up: Vector3, gd: float) -> void:
	var p := r.p
	var q := r.q
	var g := a * (STEP * STEP)
	for i in range(1, P):
		var c := p[i]
		p[i] = c + (c - q[i]) * 0.992 + g
		q[i] = c
	p[0] = hand
	q[0] = hand
	for k in iters:
		var last := k == iters - 1
		# links keep their length; walking down from the hand converges fastest, and the last pass is exact
		var prev := hand
		for i in range(1, P):
			var c := p[i]
			var d := c - prev
			var l := d.length()
			if l > 1e-6:
				d *= (l - PITCH) / l
				if i == 1 or last: c -= d
				else:
					p[i - 1] = prev + d * 0.5
					c -= d * 0.5
			p[i] = c
			prev = c
		if last: break
		if k & 1 and k != iters - 2: continue
		for i in range(1, P):
			var c := p[i]
			var hit := false
			for s in _ns:
				var d := c - _sph[s]
				var l2 := d.length_squared()
				var rr := _rad[s]
				if l2 < rr * rr and l2 > 1e-8:
					c = _sph[s] + d * (rr / sqrt(l2))
					hit = true
			var h := up.dot(c) - gd
			if h < 0.0:
				c -= up * h
				hit = true
			if hit:
				p[i] = c
				q[i] = q[i].lerp(c, 0.25)          # friction
	r.p = p
	r.q = q


# Longest stretch of any link beyond its length, for the tests.
static func stretch(r: Rope) -> float:
	var m := 0.0
	for i in N: m = maxf(m, absf(r.p[i].distance_to(r.p[i + 1]) - PITCH))
	return m
