// Light hanging in the air below a street lamp or ahead of a headlight. Each instance is a cone; for every pixel the line of sight is
// cut against it exactly, cut again where it meets something solid, and the light scattered along what is left is added up in closed
// form (the integral of 1 / distance squared to the lamp). No steps, no slices, and it looks right from inside as well.
// Local space: lamp at the origin, +Y along the beam. Instance custom = colour, strength.
shader_type spatial;
//DEFINES
#ifdef SOFT
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, shadows_disabled, cull_front, fog_disabled;
#else
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_back, fog_disabled;
#endif
uniform sampler2D t_noise : filter_linear_mipmap, repeat_enable;
#ifdef SOFT
uniform sampler2D t_depth : hint_depth_texture, repeat_disable, filter_nearest;
#endif
uniform vec3 cone = vec3(0.16, 3.1, 8.0);       // radius at the lamp, radius at the end, length
uniform float drift = 1.0;
varying vec4 v_c;
varying vec3 v_p;
varying flat vec3 v_o;

void vertex() {
	v_c = INSTANCE_CUSTOM;
	v_p = VERTEX;
	v_o = (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz) * mat3(MODEL_MATRIX[0].xyz, MODEL_MATRIX[1].xyz, MODEL_MATRIX[2].xyz);
}

void fragment() {
	float k = (cone.y - cone.x) / cone.z, k2 = k * k, back = cone.x / k;            // the cone's tip lies `back` behind the lamp
	vec3 d = normalize(v_p - v_o), o = v_o + vec3(0.0, back, 0.0);
	float a = d.x * d.x + d.z * d.z - k2 * d.y * d.y, b = o.x * d.x + o.z * d.z - k2 * o.y * d.y, c = o.x * o.x + o.z * o.z - k2 * o.y * o.y;
	a = abs(a) < 1e-5 ? 1e-5 : a;
	float q = b * b - a * c, t0 = 0.0, t1 = 400.0;
	if (q > 0.0) {
		q = sqrt(q); float r0 = (-b - q) / a, r1 = (-b + q) / a;
		if (a > 0.0) { t0 = max(t0, r0); t1 = min(t1, r1); }
		else if (d.y > 0.0) t0 = max(t0, r0);                       // a negative `a` swaps the roots
		else t1 = min(t1, r1);
	} else if (a > 0.0) t1 = -1.0;
	float y0 = (back - o.y) / d.y, y1 = (back + cone.z - o.y) / d.y;                // between lamp and end
	t0 = max(t0, min(y0, y1)); t1 = min(t1, max(y0, y1));
#ifdef SOFT
	vec4 s = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(t_depth, SCREEN_UV).r, 1.0);
	t1 = min(t1, s.z / s.w / -VIEW.z);
#endif
	if (t1 <= t0) discard;
	float along = dot(o, d), side = sqrt(max(dot(o, o) - along * along, 0.05));
	float sum = (atan((t1 + along) / side) - atan((t0 + along) / side)) / side;
	// brightness across and along the beam, and the mist in it, taken half way through
	float tm = (t0 + t1) * 0.5; vec3 m = o + d * tm; float rim = length(m.xz) / (k * max(m.y, 0.01)), far = clamp((m.y - back) / cone.z, 0.0, 1.0);
	rim = max(1.0 - rim * rim, 0.0);
	vec3 w = CAMERA_POSITION_WORLD + (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz * tm;
	float n1 = texture(t_noise, vec2(w.x + w.z, w.y) * vec2(0.045, 0.03) + vec2(TIME * 0.02, TIME * 0.05) * drift).g;
	float n2 = texture(t_noise, vec2(w.x - w.z, w.y) * vec2(0.13, 0.055) + vec2(-TIME * 0.035, TIME * 0.16) * drift).r;
	ALBEDO = v_c.rgb * v_c.a * sum * rim * rim * (1.0 - far * far) * (0.45 + 2.2 * n1 * n2);
}
