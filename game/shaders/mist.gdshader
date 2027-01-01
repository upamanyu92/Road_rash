// Wisps of ground mist: a handful of large soft cards that stand around the camera, drift, and melt where they meet something solid.
// Placed from their instance number, so they cost nothing but the pixels. Only on tiers that can read the depth buffer.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
//DEFINES
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/fog.gdshaderinc"
uniform sampler2D t_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D t_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float amount = 0.2;
varying vec3 v_wp;
varying vec2 v_q;
varying flat vec2 v_s;
varying float v_a;

void vertex() {
	float id = float(INSTANCE_ID), t = fog_dir.a; vec4 h = vec4(hash11(id + 0.7), hash11(id * 1.9 + 3.1), hash11(id * 2.7 + 8.3), hash11(id * 3.3 + 1.9));
	vec3 cam = CAMERA_POSITION_WORLD; vec2 box = vec2(120.0), p = mod(h.xy * box + vec2(0.9, 0.5) * t * (0.5 + h.z) - cam.xz, box) - box * 0.5 + cam.xz;
	vec2 size = vec2(11.0 + 12.0 * h.z, 3.2 + 3.4 * h.w); vec3 o = vec3(p.x, fog_col.a + size.y * 0.42 + h.w * 1.6, p.y), d = o - cam;
	vec3 x = normalize(vec3(-d.z, 0.0, d.x)); float l = length(d.xz);
	v_q = UV; v_s = vec2(h.x * 7.0, h.y * 5.0);
	v_wp = o + x * (UV.x - 0.5) * size.x + vec3(0.0, (0.5 - UV.y) * size.y, 0.0);
	v_a = amount * smoothstep(5.0, 17.0, l) * smoothstep(58.0, 40.0, l) * (0.55 + 0.45 * h.y);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v_wp, 1.0);
}

void fragment() {
	vec2 q = v_q * 2.0 - 1.0; float t = fog_dir.a;
	float n = texture(t_noise, v_q * vec2(0.5, 0.2) + v_s + vec2(t * 0.012, 0.0)).g * 0.62 + texture(t_noise, v_q * vec2(1.3, 0.5) + v_s.yx + vec2(-t * 0.02, t * 0.006)).r * 0.38;
	float a = v_a * (1.0 - q.x * q.x) * (1.0 - q.x * q.x) * smoothstep(0.0, 0.45, v_q.y) * smoothstep(0.34, 0.72, n + 0.16 * v_q.y);
	vec4 s = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(t_depth, SCREEN_UV).r, 1.0);
	a *= smoothstep(0.0, 2.6, (VIEW_MATRIX * vec4(v_wp, 1.0)).z - s.z / s.w);
	vec3 d = v_wp - CAMERA_POSITION_WORLD;
	ALBEDO = fog_light(normalize(d), v_wp.y) * 1.15;
	ALPHA = clamp(a, 0.0, 1.0);
}
