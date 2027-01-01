// Light from a shop window lying on the pavement in front of it: v = 0 at the wall. Instance colour = light, a = how much.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
//DEFINES
#include "res://shaders/common.gdshaderinc"
uniform sampler2DArray t_mats : filter_linear_mipmap, repeat_enable;
varying vec4 v_c;
varying vec2 v_m;

void vertex() {
	v_c = COLOR;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_m = wp.xz;
	v_c.a *= smoothstep(240.0, 90.0, distance(wp, CAMERA_POSITION_WORLD));
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z += 0.00004 * POSITION.w;
}

void fragment() {
	float x = abs(UV.x * 2.0 - 1.0), open = mix(0.62, 1.0, UV.y);               // the patch widens away from the glass
	float a = smoothstep(open, open - 0.45 - 0.3 * UV.y, x) * pow(1.0 - UV.y, 1.6) * smoothstep(0.0, 0.06, UV.y);
	ALBEDO = v_c.rgb * v_c.a * a * 0.9 * (0.6 + 0.5 * texture(t_mats, vec3(v_m / T_PAVING, M_PAVING)).a);
}
