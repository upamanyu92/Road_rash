# Sky, sun, ambient light, fog and lightning for one level.
class_name SkyRig
extends Node3D

var def: Dictionary
var env := Environment.new()
var sun := DirectionalLight3D.new()
var bolt: DirectionalLight3D
var sun_dir: Vector3
var gain := 1.0
var on_thunder := Callable()
var look: Dictionary

var _clock := 0.0
var _floor := INF

var _vp: Array[SubViewport] = []
var _flash := 0.0
var _flick := 0.0
var _next := 8.0
var _we := WorldEnvironment.new()


static func _v(c: Color) -> Vector3: return Vector3(c.r, c.g, c.b)


func setup(d: Dictionary, tier: Dictionary) -> void:
	def = d
	gain = Look.gain(def)
	look = Look.of(d)
	var el := deg_to_rad(def.sky.elev)
	var az := deg_to_rad(def.sky.azim)
	sun_dir = Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el))
	var night: bool = def.night
	var p := {"night": 1 if night else 0, "gain": gain, "sun": sun_dir, "seed": float(int(def.seed) % 97), "stars": 0.0 if def.rain else 1.0, "haze": _v(U.lin(look.get("air", def.fog.color)))}
	if night:
		p.zenith = _v(U.lin(def.sky.zenith))
		p.horizon = _v(U.lin(def.sky.horizon))
		p.glow = _v(U.lin(def.sky.glow))
		p.hemi = Vector3(0.085, 0.07, 0.15) if not def.city else Vector3(0.075, 0.058, 0.115)
		p.haze_k = 0.6
	else:
		var tr := Vector3(5.804542996261093e-6, 1.3562911419845635e-5, 3.0265902468824876e-5)
		var blue: Array = look.get("blue", [def.sky.rayleigh, 1.0])
		p.beta_r = tr * float(blue[0])
		p.day_k = blue[1]
		p.beta_m = Vector3(1.8399918514433978e14, 2.7798023919660528e14, 4.0790479543861094e14) * (0.434 * 0.2 * float(def.sky.turbidity) * 10e-18 * float(def.sky.mie))
		p.sun_e = 1000.0 * maxf(0.0, 1.0 - exp(-((1.6110731556870734 - acos(sun_dir.y)) / 1.5)))
		p.mie_g = def.sky.mieG
		p.haze_k = 0.85
	var c: Dictionary = def.clouds
	p.cloud = Vector4(c.cover, c.sharp, c.alpha, c.scale)
	p.cloud_lit = _v(U.lin(c.lit)) * (1.0 if night else 1.9)
	p.cloud_dark = _v(U.lin(c.dark)) * (1.0 if night else 1.2)
	p.sun_col = _v(U.lin(def.sun.color)) * (0.9 if night else 1.6)
	var gr: Color = U.lin(Track.PAL[def.biome].grass)
	p.ground = _v(gr) * (0.05 if night else 0.55)
	if def.city: p.back = 3
	elif def.backdrop != null:
		p.back = 2 if def.biome == "desert" else 1
		for k in 3: p["ridge%d" % k] = _v(U.lin(def.backdrop[k]))
	var w: int = tier.sky
	var sky := Sky.new()
	var m := ShaderMaterial.new()
	m.shader = Mats.shader("sky")
	for k in 2:
		var q := SubViewport.new()
		q.size = Vector2i(w, w / 2) if k == 0 else Vector2i(256, 128)
		q.disable_3d = true
		q.use_hdr_2d = true
		q.render_target_update_mode = SubViewport.UPDATE_ONCE
		var r := ColorRect.new()
		r.size = q.size
		r.material = Mats.make("bake_sky", [], p.merged({"env": k}))
		q.add_child(r)
		add_child(q)
		_vp.append(q)
		m.set_shader_parameter("t_env" if k else "t_sky", q.get_texture())
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_128 if w <= 1024 else Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = def.envI * look.get("fill", 1.0)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = false                           # every shader does its own: shaders/fog.gdshaderinc, fed by weather()
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 2.0
	_we.environment = env
	add_child(_we)
	sun.light_color = Color(def.sun.color)
	sun.light_energy = def.sun.intensity / PI * gain * look.get("fill", 1.0)
	sun.light_angular_distance = 0.0
	sun.look_at_from_position(sun_dir * 100.0, Vector3.ZERO, Vector3.UP if absf(sun_dir.y) < 0.98 else Vector3.RIGHT)
	var grey: bool = def.rain and not night            # overcast: no hard glint and no cast shadows
	sun.light_specular = 0.2 if grey else 1.0
	sun.shadow_enabled = tier.shadow > 0 and not night and not grey
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = tier.shadow_dist
	sun.directional_shadow_fade_start = 0.75
	sun.directional_shadow_pancake_size = 30.0
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.6
	sun.shadow_blur = 1.0
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sun)
	if def.rain:
		bolt = DirectionalLight3D.new()
		bolt.light_color = Color(0.81, 0.85, 1.0)
		bolt.light_energy = 0.0
		bolt.visible = false
		bolt.rotation = Vector3(-1.2, 0.4, 0)
		bolt.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		add_child(bolt)


