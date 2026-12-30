# Dust, smoke, spray, sparks and flashes.
class_name Puffs
extends Node3D


class Pool:
	extends RefCounted
	var mm := MultiMesh.new()
	var mat: ShaderMaterial
	var at := 0
	var cap := 0

	func _init(owner: Node3D, n: int, glow: bool) -> void:
		cap = n
		mat = ShaderMaterial.new()
		var sh := Shader.new()
		var src: String = (load("res://shaders/puff.gdshader") as Shader).code
		sh.code = Mats.port(src.replace("BLEND", "blend_add" if glow else "blend_mix").replace("shader_type spatial;", "shader_type spatial;\n" + ("#define STREAK\n#define FADE (1.0 - f)" if glow else "#define FADE (min(1.0, f * 8.0) * (1.0 - f) * (1.0 - f))")))
		mat.shader = sh
		mat.render_priority = 2 if glow else 1
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		q.material = mat
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = q
		mm.custom_aabb = Cast.FAR
		mm.instance_count = n
		clear()
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		owner.add_child(mi)

	func clear() -> void:
		for i in cap: mm.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3(0, 0, -99), Vector3(0.01, 0, 0)), Vector3.ZERO))

	func emit(p: Vector3, v: Vector3, now: float, life: float, s0: float, s1: float, c: Color, grav: float, drag: float) -> void:
		mm.set_instance_transform(at, Transform3D(Basis(v, Vector3(grav, drag, now), Vector3(life, s0, s1)), p))
		mm.set_instance_color(at, c)
		at = (at + 1) % cap


var soft: Pool
var glow: Pool
var now := 0.0
var dust: Color
var k := 1.0                    # unlit smoke is darker at night


func setup(def: Dictionary, tier: Dictionary) -> void:
	soft = Pool.new(self, tier.particles, false)
	glow = Pool.new(self, tier.particles, true)
	var gain: float = def.exposure / 0.6
	dust = U.lin(def.dust)
	k = (0.22 if def.night else 1.0) * gain * 1.1


func update(dt: float) -> void:
	now += dt
	soft.mat.set_shader_parameter("now", now)
	glow.mat.set_shader_parameter("now", now)


func clear() -> void:
	soft.clear()
	glow.clear()


static func _j(a: float) -> float: return (randf() - 0.5) * a


func dust_puff(p: Vector3, v: Vector3, amt := 1.0) -> void:
	var q := k * (0.75 + randf() * 0.4)
	soft.emit(p + Vector3(_j(0.5), 0.15, _j(0.5)), Vector3(v.x * 0.25 + _j(2), 1.0 + randf() * 1.8, v.z * 0.25 + _j(2)), now, 0.9 + randf() * 0.7, 0.5, 3.2 + randf() * 2.0, Color(dust.r * q, dust.g * q, dust.b * q, 0.5 * amt), -0.4, 1.4)


func smoke(p: Vector3, v: Vector3, g := 0.75, a := 0.35) -> void:
	var q := k * g
	soft.emit(p + Vector3(0, 0.1, 0), Vector3(v.x * 0.3 + _j(1), 0.8 + randf(), v.z * 0.3 + _j(1)), now, 0.8 + randf() * 0.5, 0.35, 2.4, Color(q, q, q, a), -0.6, 1.2)


func spray(p: Vector3, v: Vector3) -> void:
	var q := k * 1.3
	soft.emit(p + Vector3(_j(0.4), 0.1, 0), Vector3(v.x * 0.45 + _j(1.5), 1.2 + randf() * 2.0, v.z * 0.45 + _j(1.5)), now, 0.5 + randf() * 0.4, 0.3, 2.6, Color(q * 0.8, q * 0.86, q, 0.16), 2.0, 1.6)


func sparks(p: Vector3, v: Vector3, n := 12, spread := 6.0) -> void:
	for i in n:
		var h := 1.3 + randf() * 1.6
		glow.emit(p, v + Vector3(_j(spread), randf() * spread * 0.6, _j(spread)), now, 0.25 + randf() * 0.55, 0.07, 0.025, Color(h, h * (0.35 + randf() * 0.3), h * 0.08, 1), 14.0, 0.6)


func flash(p: Vector3, size := 1.6) -> void: glow.emit(p, Vector3.ZERO, now, 0.11, size, size * 0.3, Color(1.6, 1.4, 1.1, 0.9), 0, 0)


func flame(p: Vector3, v: Vector3) -> void:
	glow.emit(p, v + Vector3(_j(1), _j(1), _j(1)), now, 0.1 + randf() * 0.1, 0.36, 0.06, Color(0.4, 0.75, 1.9, 0.9), 0, 0)
	glow.emit(p, v, now, 0.07, 0.26, 0.1, Color(1.8, 0.9, 0.2, 0.8), 0, 0)


func debris(p: Vector3) -> void:
	for i in 7: soft.emit(p + Vector3(0, 0.3, 0), Vector3(_j(8), 2.0 + randf() * 5.0, _j(8)), now, 0.8 + randf() * 0.6, 0.14, 0.1, Color(0.02, 0.02, 0.02, 1), 16.0, 0.2)
