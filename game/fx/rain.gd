class_name Rain
extends MultiMeshInstance3D

var mat: ShaderMaterial
var _now := 0.0
var _prev := Vector3.INF
var _vel := Vector3.ZERO


func setup(tier: Dictionary, night: bool) -> void:
	mat = Mats.make("rain", [], {"tint": Vector3(0.55, 0.62, 0.78) * (1.0 if night else 1.3)})
	mat.render_priority = 3
	var q := QuadMesh.new()
	q.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.custom_aabb = Cast.FAR
	mm.instance_count = tier.rain
	for i in mm.instance_count: mm.set_instance_transform(i, Transform3D.IDENTITY)
	multimesh = mm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func update(dt: float, cam: Vector3, amount: float) -> void:
	_now += dt
	if _prev != Vector3.INF and dt > 0.0: _vel = _vel.lerp(((cam - _prev) / dt).limit_length(100.0), 0.3)
	_prev = cam
	mat.set_shader_parameter("now", _now)
	mat.set_shader_parameter("cam_vel", _vel)
	mat.set_shader_parameter("tint", Vector3(0.55, 0.62, 0.78) * amount)
	multimesh.visible_instance_count = int(multimesh.instance_count * clampf(amount, 0.2, 1.0))
