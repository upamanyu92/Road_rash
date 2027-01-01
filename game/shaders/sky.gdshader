// Looks the baked panorama up; reflections and ambient light use the second one. The mist near the ground is laid over it live.
// Nothing here may be a uniform that changes while riding (or TIME, or POSITION): each change makes the engine work the light of the
// sky out again, a whole cube map with all its blurs, every frame. Global uniforms do not.
shader_type sky;
#include "res://shaders/fog.gdshaderinc"
uniform sampler2D t_sky : filter_linear, repeat_enable;
uniform sampler2D t_env : filter_linear, repeat_enable;
global uniform float fog_eye;         // height of the camera
void sky() {
	if (AT_CUBEMAP_PASS) COLOR = texture(t_env, SKY_COORDS).rgb;
	else {
		vec4 f = fog_sky(normalize(vec3(EYEDIR.x, max(EYEDIR.y, 0.0), EYEDIR.z)), vec3(0.0, fog_eye, 0.0));
		COLOR = mix(texture(t_sky, SKY_COORDS).rgb, f.rgb, f.a);
	}
}
