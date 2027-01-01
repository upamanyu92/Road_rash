# Planar reflection for wet roads: a second camera, mirrored in the road plane, draws a cut-down scene (buildings, lamps, signs,
# vehicles, trees, sky) at half size. A mirrored camera would need a left-handed basis, so its x axis is flipped back and the
# road shader reads the picture from right to left instead.
class_name Mirror
extends SubViewport

const LAYER := 2                      # visual layer (bit 1) shared with what should show up in puddles
const ONLY := 4                       # bit 2: what only the mirror sees, such as simple stand-ins for the bikes

var cam := Camera3D.new()
var ratio := 0.5
var _road: ShaderMaterial
var _T := TrackSample.new()


func setup(tier: Dictionary, sky: SkyRig, road: ShaderMaterial) -> void:
	ratio = tier.mirror
	_road = road
	use_hdr_2d = true
	msaa_3d = MSAA_DISABLED
	positional_shadow_atlas_size = 0
	render_target_update_mode = UPDATE_ALWAYS
	var e := sky.env.duplicate() as Environment
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.glow_enabled = false
	e.adjustment_enabled = false
	cam.environment = e
	cam.cull_mask = 1 << (LAYER - 1) | ONLY
	cam.near = 0.2
	cam.far = 460.0                                   # beyond that the road is a thin line, and the air has swallowed the rest
	add_child(cam)
	cam.make_current()
	road.set_shader_parameter("t_mirror", get_texture())
	road.set_shader_parameter("mirror_on", 1.0)


func update(main: Camera3D, track: Track, s: float, scale: float, sky: SkyRig) -> void:
	var win := main.get_viewport().get_visible_rect().size * main.get_window().content_scale_factor
	var want := Vector2i((win * scale * ratio).clamp(Vector2(64, 64), Vector2(1600, 1600)))
	if (Vector2(size) - Vector2(want)).length() > 40.0: size = want
	# the plane of the road a little ahead of the rider, where the reflections people look at are
	track.sample(s + 9.0, _T)
	var n := Vector3(_T.ux, _T.uy, _T.uz).normalized()
	var p := Vector3(_T.x, _T.y, _T.z)
	var c := main.global_transform
	var refl := func(v: Vector3) -> Vector3: return v - n * (2.0 * v.dot(n))
	var o: Vector3 = c.origin - n * (2.0 * (c.origin - p).dot(n))
	cam.global_transform = Transform3D(Basis(-refl.call(c.basis.x), refl.call(c.basis.y), refl.call(c.basis.z)), o)
	cam.fov = main.fov
	cam.keep_aspect = main.keep_aspect
	var e := cam.environment
	e.background_energy_multiplier = sky.env.background_energy_multiplier


func draws() -> int: return RenderingServer.viewport_get_render_info(get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
