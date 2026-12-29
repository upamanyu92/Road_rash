// Falling streaks that wrap around the camera; every drop is placed from its instance number.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
#include "res://shaders/common.gdshaderinc"
uniform vec3 cam_vel = vec3(0.0);
uniform vec3 tint = vec3(0.55, 0.62, 0.78);
uniform float now = 0.0;
varying float v_a;

void vertex() {
	float id = float(INSTANCE_ID); vec3 seed = vec3(hash11(id + 0.3), hash11(id * 1.7 + 9.1), hash11(id * 2.3 + 4.7));
	vec3 cam = CAMERA_POSITION_WORLD, box = vec3(44.0, 24.0, 64.0), p = seed * box + vec3(0.0, -now * (22.0 + seed.x * 5.0), 0.0);
	p = mod(p - cam, box) - box * 0.5 + cam;
	vec3 fall = (vec3(1.6, -24.0, 0.0) - cam_vel) * 0.02;
	vec4 a = VIEW_MATRIX * vec4(p, 1.0), b = VIEW_MATRIX * vec4(p - fall, 1.0);
	vec4 c = mix(a, b, UV.y);
	vec2 dir = normalize(b.xy - a.xy + vec2(1e-5)); float w = max(0.006, -c.z * 0.0011);
	c.xy += vec2(-dir.y, dir.x) * (UV.x - 0.5) * w * 2.0;
	v_a = smoothstep(32.0, 5.0, -c.z) * smoothstep(0.6, 2.0, -c.z);
	POSITION = PROJECTION_MATRIX * c;
}

void fragment() { ALBEDO = tint * v_a * 0.34 * (1.0 - UV.y * 0.75) * (1.0 - abs(UV.x * 2.0 - 1.0)); }
