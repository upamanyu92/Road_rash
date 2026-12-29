// Looks the baked panorama up; reflections and ambient light use the second one.
shader_type sky;
uniform sampler2D t_sky : filter_linear, repeat_enable;
uniform sampler2D t_env : filter_linear, repeat_enable;
void sky() {
	if (AT_CUBEMAP_PASS) COLOR = texture(t_env, SKY_COORDS).rgb;
	else COLOR = texture(t_sky, SKY_COORDS).rgb;
}
