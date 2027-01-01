// Falling streaks that wrap around the camera; every drop is placed from its instance number. Each is lit where it is: a little by
// the sky, a lot when it falls past a street lamp or through the headlight.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
//DEFINES
#include "res://shaders/common.gdshaderinc"
uniform vec3 cam_vel = vec3(0.0);
uniform vec3 tint = vec3(0.55, 0.62, 0.78);
uniform float now = 0.0;
uniform vec3 lamps[4];                 // nearest lamp heads, far below the ground when there are none
uniform vec3 lamp_col = vec3(1.0, 0.62, 0.3);
uniform vec3 beam_o = vec3(0.0, -999.0, 0.0);
uniform vec3 beam_d = vec3(0.0, 0.0, 1.0);
varying vec3 v_c;

void vertex() {
	float id = float(INSTANCE_ID); vec3 seed = vec3(hash11(id + 0.3), hash11(id * 1.7 + 9.1), hash11(id * 2.3 + 4.7));
	vec3 cam = CAMERA_POSITION_WORLD, box = vec3(40.0, 22.0, 60.0), p = seed * box + vec3(0.0, -now * (21.0 + seed.x * 6.0), 0.0);
	p = mod(p - cam, box) - box * 0.5 + cam;
	vec3 fall = (vec3(1.6, -24.0, 0.0) - cam_vel) * 0.018;
	vec4 a = VIEW_MATRIX * vec4(p, 1.0), b = VIEW_MATRIX * vec4(p - fall, 1.0);
	vec4 c = mix(a, b, UV.y);
	vec2 dir = normalize(b.xy - a.xy + vec2(1e-5)); float w = max(0.0045 + 0.004 * seed.y, -c.z * 0.0012);
	c.xy += vec2(-dir.y, dir.x) * (UV.x - 0.5) * w * 2.0;
	vec3 light = tint * 0.8;
	for (int k = 0; k < 4; k++) { vec3 l = lamps[k] - p; float d2 = dot(l, l), up = max(l.y, 0.0) / sqrt(d2 + 0.01); light += lamp_col * up * up * up / (0.5 + d2 * 0.06) * 4.0; }
	vec3 q = p - beam_o; float along = dot(q, beam_d), off = length(q - beam_d * along);
	light += vec3(1.0, 0.94, 0.82) * step(0.5, along) * smoothstep(0.34, 0.1, off / max(along, 0.1)) * 3.0 / (1.0 + along * along * 0.02) * min(1.0, lamp_col.r * 8.0);
	v_c = light * smoothstep(30.0, 6.0, -c.z) * smoothstep(0.5, 1.8, -c.z);
	POSITION = PROJECTION_MATRIX * c;
}

void fragment() { ALBEDO = v_c * 0.62 * (1.0 - UV.y * 0.75) * (1.0 - abs(UV.x * 2.0 - 1.0)); }
