# The look: the engine's filmic curve followed by a 3D colour lookup, both inside its one tone-mapping pass. The table pushes
# shadows towards teal and highlights towards amber, adds a gentle contrast curve and each level's own tint, and holds back on
# skin tones.
class_name Grade

const N := 24

static var _cache := {}


static func lut(tint: Array, sat: float) -> ImageTexture3D:
	var key := "%s|%s" % [tint, sat]
	if _cache.has(key): return _cache[key]
	var slices: Array[Image] = []
	for b in N:
		var im := Image.create(N, N, false, Image.FORMAT_RGB8)
		for g in N:
			for r in N:
				var c := look(Color(r / (N - 1.0), g / (N - 1.0), b / (N - 1.0)), tint, sat)
				im.set_pixel(r, g, c)
		slices.append(im)
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RGB8, N, N, N, false, slices)
	_cache[key] = t
	return t


# Display-referred sRGB in, sRGB out.
static func look(c: Color, tint: Array, sat: float) -> Color:
	var l := c.srgb_to_linear()
	var v := Vector3(l.r, l.g, l.b)
	var lum := v.dot(Vector3(0.2126, 0.7152, 0.0722))
	var k := sqrt(lum)
	# how much this looks like skin: orange hue, middling saturation
	var mx := maxf(c.r, maxf(c.g, c.b))
	var mn := minf(c.r, minf(c.g, c.b))
	var skin := 0.0
	if mx > 0.001 and c.r >= c.g and c.g >= c.b:
		var hue := (c.g - c.b) / maxf(mx - mn, 1e-4)
		skin = exp(-pow((hue - 0.42) / 0.24, 2.0)) * U.sstep(0.12, 0.3, (mx - mn) / mx) * U.sstep(0.95, 0.7, (mx - mn) / mx)
	var keep := 1.0 - 0.75 * skin
	var sh := (1.0 - U.sstep(0.04, 0.52, k)) * keep
	var hi := U.sstep(0.42, 0.95, k) * keep
	var teal := Vector3(0.76, 1.03, 1.15)
	var amber := Vector3(1.065, 1.0, 0.87)
	var o := v * Vector3.ONE.lerp(teal, sh) * Vector3.ONE.lerp(amber, hi) + Vector3(0.0, 0.0016, 0.0026) * sh
	o *= Vector3(lerpf(1.0, tint[0], 0.6), lerpf(1.0, tint[1], 0.6), lerpf(1.0, tint[2], 0.6))
	var l2 := maxf(o.dot(Vector3(0.2126, 0.7152, 0.0722)), 1e-6)
	o *= lerpf(1.0, lum / l2, 0.85)
	l2 = o.dot(Vector3(0.2126, 0.7152, 0.0722))
	o = Vector3(l2, l2, l2).lerp(o, sat * 1.04)
	var s := Color(maxf(o.x, 0), maxf(o.y, 0), maxf(o.z, 0)).linear_to_srgb()
	var f := func(x: float) -> float:                 # soft S: a little deeper, a little brighter
		x = clampf(x, 0.0, 1.0)
		return lerpf(x, x * x * (3.0 - 2.0 * x), 0.3)
	return Color(f.call(s.r), f.call(s.g), f.call(s.b))


static func apply(env: Environment, def: Dictionary, tier: Dictionary, on: bool) -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 2.0
	env.adjustment_enabled = on
	if on: env.adjustment_color_correction = lut(def.grade.tint, def.grade.sat)
	bloom(env, def, tier)


# Lights brighter than white bleed. The buffer on this renderer stops at 2.0, so lamps and neon sit between 1 and 2.
static func bloom(env: Environment, def: Dictionary, tier: Dictionary) -> void:
	env.glow_enabled = tier.bloom
	if not tier.bloom: return
	var night: bool = def.night
	env.glow_normalized = false
	env.glow_intensity = 0.62 if night else 0.4
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 0.95 if night else 1.1
	env.glow_hdr_scale = 1.6
	env.glow_hdr_luminance_cap = 6.0
	for i in 7: env.set_glow_level(i, [0.0, 0.55, 0.7, 0.55, 0.35, 0.0, 0.0][i])