# Fog banks drift along the route, so visibility keeps changing through a race. `y` = height of the road here.
func weather(s: float, y: float, dt: float) -> void:
	_clock += dt
	_floor = y if _floor == INF or absf(y - _floor) > 40.0 else U.damp(_floor, y, 0.8, dt)
	var dy: Dictionary = def.dyn
	var f := 1.0
	var thick := 1.0
	if dy.fog:
		var k := 0.5 + 0.5 * sin(s / dy.period * TAU + def.seed)
		f = 1.0 - dy.fog * k * k
		thick = 0.7 + 1.1 * dy.fog * k * k + 0.3 * k
	var near: float = def.fog.near * f
	var far: float = def.fog.far * f
	var c := _v(U.lin(look.get("air", def.fog.color))) * gain
	var m: Array = look.mist
	var sc: Vector3 = _v(U.lin(def.sun.color)) * (look.sun[0] * gain * (1.0 + _flash * 2.0))
	var g := RenderingServer
	g.global_shader_parameter_set("fog_dist", Vector4(near, 1.0 / (far - near), m[0] * thick, 1.0 / m[1]))
	g.global_shader_parameter_set("fog_col", Vector4(c.x, c.y, c.z, _floor - m[2]))
	g.global_shader_parameter_set("fog_sun", Vector4(sc.x, sc.y, sc.z, look.sun[1]))
	g.global_shader_parameter_set("fog_dir", Vector4(sun_dir.x, sun_dir.y, sun_dir.z, _clock))
	if look.has("low"):
		var l: Color = look.low[0]
		g.global_shader_parameter_set("fog_low", Vector4(l.r, l.g * l.g, l.b * l.b, 0) * (look.low[1] * gain) + Vector4(0, 0, 0, 1.0 / look.low[2]))
	else: g.global_shader_parameter_set("fog_low", Vector4(0, 0, 0, 0.1))


func eye(y: float) -> void: RenderingServer.global_shader_parameter_set("fog_eye", y)


# 0.1 .. 1: how hard it is raining at this point of the route.
func rain(s: float) -> float:
	return 0.55 + 0.45 * sin(s / float(def.dyn.period) * 4.4 + float(def.seed) * 1.7) if def.rain else 0.0


func update(dt: float) -> void:
	if bolt == null: return
	_next -= dt
	if _next <= 0.0:
		_next = 7.0 + randf() * 14.0
		_flash = 1.0
		_flick = 0.0
		if on_thunder.is_valid(): on_thunder.call()
	if _flash > 0.0:
		_flick += dt
		var f := _flash * (0.55 + 0.45 * sin(_flick * 70.0)) * (1.0 if _flick < 0.12 or _flick > 0.2 else 0.2)
		_flash = U.damp(_flash, 0.0, 4.5, dt)
		if _flash < 0.01: _flash = 0.0
		bolt.visible = _flash > 0.0
		bolt.light_energy = f * 1.6 * gain
		env.background_energy_multiplier = 1.0 + f * 1.6
		env.ambient_light_energy = def.envI * look.get("fill", 1.0) * (1.0 + f * 1.2)
