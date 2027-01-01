shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 col = vec3(1.0);
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = col * (1.0 - 0.35 * d * d);
	ALPHA = 1.0;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	if (d > 0.96) discard;
}
