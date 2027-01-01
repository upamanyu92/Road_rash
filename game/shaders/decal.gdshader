// Things lying on the road: paint cut from the print atlas, or (custom.x < 0) ironwork drawn here: 1 manhole cover, 2 gully grate.
// Nudged towards the camera so it never flickers against the surface.
shader_type spatial;
//DEFINES
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/fog.gdshaderinc"
uniform sampler2D t_print : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec4 v_tint;
varying flat float v_kind;
varying vec2 v_q;

void vertex() {
	v_kind = max(0.0, -INSTANCE_CUSTOM.x);
	v_q = UV * 2.0 - 1.0;
	UV = INSTANCE_CUSTOM.xy + UV * INSTANCE_CUSTOM.zw;
	v_tint = COLOR;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z += 0.00004 * POSITION.w;
	FOG_VERTEX((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	if (v_kind < 0.5) {
		ALBEDO = texture(t_print, UV).rgb * v_tint.rgb;
		ROUGHNESS = 0.6;
		SPECULAR = 0.4;
	} else {
		float aa = clamp(max(fwidth(v_q.x), fwidth(v_q.y)), 0.001, 0.5), fine = clamp(1.4 - aa * 9.0, 0.0, 1.0); vec2 s = vec2(0.0); float up = 1.0;
		if (v_kind < 1.5) {            // cast iron, a ring and rows of studs
			float r = length(v_q); if (r > 0.98) discard;
			vec2 c = (fract(v_q * 7.0) - 0.5) * 2.0; float stud = smoothstep(0.62, 0.42, max(abs(c.x), abs(c.y))) * step(r, 0.74);
			float ring = smoothstep(0.03 + aa, 0.03, abs(r - 0.83)); up = mix(0.72, mix(0.55, 1.0, max(stud, step(0.76, r))) * (1.0 - 0.75 * ring), fine);
			s = (c * step(0.42, max(abs(c.x), abs(c.y))) * step(r, 0.74)) * 0.45 * fine;
		} else {                       // bars over a black hole
			float b = abs(fract(v_q.y * 5.0) - 0.5) * 2.0, edge = max(abs(v_q.x), abs(v_q.y)); up = edge > 0.84 ? 0.95 : mix(0.4, smoothstep(0.5 - aa * 5.0, 0.5 + aa * 5.0, b), fine);
		}
		ALBEDO = vec3(0.075, 0.07, 0.066) * up;
		METALLIC = 0.55 * up;
		ROUGHNESS = 0.42;
#ifdef NORMALS
		vec3 dx = normalize(dFdx(VERTEX)), b = normalize(cross(NORMAL, dx)); dx = cross(b, NORMAL);
		NORMAL = normalize(NORMAL - dx * s.x - b * s.y);
#endif
	}
	FOG_FRAGMENT;
}
