// Paint on the road: nudged towards the camera so it never flickers against the surface.
shader_type spatial;
uniform sampler2D t_print : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec4 v_tint;
void vertex() {
	UV = INSTANCE_CUSTOM.xy + UV * INSTANCE_CUSTOM.zw;
	v_tint = COLOR;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z += 0.00004 * POSITION.w;
}
void fragment() {
	ALBEDO = texture(t_print, UV).rgb * v_tint.rgb;
	ROUGHNESS = 0.6;
	SPECULAR = 0.4;
}
