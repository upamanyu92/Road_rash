# Solves where every part of a rider goes, each frame, from the state of the race. On the bike the hands are pinned to the
# grips (which turn with the bars) and the feet to the pegs; the body tucks, hangs off and swings between them and two-bone IK
# finds the elbows and knees. Everything is in bike space (or, once thrown, in the rider's own space, feet at y = 0).
class_name Pose
extends RefCounted

enum { TORSO, HELMET, VISOR, UARM_L, UARM_R, FARM_L, FARM_R, HAND_L, HAND_R, THIGH_L, THIGH_R, SHIN_L, SHIN_R, BOOT_L, BOOT_R, PATCH, WEAPON, COUNT }

const HIP := Vector3(0, 0.965, -0.33)
const WRIST := Vector3(0, 0.018, -0.06)              # in the hand's space
const SOLE := Vector3(0, -0.086, 0.055)              # the point of the boot that rests on the peg, in the boot's space
const PEG_TOP := Vector3(0, 0.0135, 0)
const HAND_PUNCH := Vector3(0.82, 1.27, 0.12)
const HAND_RAISE := Vector3(0.46, 1.68, -0.06)

var p: Array[Transform3D] = []
var hand_pos := [Vector3.ZERO, Vector3.ZERO]         # grip centre of each fist after IK, left then right
var err_hand := 0.0                                  # how far each contact ended up from its target, for the tests
var err_foot := 0.0


func _init() -> void:
	p.resize(COUNT)
	p.fill(Transform3D.IDENTITY)


# Bars turned by `steer` (positive = right): the transform of the whole front end in bike space.
static func front_xf(steer: float) -> Transform3D:
	var b := Basis(BikeMesh.FORK_AXIS, -steer)
	return Transform3D(b, BikeMesh.HEAD_PIVOT - b * BikeMesh.HEAD_PIVOT)


# Fist on the left (s = 1) or right grip, bars straight. X follows the bar.
static func _grip_basis(s: float) -> Basis:
	var x := Vector3(0.943, -0.0556 * s, -0.327 * s).normalized()
	var z := (Vector3(0, 0.32, 1) - x * x.dot(Vector3(0, 0.32, 1))).normalized()
	return Basis(x, z.cross(x), z)


# Joint between two bones reaching from a to c, bent towards `pole`.
static func _ik(a: Vector3, c: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var d := c - a
	var ln := clampf(d.length(), 0.02, (l1 + l2) * 0.9995)
	var n := d.normalized()
	var k := (l1 * l1 - l2 * l2 + ln * ln) / (2.0 * ln)
	return a + n * k + (pole - n * pole.dot(n)).normalized() * sqrt(maxf(0.0, l1 * l1 - k * k))


# Bone from a to b with its front (+Z) turned towards f.
static func _bone(a: Vector3, b: Vector3, f: Vector3) -> Transform3D:
	var y := (b - a).normalized()
	var z := (f - y * y.dot(f)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), a)


func _arm(i: int, s: float, sh: Vector3, hand: Transform3D, pole: Vector3) -> void:
	var w := hand * WRIST
	var reach := RiderMesh.UPPER_ARM + RiderMesh.FOREARM
	var d := w - sh
	if d.length() > reach * 0.999:                 # out of reach: the arm goes straight and the fist stops where it ends
		var w2 := sh + d.normalized() * reach * 0.999
		hand.origin += w2 - w
		w = w2
	var el := _ik(sh, w, RiderMesh.UPPER_ARM, RiderMesh.FOREARM, pole)
	var out := el - (sh + w) * 0.5
	p[UARM_L + i] = _bone(sh, el, -out)
	p[FARM_L + i] = _bone(el, w, -out)
	p[HAND_L + i] = hand
	hand_pos[i] = hand.origin


func _leg(i: int, s: float, hip: Vector3, boot: Transform3D, pole: Vector3) -> void:
	var an := boot.origin
	var d := an - hip
	var reach := RiderMesh.THIGH + RiderMesh.SHIN
	if d.length() > reach * 0.999:
		an = hip + d.normalized() * reach * 0.999
		boot.origin = an
	var kn := _ik(hip, an, RiderMesh.THIGH, RiderMesh.SHIN, pole)
	var out := kn - (hip + an) * 0.5
	p[THIGH_L + i] = _bone(hip, kn, out)
	p[SHIN_L + i] = _bone(kn, an, out)
	p[BOOT_L + i] = boot


