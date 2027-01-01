# The look: the engine's filmic curve followed by a 3D colour lookup, both inside its one tone-mapping pass. The table is worked
# out for each time of day and weather (core/look.gd): where shadows and highlights lean, contrast, saturation, how green the
# green is; then each level's own tint. It holds back on skin tones.
class_name Grade

const N := 24

static var _cache := {}


static func lut(tint: Array, sat: float, mood: Dictionary) -> ImageTexture3D:
	var key := "%s|%s|%s|%s|%s|%s|%s" % [tint, sat, mood.shade, mood.light, mood.punch, mood.sat, mood.leaf]
	if _cache.has(key): return _cache[key]
	var slices: Array[Image] = []
	for b in N:
		var im := Image.create(N, N, false, Image.FORMAT_RGB8)
		for g in N:
			for r in N: im.set_pixel(r, g, look(Color(r / (N - 1.0), g / (N - 1.0), b / (N - 1.0)), tint, sat, mood))
		slices.append(im)
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RGB8, N, N, N, false, slices)
	_cache[key] = t
	return t


# Display-referred sRGB in, sRGB out.
static func look(c: Color, tint: Array, sat: float, mood: Dictionary) -> Color:
	var l := c.srgb_to_linear()
	var v := Vector3(l.r, l.g, l.b)
	var w := Vector3(0.2126, 0.7152, 0.0722)
	var lum := v.dot(w)
	var k := sqrt(lum)
	# how much this looks like skin: orange hue, middling saturation
	var mx := maxf(c.r, maxf(c.g, c.b))
	var mn := minf(c.r, minf(c.g, c.b))
	var skin := 0.0
	if mx > 0.001 and c.r >= c.g and c.g >= c.b:
		var hue := (c.g - c.b) / maxf(mx - mn, 1e-4)
		skin = exp(-pow((hue - 0.42) / 0.24, 2.0)) * U.sstep(0.12, 0.3, (mx - mn) / mx) * U.sstep(0.95, 0.7, (mx - mn) / mx)
	# leaves and grass are never the green of a traffic light; lights that are stay as they are
	var leaf: float = mood.leaf * clampf((c.g - maxf(c.r, c.b)) / maxf(mx, 1e-3) * 2.2 + 0.25 * float(c.g >= c.r and c.g > c.b), 0.0, 1.0) * U.sstep(0.9, 0.6, c.g) * float(c.g >= c.r)
	v = v.lerp(Vector3(lerpf(v.x, v.y, 0.5), v.y * 0.86, v.z * 1.05 + v.y * 0.03), leaf * 0.55)
	var keep := 1.0 - 0.75 * skin
	var sh := (1.0 - U.sstep(0.04, 0.55, k)) * keep
	var hi := U.sstep(0.4, 0.95, k) * keep
	var o := v * Vector3.ONE.lerp(Vector3(mood.shade[0], mood.shade[1], mood.shade[2]), sh) * Vector3.ONE.lerp(Vector3(mood.light[0], mood.light[1], mood.light[2]), hi) + Vector3(0.0, 0.001, 0.0022) * sh
	o *= Vector3(lerpf(1.0, tint[0], 0.45), lerpf(1.0, tint[1], 0.45), lerpf(1.0, tint[2], 0.45))
	var l2 := maxf(o.dot(w), 1e-6)
	o *= lerpf(1.0, maxf(v.dot(w), 1e-6) / l2, 0.85)
	l2 = o.dot(w)
	o = Vector3(l2, l2, l2).lerp(o, lerpf(1.0, sat, 0.6) * mood.sat)
	var s := Color(maxf(o.x, 0), maxf(o.y, 0), maxf(o.z, 0)).linear_to_srgb()
	var punch: float = mood.punch
	var f := func(x: float) -> float:                 # S curve about a pivot a little below the middle
		x = clampf(x, 0.0, 1.0)
		var p := pow(x, 0.9)
		return lerpf(x, pow(p * p * (3.0 - 2.0 * p), 1.06), punch)
	return Color(f.call(s.r), f.call(s.g), f.call(s.b))


static func apply(env: Environment, def: Dictionary, tier: Dictionary, on: bool) -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 2.0
	env.adjustment_enabled = on
	if on: env.adjustment_color_correction = lut(def.grade.tint, def.grade.sat, Look.of(def))
	bloom(env, def, tier)


# Lights brighter than white bleed. The buffer on this renderer stops at 2.0, so lamps and neon sit between 1 and 2. Small blurs
# make the tube glow, the wide ones are the halo that wet air puts round it.
static func bloom(env: Environment, def: Dictionary, tier: Dictionary) -> void:
	env.glow_enabled = tier.bloom
	if not tier.bloom: return
	var night: bool = def.night
	env.glow_normalized = false
	env.glow_intensity = (0.72 if def.wet else 0.62) if night else 0.42
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 0.9 if night else 1.1
	env.glow_hdr_scale = 1.6
	env.glow_hdr_luminance_cap = 6.0
	for i in 7: env.set_glow_level(i, ([0.0, 0.5, 0.62, 0.55, 0.45, 0.34, 0.0] if night else [0.0, 0.55, 0.7, 0.55, 0.3, 0.0, 0.0])[i])
