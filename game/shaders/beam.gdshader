// Shafts of light: hollow cones, added on top. Faded at the rim, along the length, where they meet solid things (depth), and
// near the lens; two layers of drifting noise stand in for rain and mist. Instance custom = colour, strength.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
//DEFINES
uniform sampler2D t_noise : filter_linear_mipmap, repeat_enable;
#ifdef SOFT
uniform sampler2D t_depth : hint_depth_texture, repeat_disable, filter_nearest;
#endif
uniform float drift = 1.0;
varying vec4 v_c;
varying vec3 v_wp;
varying float v_l;

void vertex() {
	v_c = INSTANCE_CUSTOM;
	v_l = UV.y;
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float rim = abs(dot(normalize(NORMAL), VIEW));
	float a = rim * rim * (3.0 - 2.0 * rim);
	a *= pow(1.0 - v_l, 1.35) * smoothstep(0.0, 0.03, v_l);
	float n1 = texture(t_noise, vec2(v_wp.x + v_wp.z, v_wp.y) * vec2(0.045, 0.03) + vec2(TIME * 0.02, TIME * 0.05) * drift).g;
	float n2 = texture(t_noise, vec2(v_wp.x - v_wp.z, v_wp.y) * vec2(0.13, 0.055) + vec2(-TIME * 0.035, TIME * 0.16) * drift).r;
	a *= 0.35 + 1.3 * n1 * n2 * 2.0;
	a *= smoothstep(0.6, 4.5, -VERTEX.z);
#ifdef SOFT
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(t_depth, SCREEN_UV).r, 1.0);
	a *= smoothstep(0.0, 1.3, VERTEX.z - q.z / q.w);
#endif
	ALBEDO = v_c.rgb * v_c.a * a;
}