# On the bike. tuck 0..1; punch / raise / kick are the swing weights and `atk` the side it goes to (+1 = the rider's left);
# `head` is the helmet's rotation; bw, bh the rider's build.
func ride(steer: float, lean: float, sway: float, surge: float, tuck: float, punch: float, raise: float, kick: float, atk: float, head: Vector3, weapon: String, bw: float, bh: float) -> void:
	var fx := front_xf(steer)
	var blow := (punch * 0.1 + raise * 0.04 - kick * 0.05) * atk              # the torso leans into a blow and away from a kick
	var hip := HIP + Vector3(-lean * 0.13, sway, surge - tuck * 0.03)          # hang off the inside
	var roll := lean * 0.17 - blow * 1.6
	var fwd := lerpf(0.82, 1.05, tuck) + clampf(surge * 0.6, -0.03, 0.05)
	var sp := Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, fwd)
	p[TORSO] = Transform3D(sp.scaled_local(Vector3(bw, bh, lerpf(1.0, bw, 0.6))), hip)
	var chest := hip + sp.y * RiderMesh.SPINE * bh
	var neck := chest + sp.y * 0.14 - sp.z * 0.02
	var hc := neck + Vector3(-roll * 0.05 + blow * 0.2, 0.13, 0.09)
	var hb := Basis.from_euler(Vector3(head.x, head.y, head.z), EULER_ORDER_XYZ)
	p[HELMET] = Transform3D(hb, hc)
	p[VISOR] = p[HELMET]
	p[PATCH] = Transform3D(Basis(-sp.x, sp.y, -sp.z), hip + sp.y * 0.275 * bh - sp.z * (0.158 * lerpf(1.0, bw, 0.6)))
	err_hand = 0.0
	err_foot = 0.0
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var mine := atk == s and (punch > 0.0 or raise > 0.0)
		var sh := chest + sp.x * (s * 0.196 * bw) - sp.y * 0.016 + sp.z * 0.004 + (Vector3(0, 0.03, 0) * raise if mine else Vector3.ZERO)
		var grip := fx * Transform3D(_grip_basis(s), Vector3(BikeMesh.GRIP.x * s, BikeMesh.GRIP.y, BikeMesh.GRIP.z))
		var hand := grip
		var pole := Vector3(s * 0.85, -0.5, -0.25)
		if mine:
			var t := punch + raise
			hand.origin = grip.origin + (Vector3(HAND_PUNCH.x * s, HAND_PUNCH.y, HAND_PUNCH.z) - grip.origin) * punch + (Vector3(HAND_RAISE.x * s, HAND_RAISE.y, HAND_RAISE.z) - grip.origin) * raise
			var fd := (hand.origin - sh).normalized()
			var up := Vector3.UP if absf(fd.y) < 0.9 else Vector3(-s, 0, 0)
			var x := up.cross(fd).normalized()
			hand.basis = Basis(grip.basis.get_rotation_quaternion().slerp(Basis(x, fd.cross(x), fd).get_rotation_quaternion(), clampf(t, 0.0, 1.0)))
			pole = pole.lerp(Vector3(s * 0.2, -0.6, -0.7), clampf(t, 0.0, 1.0))
		_arm(i, s, sh, hand, pole)
		if not mine: err_hand = maxf(err_hand, (hand_pos[i] - grip.origin).length())
		# feet: the sole sits on the peg, toes a little down and out
		var bb := Basis(Vector3.UP, s * 0.1) * Basis(Vector3.RIGHT, 0.2)
		var peg := Vector3(BikeMesh.PEG.x * s, BikeMesh.PEG.y, BikeMesh.PEG.z) + PEG_TOP
		var boot := Transform3D(bb, peg - bb * SOLE)
		var lp := Vector3(s * (0.42 + maxf(0.0, -lean * s) * 0.7), 0.35, 1.0)      # knee out towards the inside of the bend
		if kick > 0.0 and atk == s:
			var kb := Basis(Vector3(0.0, 0.25, 0.97), Vector3(-s, 0.0, 0.0), Vector3(0, 1, 0)).orthonormalized()
			kb = Basis(Vector3.FORWARD * s, Vector3.UP, Vector3(s, 0.0, 0.0))
			boot = Transform3D(Basis(bb.get_rotation_quaternion().slerp(kb.get_rotation_quaternion(), kick)), boot.origin.lerp(Vector3(s * 0.86, 0.68, 0.0), kick))
			lp = lp.lerp(Vector3(0, 1, 0.25), kick)
		var hs := hip + Vector3(s * 0.1 * bw, -0.012, 0.02)
		_leg(i, s, hs, boot, lp)
		if not (kick > 0.0 and atk == s): err_foot = maxf(err_foot, (p[BOOT_L + i] * SOLE - peg).length())
	_weapon(weapon, atk, punch, raise)


