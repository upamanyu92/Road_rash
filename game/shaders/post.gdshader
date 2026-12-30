// One full-screen quad in front of everything in the 3D scene (the HUD is drawn later, on its own layer).
// With BLUR it reads the frame, streaks it outwards from the vanishing point and leaves riders sharp: their pixels are
// skipped by the stencil, and samples that would land on the player are thrown away so he does not smear either.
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
#endif
uniform float vignette = 0.0;
uniform float grain = 0.0;
uniform float hurt = 0.0;
uniform float aspect = 1.78;

void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }

void fragment() {
	vec2 uv = SCREEN_UV, d0 = (uv - 0.5) * vec2(aspect, 1.0); float r = length(d0) / length(vec2(aspect, 1.0) * 0.5);
	float vig = vignette * smoothstep(0.55, 1.12, r);
	float noise = (hash(FRAGCOORD.xy + fract(TIME) * 517.0) - 0.5) * grain;
	float red = hurt * smoothstep(0.35, 1.0, r);
#ifdef BLUR
	vec2 dir = uv - centre; float dist = length(dir * vec2(aspect, 1.0)), amt = blur * smoothstep(0.08, 0.8, dist);
	vec3 col = texture(t_screen, uv).rgb; float w = 1.0;
	if (amt > 0.0008) {
		float jit = hash(FRAGCOORD.xy + fract(TIME) * 91.0) / float(TAPS);
		for (int i = 1; i < TAPS; i++) {
			float t = float(i) / float(TAPS) + jit; vec2 q = uv - dir * amt * t, e = (q - rider.xy) / rider.zw;
			float k = (1.0 - t * 0.6) * step(1.0, dot(e, e));
			col += texture(t_screen, q).rgb * k; w += k;
		}
		col /= w;
	}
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
