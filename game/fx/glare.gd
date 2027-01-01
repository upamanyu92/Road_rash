# Headlights, tail lights and brake lights bleeding into the night, for everything on the road that is near enough.
class_name Glare
extends MultiMeshInstance3D

const MAX := 40
const WHITE := Color(1.0, 0.93, 0.8)
const RED := Color(1.0, 0.07, 0.03)

var _n := 0
var _k := 1.0
var _twins: MultiMesh               # their reflections, on tiers without a mirror camera
var _t := 0


func setup(def: Dictionary, tier: Dictionary, gain: float, mats: Dictionary) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	q.material = Mats.make("glare", [], {"u_rays": (1.0 if def.wet else 0.55) if tier.normals else 0.0})
	q.material.render_priority = 5
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	Mats.whiten(mm)
	mm.use_custom_data = true
	mm.mesh = q
	mm.custom_aabb = Cast.FAR
	mm.instance_count = MAX
	Mats.fill_white(mm)
	multimesh = mm
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	layers = 1 | 2
	if mats.has("glint"):
		_twins = MultiMesh.new()
		_twins.transform_format = MultiMesh.TRANSFORM_3D
		_twins.use_colors = true
		_twins.use_custom_data = true
		_twins.mesh = World._flat(mats.glint)
		_twins.custom_aabb = Cast.FAR
		_twins.instance_count = MAX
		_twins.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = _twins
		mi.cast_shadow = SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_k = (1.0 if def.night else 0.3) * gain * (1.0 if tier.bloom else 1.3)


func _put(p: Vector3, size: float, c: Color, a: float) -> void:
	if _n >= MAX or a < 0.01: return
	multimesh.set_instance_transform(_n, Transform3D(Basis.from_scale(Vector3.ONE * size), p))
	multimesh.set_instance_custom_data(_n, Color(c.r, c.g, c.b, a * _k))
	_n += 1


# The same light seen in the road: `t` = frame of the vehicle, whose y = 0 is the surface.
func _mirror(t: Transform3D, p: Vector3, size: float, c: Color, a: float) -> void:
	if _twins == null or _t >= MAX or a < 0.02: return
	var o := t * Vector3(p.x, -p.y, p.z)
	_twins.set_instance_transform(_t, Transform3D(Basis.from_scale(Vector3.ONE * size), o))
	_twins.set_instance_color(_t, Color(c.r, c.g, c.b, a * _k))
	_twins.set_instance_custom_data(_t, Color(-1.0, (t * Vector3(p.x, 0, p.z)).y, 0, 0))
	_t += 1


func update(cam: Vector3, cast: Cast) -> void:
	_n = 0
	_t = 0
	for c in cast.race.traffic.cars:
		if not c.active or absf(c.s - cast.race.player.s) > 320.0: continue
		var t := cast.car_xf(c)
		var d: Dictionary = CarMesh.TYPES[Traffic.KINDS[c.kind]]
		var to := (cam - t.origin).normalized()
		var ahead := to.dot(t.basis.z)
		var x: float = d.wid * 0.5 - 0.33
		for sg: float in [-1.0, 1.0]:
			if ahead > 0.1:
				_put(t * Vector3(sg * x, d.ly[0], c.half_l + 0.05), 0.75, WHITE, 1.1 * pow(ahead, 3.0))
				_mirror(t, Vector3(sg * x, d.ly[0], c.half_l), 0.6, WHITE, 0.9 * ahead)
			elif ahead < -0.1:
				_put(t * Vector3(sg * x, d.ly[1], -c.half_l - 0.05), 0.34, RED, 0.75 * -ahead)
				_mirror(t, Vector3(sg * x, d.ly[1], -c.half_l), 0.42, RED, 0.8 * -ahead)
	for g in cast.near + cast.far:
		if not g.on_bike or (g == cast.me and cast.first_person): continue
		var to := (cam - g.root.origin).normalized()
		var ahead := to.dot(g.root.basis.z)
		if ahead > 0.1:
			_put(g.tilt * Vector3(0, 0.82, 1.02), 0.6, WHITE, 0.9 * pow(ahead, 3.0))
			_mirror(g.root, Vector3(0, 0.82, 1.0), 0.5, WHITE, 0.8 * ahead)
		elif ahead < -0.1:
			var own := 0.4 if g == cast.me else 1.0                                    # never between the player and his own bike
			_put(g.tilt * Vector3(0, 1.02, -1.15), (0.26 + 0.16 * g.brake) * (0.5 + 0.5 * own), RED, (0.4 + 1.1 * g.brake) * -ahead * own)
			_mirror(g.root, Vector3(0, 1.0, -1.1), 0.36, RED, (0.5 + 0.8 * g.brake) * -ahead)
	multimesh.visible_instance_count = _n
	if _twins != null: _twins.visible_instance_count = _t