# The held weapon follows the fist: along the bars at rest, up and back in the wind-up, out across in the swing.
func _weapon(kind: String, atk: float, punch: float, raise: float) -> void:
	if kind == "": return
	var hk := atk if atk != 0.0 and punch + raise > 0.0 else -1.0
	var rest := 1.0 - punch - raise
	var d := Vector3(hk * (0.22 * rest + 0.2 * raise + 0.96 * punch), 0.5 * rest + 0.95 * raise + 0.03 * punch, 0.84 * rest - 0.3 * raise + 0.28 * punch).normalized()
	var x := d.cross(Vector3(0, 0, 1) if absf(d.z) < 0.9 else Vector3.UP).normalized()
	p[WEAPON] = Transform3D(Basis(x, d, x.cross(d)), hand_pos[0 if hk > 0.0 else 1])


# Off the bike: running back (`run`, with its phase) or flat out (`flat`); the leftover weight is the mounting crouch.
func ground(run: float, phase: float, flat: float, bw: float, bh: float) -> void:
	var a := (0.5 + 0.5 * sin(phase)) * run
	var b := run - a
	var up := maxf(run, flat)
	var hip := Vector3(0, 0.965, -0.33).lerp(Vector3(0, 0.95, 0), up)
	var fwd := lerpf(0.82, 0.12 * run + 0.03 * flat, up)
	var sp := Basis(Vector3.RIGHT, fwd)
	p[TORSO] = Transform3D(sp.scaled_local(Vector3(bw, bh, lerpf(1.0, bw, 0.6))), hip)
	var chest := hip + sp.y * RiderMesh.SPINE * bh
	var neck := chest + sp.y * 0.14 - sp.z * 0.02
	p[HELMET] = Transform3D(Basis(Vector3.RIGHT, 0.16 * (1.0 - up)), neck + Vector3(0, 0.13, 0.09).lerp(Vector3(0, 0.145, 0.03), up))
	p[VISOR] = p[HELMET]
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var sh := chest + sp.x * (s * 0.196 * bw) - sp.y * 0.016
		var fa := a if s > 0.0 else b             # weight of "this leg forward"
		var fb := b if s > 0.0 else a
		var rest := 1.0 - minf(1.0, run + flat)
		var hand := Vector3(s * 0.27, 1.1, -0.2) * fa + Vector3(s * 0.27, 1.1, 0.3) * fb + Vector3(s * 0.62, 1.62 if s > 0.0 else 1.28, 0.12) * flat + Vector3(s * 0.29, 0.96, 0.43) * rest
		var fd := (hand - sh).normalized()
		var x := Vector3.UP.cross(fd)
		x = x.normalized() if x.length() > 0.05 else Vector3(1, 0, 0)
		_arm(i, s, sh, Transform3D(Basis(x, fd.cross(x), fd), hand), Vector3(s * 0.3, -0.2, -1))
		var an := Vector3(s * 0.11, 0.13, 0.22) * fa + Vector3(s * 0.11, 0.32, -0.42) * fb + Vector3(s * (0.3 if s > 0.0 else 0.2), 0.12, 0.1 if s > 0.0 else -0.06) * flat + Vector3(s * 0.25, 0.52, -0.355) * rest
		var pitch := 0.1 * fa + 0.75 * fb + 0.3 * flat + 0.2 * rest
		_leg(i, s, hip + Vector3(s * 0.1 * bw, -0.012, 0.0), Transform3D(Basis(Vector3.RIGHT, pitch), an), Vector3(s * 0.12, 0.1, 1))
