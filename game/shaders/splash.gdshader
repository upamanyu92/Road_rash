// Drops bursting on the road around the camera: a crown that jumps up and a ring that runs outwards. Where and when comes from the
// instance number; the road is taken as flat here, which it is over the few metres one can see them.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
//DEFINES
#include "res://shaders/common.gdshaderinc"
uniform float now = 0.0;
uniform vec3 road_o = vec3(0.0);
uniform float road_s = 0.0;           // metres along the road there, modulo 30
uniform vec3 road_x = vec3(1.0, 0.0, 0.0);
uniform vec3 road_z = vec3(0.0, 0.0, 1.0);
uniform vec3 road_n = vec3(0.0, 1.0, 0.0);
uniform vec3 tint = vec3(0.5);
uniform vec3 lamps[4];
uniform vec3 lamp_col = vec3(1.0, 0.62, 0.3);
varying vec3 v_c;
varying vec2 v_q;
varying flat vec2 v_t;                // age, 1 for a ring lying on the road

void vertex() {
	float id = float(INSTANCE_ID), rate = 2.6 + hash11(id * 3.1) * 1.6, t = now * rate + hash11(id * 7.7), n = floor(t); t -= n;
	vec2 h = vec2(hash12(vec2(id, n)), hash12(vec2(n + 3.0, id + 11.0))); float ring = mod(id, 2.0);
	// fixed to the road, not to the rider: one that falls behind turns up again 30 m further on
	float z = mod(h.y * 30.0 - road_s, 30.0) - 4.0, x = (h.x - 0.5) * 24.0;
	vec3 p = road_o + road_x * x + road_z * z + road_n * 0.02;
	float size = (0.05 + 0.07 * hash11(id + n * 0.37)) * mix(0.8 + 1.4 * t, 1.0 + 3.0 * t, ring); vec2 q = UV * 2.0 - 1.0;
	vec3 side = normalize(cross(road_n, CAMERA_POSITION_WORLD - p)), w = ring > 0.5 ? p + road_x * q.x * size + road_z * q.y * size : p + side * q.x * size + road_n * (1.0 - q.y) * size;
	v_q = q; v_t = vec2(t, ring);
	vec3 light = tint;
	for (int k = 0; k < 4; k++) { vec3 l = lamps[k] - p; float d2 = dot(l, l); light += lamp_col * 1.6 / (1.0 + d2 * 0.05); }
	v_c = light * smoothstep(26.0, 10.0, distance(p, CAMERA_POSITION_WORLD)) * (1.0 - t);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	float a;
	if (v_t.y > 0.5) { float r = length(v_q); a = smoothstep(0.22, 0.0, abs(r - 0.78)) * 0.5; }
	else {
		vec2 q = vec2(v_q.x, 1.0 - v_q.y); float h = q.y * 0.5;                          // 0 at the road, 1 at the top
		float wall = smoothstep(0.16, 0.0, abs(abs(q.x) - (0.35 + 0.45 * h))) * (1.0 - h), drops = smoothstep(0.13, 0.0, length(vec2(abs(q.x) - 0.5 - 0.3 * v_t.x, h - 0.72 + 0.3 * v_t.x))) + smoothstep(0.1, 0.0, length(vec2(q.x - 0.1, h - 0.86 + 0.2 * v_t.x)));
		a = wall * 0.8 + drops;
	}
	ALBEDO = v_c * a;
}
