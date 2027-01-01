// Soft contact shadow under wheels and bodies.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
uniform float u_dark = 0.62;
void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z += 0.00006 * POSITION.w;
}
void fragment() {
	vec2 q = abs(UV * 2.0 - 1.0);
	float d = length(max(q - vec2(0.35), 0.0)) / 0.65;
	ALBEDO = vec3(0.0);
	ALPHA = u_dark * smoothstep(1.0, 0.0, d);
}
