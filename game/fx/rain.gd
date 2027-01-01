# Falling rain and its splashes on the road.
class_name Rain
extends MultiMeshInstance3D

const SKY := Vector3(0.55, 0.62, 0.78)

var mat: ShaderMaterial
var splash: MultiMeshInstance3D
var _now := 0.0
var _prev := Vector3.INF
var _vel := Vector3.ZERO
var _night := false
var _T := TrackSample.new()


func setup(tier: Dictionary, def: Dictionary, gain: float) -> void:
	_night = def.night
	var q := QuadMesh.new()
	mat = Mats.make("rain")
	mat.render_priority = 3
	q.material = mat
	_fill(self, q, tier.rain)
	var lamp := Vector3(1.0, 0.6, 0.28) * gain if def.city and def.night else Vector3.ZERO
	mat.set_shader_parameter("lamp_col", lamp if _night else Vector3.ZERO)
	if tier.splash > 0:
		splash = MultiMeshInstance3D.new()
		var sq := QuadMesh.new()
		sq.material = Mats.make("splash", [], {"lamp_col": lamp * 0.5})
		sq.material.render_priority = 2
		_fill(splash, sq, tier.splash)
		add_child(splash)


static func _fill(mi: MultiMeshInstance3D, mesh: Mesh, n: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.custom_aabb = Cast.FAR
	mm.instance_count = n
	for i in n: mm.set_instance_transform(i, Transform3D.IDENTITY)
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func update(dt: float, cam: Vector3, amount: float, world: World, s: float, beam: SpotLight3D) -> void:
	_now += dt
	if _prev != Vector3.INF and dt > 0.0: _vel = _vel.lerp(((cam - _prev) / dt).limit_length(100.0), 0.3)
	_prev = cam
	var lamps := PackedVector3Array([Vector3(0, -999, 0), Vector3(0, -999, 0), Vector3(0, -999, 0), Vector3(0, -999, 0)])
	if _night:
		var near := world.near_lamps(cam + _vel * 0.2, 4)
		for i in near.size(): lamps[i] = near[i]
	mat.set_shader_parameter("now", _now)
	mat.set_shader_parameter("cam_vel", _vel)
	mat.set_shader_parameter("tint", SKY * amount * (1.0 if _night else 1.9))
	mat.set_shader_parameter("lamps", lamps)
	if beam != null:
		mat.set_shader_parameter("beam_o", beam.global_position if beam.visible else Vector3(0, -999, 0))
		mat.set_shader_parameter("beam_d", -beam.global_basis.z)
	multimesh.visible_instance_count = int(multimesh.instance_count * clampf(amount, 0.2, 1.0))
	if splash == null: return
	# whole 6 m steps, so that a splash stays where it fell while the rider goes by
	world.track.sample(floorf(s / 6.0) * 6.0, _T)
	var m: ShaderMaterial = splash.multimesh.mesh.surface_get_material(0)
	m.set_shader_parameter("now", _now)
	m.set_shader_parameter("road_o", _T.pos(0))
	m.set_shader_parameter("road_s", fmod(floorf(s / 6.0) * 6.0, 30.0))
	m.set_shader_parameter("road_x", Vector3(_T.rx, _T.ry, _T.rz))
	m.set_shader_parameter("road_z", Vector3(_T.tx, _T.ty, _T.tz))
	m.set_shader_parameter("road_n", Vector3(_T.ux, _T.uy, _T.uz))
	m.set_shader_parameter("tint", SKY * amount * (0.16 if _night else 0.3))
	m.set_shader_parameter("lamps", lamps)
	splash.multimesh.visible_instance_count = int(splash.multimesh.instance_count * clampf(amount, 0.2, 1.0))
