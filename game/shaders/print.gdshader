// Signs, billboards, banners, neon, shop fronts and spectators: quads cut from one atlas.
// Instance custom = atlas rectangle (u, v, w, h); instance colour = tint, alpha = glow (0..0.8), above 0.9 = a person who bounces.
shader_type spatial;
render_mode cull_disabled;
//DEFINES
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/fog.gdshaderinc"
uniform sampler2D t_print : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float u_glow = 1.0;
varying vec4 v_tint;
varying float v_em;

void vertex() {
	UV = INSTANCE_CUSTOM.xy + UV * INSTANCE_CUSTOM.zw;
	v_tint = COLOR;
	v_em = COLOR.a < 0.9 ? COLOR.a * 5.0 : 0.0;
	if (COLOR.a > 0.45 && COLOR.a < 0.9) {        // one neon sign in nine has a tired tube
		float r = fract(dot(MODEL_MATRIX[3].xz, vec2(0.731, 0.417))), t = floor(TIME * 13.0);
		if (r < 0.11) v_em *= 1.0 - 0.8 * step(0.72, hash11(t + r * 900.0)) * step(0.4, hash11(floor(TIME * 0.9) + r * 77.0));
	}
	if (COLOR.a > 0.9) VERTEX.y += max(0.0, sin(TIME * 6.5 + MODEL_MATRIX[3].x * 3.1 + MODEL_MATRIX[3].z * 5.7)) * 0.05;
	FOG_VERTEX((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec4 t = texture(t_print, UV);
	ALBEDO = t.rgb * v_tint.rgb;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ROUGHNESS = 0.62;
	SPECULAR = 0.35;
	EMISSION = t.rgb * v_tint.rgb * v_em * u_glow;
	FOG_FRAGMENT;
}
