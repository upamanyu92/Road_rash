// Soft light sprites facing the camera: lamp heads, neon, beacons, headlights. Instance custom = colour, brightness.
// They fade where they touch solid things only on tiers that can read the depth buffer cheaply, so here they just stay small.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
uniform float u_amount = 1.0;
varying vec4 v_c;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	c.z += min(0.6, s * 0.2);
	c.xy += VERTEX.xy * s;
	v_c = INSTANCE_CUSTOM;
	v_c.a *= u_amount * smoothstep(900.0, 60.0, -c.z);
	POSITION = PROJECTION_MATRIX * c;
}

void fragment() {
	float d = length(UV * 2.0 - 1.0), a = max(0.0, 1.0 - d);
	ALBEDO = v_c.rgb * v_c.a * (a * a * 0.55 + a * a * a * a * a * a * 1.6);
}
