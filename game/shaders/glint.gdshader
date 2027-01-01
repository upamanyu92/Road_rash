// Reflections for tiers without a mirror camera: every neon sign, lit shop and headlight has a twin upside down below the road.
// A twin is drawn only where the road itself is what one sees (the road marks its pixels in the stencil buffer) and only behind
// that surface, smeared towards the rider as wet tarmac does. Instance custom = atlas rectangle, or x < 0 for a plain soft light;
// instance colour: r = how far above this twin the road lies, a = brightness (signs), or for lights rgb = colour, a = brightness.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_inverted, shadows_disabled, cull_disabled, fog_disabled;
//DEFINES
stencil_mode read, compare_equal, 2;
#include "res://shaders/common.gdshaderinc"
uniform sampler2D t_print : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D t_noise : filter_linear_mipmap, repeat_enable;
uniform float wet = 1.0;
varying vec4 v_c;
varying vec3 v_wp;
varying flat vec4 v_r;
varying flat float v_y;               // height of the road here
varying vec2 v_q;

void vertex() {
	v_c = COLOR;
	v_r = INSTANCE_CUSTOM;
	v_q = UV;
	if (INSTANCE_CUSTOM.x < 0.0) {       // a light: a tall soft card that turns to the camera; custom.y = height of the road
		float s = length(MODEL_MATRIX[0].xyz); vec3 o = MODEL_MATRIX[3].xyz, x = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - o));
		v_wp = o + x * (UV.x - 0.5) * s + vec3(0.0, (0.5 - UV.y) * s * 5.0, 0.0);
		v_y = INSTANCE_CUSTOM.y;
	} else {
		v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		v_y = MODEL_MATRIX[3].y + COLOR.r;
		v_c.rgb = vec3(1.0);
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v_wp, 1.0);
	v_c.a *= smoothstep(210.0, 120.0, distance(v_wp, CAMERA_POSITION_WORLD)) * wet;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD, d = v_wp - eye, r = eye + d * clamp((eye.y - v_y) / max(-d.y, 0.05), 0.0, 1.0);       // the spot on the road
	float a = texture(t_noise, r.xz / 13.0).r, b = texture(t_noise, r.xz / 3.1).g, pud = smoothstep(0.5, 0.58, a * 0.7 + b * 0.3);
	float graze = 1.0 - clamp(-normalize(d).y, 0.0, 1.0); graze *= graze * graze;
	vec3 c;
	if (v_r.x < 0.0) { vec2 q = v_q * 2.0 - 1.0; float w = mix(1.0, 0.5, pud); c = v_c.rgb * exp(-q.x * q.x * 7.0 / w) * (1.0 - q.y * q.y) * (1.0 - q.y * q.y); }
	else {
		// three looks up and down the picture, soft ones on tarmac, clearer ones where water stands
		vec2 q = v_q + (vec2(b, a) - 0.5) * vec2(0.08, 0.2), in_ = smoothstep(vec2(-0.04, 0.0), vec2(0.16, 0.42), q) * smoothstep(vec2(1.04, 1.0), vec2(0.84, 0.58), q); float l = mix(3.8, 2.2, pud), y = mix(0.24, 0.06, pud);
		c = vec3(0.0); for (float i = -1.0; i <= 1.0; i += 1.0) c += textureLod(t_print, v_r.xy + clamp(q + vec2(0.0, i * y), 0.03, 0.97) * v_r.zw, l).rgb;
		c *= in_.x * in_.y * 1.5;
	}
	ALBEDO = c * v_c.a * graze * mix(0.55, 1.5, pud) * smoothstep(0.02, 0.2, -d.y);
}
