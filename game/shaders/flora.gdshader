// Trees, bushes and grass: alpha-tested cards from one atlas. Instance colour = tint, instance custom = (cell x, cell y, sway, phase)
// for plain cards; 3D trees carry their own UVs and leave the cell at zero.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
//DEFINES
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/fog.gdshaderinc"
uniform sampler2D t_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 back_light = vec3(0.0);
varying vec3 v_tint;

void vertex() {
	v_tint = COLOR.rgb;
	UV += INSTANCE_CUSTOM.xy;
	float a = TIME * 1.7 + INSTANCE_CUSTOM.w * 6.283 + MODEL_MATRIX[3].x * 0.31 + MODEL_MATRIX[3].z * 0.23;
	float k = INSTANCE_CUSTOM.z * COLOR.a;            // mesh alpha: how free this vertex is to move
	VERTEX.x += sin(a) * k;
	VERTEX.z += cos(a * 0.8) * k * 0.7;
	NORMAL = normalize(NORMAL);
	FOG_VERTEX((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec4 t = texture(t_atlas, UV);
	ALBEDO = min(t.rgb * v_tint * 1.3, vec3(1.0));
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) NORMAL = -NORMAL;
#ifdef TRANSLUCENT
	BACKLIGHT = back_light * t.rgb;
#endif
	FOG_FRAGMENT;
}
