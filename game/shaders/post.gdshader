// One full-screen quad in front of everything in the 3D scene (the HUD is drawn later, on its own layer).
// With BLUR it reads the frame: streaks it outwards from the vanishing point and leaves riders sharp (their pixels are skipped by
// the stencil, samples that would land on the player are thrown away so he does not smear either), bends it behind drops of rain
// on the lens (DROPS) and draws light out of the sky round the sun into shafts (RAYS).
// Without BLUR it never reads the frame; vignette, grain and the hit flash are simply blended on top.
shader_type spatial;
//DEFINES
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled, BLENDING;
#ifdef BLUR
stencil_mode read, compare_not_equal, 1;
uniform sampler2D t_screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float blur = 0.0;
uniform vec2 centre = vec2(0.5, 0.52);
uniform vec4 rider = vec4(0.5, 0.6, 0.001, 0.001);      // centre and radii of the player on screen
#ifdef DROPS
uniform float drops = 0.0;                              // how wet the lens is
uniform float rush = 0.0;                               // wind that drives the drops outwards
#endif
#ifdef RAYS
uniform vec3 sun = vec3(0.5, 0.5, 0.0);                 // where it is on screen, strength
uniform vec3 sun_col = vec3(1.0);
#endif
#endif
uniform float vignette = 0.0;
uniform float grain = 0.0;
uniform float hurt = 0.0;
uniform float aspect = 1.78;

void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }

#ifdef DROPS
// Drops of rain on the lens. Each is a little ball lens: it shows the scene upside down and much smaller, so its foot is bright with
// sky and its top dark with road. xy = where to read the frame, z = how much of this pixel is drop, w = shading
vec4 lens(vec2 uv, float t, float r0) {
	vec4 o = vec4(uv, 0.0, 1.0);
	for (float k = 0.0; k < 2.0; k += 1.0) {
		float z = 4.0 + 3.6 * k;
		vec2 g = uv * vec2(aspect, 1.0) * z + k * 3.7, id = floor(g) + k * 19.0; float h = hash(id), life = t * (0.22 + 0.3 * hash(id + 7.0)) + h, n = floor(life); life -= n;
		if (hash(id + n * 3.1 + 11.0) < 1.0 - 0.34 * drops) continue;
		vec2 c = (vec2(hash(id + n * 1.7), hash(id + n * 2.9 + 5.0)) - 0.5) * 0.56, d = fract(g) - 0.5 - c;
		vec2 away = normalize((uv - 0.5) * vec2(aspect, 1.0) + vec2(1e-4, 0.05)); d -= away * life * life * rush * 0.3;
		float size = (0.05 + 0.1 * hash(id + n * 5.3)) * smoothstep(0.0, 0.05, life) * (1.0 - life * 0.55);
		float along = dot(d, away); vec2 e = d - away * along * (rush * (along < 0.0 ? 0.72 : 0.35));         // the wind draws it out, its tail towards the middle
		float l = length(e) / max(size, 1e-4);
		if (l < 1.0) o = vec4(uv - d / vec2(aspect, 1.0) / z * (3.0 + 3.0 * l * l), smoothstep(1.0, 0.7, l) * smoothstep(1.0, 0.8, life) * smoothstep(0.25, 0.6, r0), 1.12 - 0.5 * l * l + 0.5 * smoothstep(0.3, 0.0, length(e / size - vec2(-0.3, -0.42))));
	}
	return o;
}
#endif

void fragment() {
	vec2 uv = SCREEN_UV, d0 = (uv - 0.5) * vec2(aspect, 1.0); float r = length(d0) / length(vec2(aspect, 1.0) * 0.5);
	float vig = vignette * smoothstep(0.55, 1.12, r);
	float noise = (hash(FRAGCOORD.xy + fract(TIME) * 517.0) - 0.5) * grain;
	float red = hurt * smoothstep(0.35, 1.0, r);
#ifdef BLUR
	vec2 dir = uv - centre; float dist = length(dir * vec2(aspect, 1.0)), amt = blur * smoothstep(0.16, 0.95, dist);
	// the same gradient noise every frame, spread over the taps: steps between copies turn into fine grain
	float ign = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec3 col = texture(t_screen, uv).rgb; float w = 1.0;
	if (amt > 0.0008) {
		for (int i = 1; i < TAPS; i++) {
			float t = (float(i) + ign - 0.5) / float(TAPS); vec2 q = uv - dir * amt * t, e = (q - rider.xy) / rider.zw;
			float k = (1.0 - t * 0.6) * step(1.0, dot(e, e));
			col += texture(t_screen, q).rgb * k; w += k;
		}
		col /= w;
	}
#ifdef RAYS
	if (sun.z > 0.0) {
		vec2 to = sun.xy - uv; float s = 0.0;
		for (int i = 0; i < RAYS; i++) {
			float t = (float(i) + ign) / float(RAYS); vec2 q = uv + to * t;
			s += smoothstep(0.55, 1.5, dot(texture(t_screen, clamp(q, vec2(0.002), vec2(0.998))).rgb, vec3(0.4, 0.45, 0.15))) * (1.0 - 0.5 * t);
		}
		col += sun_col * (s / float(RAYS) * sun.z * exp(-dot(to * vec2(aspect, 1.0), to * vec2(aspect, 1.0)) * 1.6));
	}
#endif
#ifdef DROPS
	if (drops > 0.0) { vec4 o = lens(SCREEN_UV, TIME, r); if (o.z > 0.0) col = mix(col, texture(t_screen, clamp(o.xy, vec2(0.002), vec2(0.998))).rgb * o.w, o.z); }
#endif
	float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col *= 1.0 - vig;
	col = mix(col, vec3(0.75, 0.02, 0.0) * (l * 1.2 + 0.2), red * 0.7);
	ALBEDO = max(col + noise * (l * 0.7 + 0.03), 0.0);
#else
	float a = 1.0 - (1.0 - vig) * (1.0 - red * 0.55);
	ALBEDO = vec3(0.5, 0.01, 0.0) * red * 0.5 + max(noise, 0.0) * 0.06;
	ALPHA = clamp(a + max(-noise, 0.0) * 0.35, 0.0, 1.0);
#endif
}
