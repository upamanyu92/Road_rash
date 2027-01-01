// Terrain, shoulders and pavements. COLOR = square root of the linear base colour; alpha: 1 = open ground, 0 = gravel or slabs.
// UV.x = metres right of the centre line on shoulders and pavements, 40 on side streets, 99 on open ground.
shader_type spatial;
//DEFINES
#ifndef WETGROUND
render_mode specular_disabled;
#endif
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/fog.gdshaderinc"
uniform sampler2DArray t_mats : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_noise : filter_linear_mipmap, repeat_enable;
uniform vec2 open_mat = vec2(6.0, 1.8);             // layer and tile size of open ground
uniform vec2 edge_mat = vec2(5.0, 1.2);             // ... and of the strip beside the road
uniform vec3 rock = vec3(0.2);
uniform vec3 lamp = vec3(0.0);
uniform float wet = 0.0;
uniform float bright = 1.0;
varying vec3 v_col;
varying float v_open;
varying vec3 v_wp;
varying vec2 rd;

void vertex() {
	v_col = COLOR.rgb * COLOR.rgb;
	v_open = COLOR.a;
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rd = UV;
	FOG_VERTEX(v_wp);
}

void fragment() {
	bool street = rd.x > 30.0 && rd.x < 60.0;
	// slabs are laid along the kerb; everything else just lies there
	vec2 q = abs(rd.x) < 13.5 ? rd : v_wp.xz;
	vec4 far = texture(t_noise, v_wp.xz / 160.0), mid = texture(t_noise, v_wp.xz / 23.0);
	vec4 m = v_open > 0.5 ? texture(t_mats, vec3(v_wp.xz / open_mat.y, open_mat.x)) : texture(t_mats, vec3(street ? v_wp.xz / T_GRAVEL : q / edge_mat.y, street ? M_GRAVEL : edge_mat.x));
	vec3 base = v_col;
	float blend = 1.0;
	if (v_open > 0.02 && v_open < 0.98) {           // shoulder: gravel runs out into the grass where the ground is high
		vec4 o = v_open > 0.5 ? texture(t_mats, vec3(q / edge_mat.y, edge_mat.x)) : texture(t_mats, vec3(v_wp.xz / open_mat.y, open_mat.x));
		float k = smoothstep(0.35, 0.65, (v_open > 0.5 ? 1.0 - v_open : v_open) + (o.a - m.a) * 0.9 + (mid.b - 0.5) * 0.5);
		m = mix(m, o, k);
	}
	float rough = m.b;
#ifdef STEEP
	// bare rock where it is too steep for soil
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz; float cliff = smoothstep(0.86, 0.74, up.y + (mid.r - 0.5) * 0.16) * step(60.0, rd.x);
	if (cliff > 0.01) {
		vec2 c = (abs(up.x) > abs(up.z) ? v_wp.zy : v_wp.xy) * vec2(1.0, -1.0); vec4 r = texture(t_mats, vec3(c / vec2(7.0, 5.0), M_ROCK));
		if (cliff > 0.5) q = c;
		m = mix(m, r, cliff); base = mix(base, rock, cliff);
	}
#endif
	float d = m.a * 1.25 * (0.66 + 0.5 * far.r + 0.3 * mid.g);
	vec3 col = base * d * mix(1.0, 1.1 * bright, v_open);
	col = mix(col, col * vec3(1.12, 1.0, 0.72), v_open * smoothstep(0.45, 0.75, far.g));                  // drier patches
	vec2 s = slope_of(m);
#ifdef WETGROUND
	float pool = smoothstep(0.53, 0.6, far.g + 0.3 * (mid.r - 0.5) - 0.25 * (m.a - 0.7)) * (1.0 - v_open * 0.6), damp = wet * (1.0 - 0.35 * v_open);
	col *= mix(1.0, 0.48, damp);
	rough = mix(rough, mix(0.42, 0.05, pool), damp);
	s *= 1.0 - 0.9 * pool * wet;
#endif
#ifdef NORMALS
	s *= clamp(1.2 + VERTEX.z / 90.0, 0.0, 1.0) * 0.75;
	NORMAL = bend(NORMAL, dFdx(VERTEX), dFdy(VERTEX), dFdx(q), dFdy(q), s);
#endif
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
#ifdef LAMPS
	EMISSION = col * lamp * lamp_light(vec3(rd.x, 0.15, rd.y), vec3(0.0, 1.0, 0.0)) * step(abs(rd.x), 13.0);
#endif
	FOG_FRAGMENT;
}
