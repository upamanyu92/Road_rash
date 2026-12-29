// Particles that need no per-frame work on the CPU: each one is launched once and the vertex shader works out where it is now.
// Instance matrix: x column = velocity, y = (gravity, drag, birth), z = (life, first size, last size), origin = start.
// Instance colour = colour and opacity.
shader_type spatial;
render_mode unshaded, BLEND, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
uniform float now = 0.0;
varying vec4 v_c;
varying float v_f;

void vertex() {
	vec3 vel = MODEL_MATRIX[0].xyz, a = MODEL_MATRIX[1].xyz, b = MODEL_MATRIX[2].xyz;
	float t = now - a.z, f = t / max(b.x, 0.001);
	if (f < 0.0 || f >= 1.0) { POSITION = vec4(2.0, 2.0, 2.0, 1.0); v_c = vec4(0.0); v_f = 1.0; }
	else {
		float k = a.y, e = k > 0.001 ? (1.0 - exp(-k * t)) / k : t;
		vec3 p = MODEL_MATRIX[3].xyz + vel * e;
		p.y += k > 0.001 ? (a.x / k) * e - a.x * t / k : -0.5 * a.x * t * t;
		float s = mix(b.y, b.z, f) * 0.5;
		vec4 c = VIEW_MATRIX * vec4(p, 1.0);
		float spin = fract(a.z * 7.31) * 6.283 + f * (fract(a.z * 3.7) - 0.5) * 2.0;
		vec2 q = VERTEX.xy; q = vec2(q.x * cos(spin) - q.y * sin(spin), q.x * sin(spin) + q.y * cos(spin));
#ifdef STREAK
		vec3 vn = vec3(vel.x, vel.y - a.x * t, vel.z) * exp(-k * t); vec3 vv = (VIEW_MATRIX * vec4(vn, 0.0)).xyz;
		vec2 dir = normalize(vv.xy + vec2(1e-4)); float len = 1.0 + min(length(vv.xy) * 0.22, 5.0);
		q = dir * VERTEX.x * len + vec2(-dir.y, dir.x) * VERTEX.y;
#endif
		c.xy += q * s;
		v_c = COLOR; v_f = f;
		v_c.a *= FADE;
		v_c.a *= smoothstep(s + 0.3, 3.0 * s + 0.9, -c.z);        // a cloud that would fill the screen is let through
		POSITION = PROJECTION_MATRIX * c;
	}
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
#ifdef STREAK
	float a = max(0.0, 1.0 - d); a *= a;
	ALBEDO = v_c.rgb * v_c.a * a;
#else
	float a = smoothstep(1.0, 0.1, d);
	ALBEDO = v_c.rgb;
	ALPHA = a * v_c.a;
#endif
}
