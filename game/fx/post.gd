# Speed blur, vignette, grain and the hit flash: one quad that travels with the camera.
class_name Post
extends MeshInstance3D

var mat: ShaderMaterial
var blur := false


func setup(tier: Dictionary, grade: bool) -> void:
	blur = tier.blur > 0
	var defs := ["BLENDING blend_mix", "BLUR", "TAPS %d" % tier.blur] if blur else ["BLENDING blend_premul_alpha"]
	mat = Mats.make("post", defs)
	# The frame it reads is a copy taken before anything see-through is drawn. So the blur goes down first and rain, shafts and
	# sparks are drawn over it; without blur it only blends, and goes last.
	mat.render_priority = -100 if blur else 100
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	q.material = mat
	mesh = q
	extra_cull_margin = 16000.0
	custom_aabb = Cast.FAR
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	set_grade(grade)


func set_grade(on: bool) -> void:
	mat.set_shader_parameter("vignette", 0.42 if on else 0.0)
	mat.set_shader_parameter("grain", (0.05 if blur else 0.09) if on else 0.0)


func update(cam: Camera3D, track: Track, p: Biker, me: Cast.Rig, amount: float, hurt: float) -> void:
	var vs := cam.get_viewport().get_visible_rect().size
	mat.set_shader_parameter("aspect", vs.x / maxf(vs.y, 1.0))
	mat.set_shader_parameter("hurt", clampf(hurt, 0.0, 1.0))
	if not blur: return
	mat.set_shader_parameter("blur", amount)
	if amount <= 0.0: return
	var o := TrackSample.new()
	track.sample(p.s + 90.0, o)
	var far := o.pos(0) + Vector3(0, 1, 0)
	if not cam.is_position_behind(far):
		var c := cam.unproject_position(far) / vs
		mat.set_shader_parameter("centre", c.clamp(Vector2(0.25, 0.3), Vector2(0.75, 0.7)))
	# an ellipse round the player and his bike
	var top := me.tilt * Vector3(0, 1.62, 0)
	var low := me.tilt * Vector3(0, 0.0, -0.9)
	if cam.is_position_behind(low) or cam.is_position_behind(top): return
	var a := cam.unproject_position(top) / vs
	var b := cam.unproject_position(low) / vs
	var h := maxf(absf(a.y - b.y) * 0.56, 0.01)
	mat.set_shader_parameter("rider", Vector4((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, maxf(h * 0.52 * vs.y / vs.x + absf(a.x - b.x) * 0.5, 0.005), h))
