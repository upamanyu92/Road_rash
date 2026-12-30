// Terrain, shoulders and pavements. COLOR = square root of the linear base colour; alpha: 1 = open ground, 0 = gravel or slabs.
shader_type spatial;
//DEFINES
#ifndef WETGROUND
render_mode specular_disabled;
#endif
#include "res://shaders/common.gdshaderinc"
uniform sampler2D t_ground : filter_linear_mipmap_anisotropic, repeat_enable;     // R grass, G sand, B slabs, A loose gravel
uniform sampler2D t_noise : filter_linear_mipmap, repeat_enable;
uniform vec4 kind = vec4(1.0, 0.0, 0.0, 0.0);
uniform vec4 edge_kind = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec3 lamp = vec3(0.0);
uniform float wet = 0.0;
varying vec3 v_col;
varying float v_open;
varying vec3 v_wp;
varying vec2 rd;

void vertex() {
	v_col = COLOR.rgb * COLOR.rgb;
	v_open = COLOR.a;
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rd = UV;
}

void fragment() {
	vec4 a = texture(t_ground, v_wp.xz / 4.5), b = texture(t_ground, v_wp.zx / 21.0 + 0.31);
	vec4 far = texture(t_noise, v_wp.xz / 160.0);
	float da = dot(a, kind), db = dot(b, kind), ea = dot(a, edge_kind);
	float d = mix(ea * (0.7 + 0.6 * dot(b, edge_kind)), da * (0.45 + 0.85 * db), v_open) * (0.72 + 0.56 * far.r) * 1.5;
	vec3 col = v_col * d;
	float rough = 0.95 - 0.12 * d;
#ifdef WETGROUND
	float pool = smoothstep(0.52, 0.6, far.g + 0.2 * (b.a - 0.5));
	col *= mix(1.0, 0.5, wet);
	rough = mix(rough, mix(0.45, 0.06, pool), wet);
#endif
#ifdef WETGROUND
#define RELIEF 0.012
#else
#define RELIEF 0.05
#endif
#ifdef NORMALS
	vec2 e = vec2(dFdx(d), dFdy(d));
	vec3 dpx = dFdx(VERTEX), dpy = dFdy(VERTEX), r1 = cross(dpy, NORMAL), r2 = cross(NORMAL, dpx);
	float det = dot(dpx, r1);
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * (e.x * r1 + e.y * r2) * RELIEF * clamp(1.0 + VERTEX.z / 40.0, 0.0, 1.0));
#endif
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
#ifdef LAMPS
	EMISSION = col * lamp * lamp_diffuse(rd, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz * vec3(0.0, 1.0, 0.0) + vec3(0.0, 0.0001, 0.0))) * step(abs(rd.x), 13.0);
#endif
}
