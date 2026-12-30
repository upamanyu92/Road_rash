// The road surface. UV = metres right of the centre line, metres along (wrapped every 120 m so the numbers stay small).
shader_type spatial;
//DEFINES
#include "res://shaders/common.gdshaderinc"
uniform sampler2D t_asphalt : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_wear : filter_linear_mipmap_anisotropic, repeat_enable;       // R darkness, G paint life, B polish
uniform sampler2D t_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 base = vec3(0.062);
uniform vec3 gravel = vec3(0.25);
uniform vec3 lamp = vec3(0.0);
#ifdef WET
uniform float wet = 0.85;             // follows the rain squalls
uniform float level = 0.58;           // water level in the puddle field
uniform float raining = 1.0;
#endif
#ifdef MIRROR
uniform sampler2D t_mirror : filter_linear, repeat_disable;
uniform float mirror_on = 0.0;
#endif
instance uniform vec4 junction = vec4(-999.0, 0.0, 0.0, 0.0);       // centre and half width of a cross street, in UV metres
varying vec2 rd;
varying vec3 v_wp;

void vertex() {
	rd = UV;
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float band(float d, float half_w, float aa) { return smoothstep(half_w + aa, half_w - aa, abs(d)); }

#ifdef WET
float puddle(vec2 p) {                // the same field core/texlab.gd measures to set the level
	float a = texture(t_noise, vec2(p.x / 15.0, p.y / 40.0)).r, b = texture(t_noise, vec2(p.x / 6.0 + 0.31, p.y / 15.0 + 0.17)).g;
	float rut = (abs(abs(p.x) - 2.75) - 0.79) / 0.42, gut = clamp((abs(p.x) - 4.5) / 0.9, 0.0, 1.0);
	return a * 0.62 + b * 0.38 + 0.035 * exp(-rut * rut) + 0.05 * gut * gut;
}
#endif
#ifdef RIPPLES
vec2 ripples(vec2 p, float t) {
	vec2 n = vec2(0.0);
	for (float k = 0.0; k < 2.0; k += 1.0) {
		vec2 g = p * (k < 0.5 ? 2.6 : 4.1) + k * 7.3, id = floor(g), f = fract(g) - 0.5; vec2 h = hash22(id);
		float life = fract(t * (1.1 + h.x) + h.y), r = life * 0.48; vec2 d = f - (h - 0.5) * 0.3; float l = length(d);
		n += d / max(l, 1e-3) * sin((l - r) * 42.0) * smoothstep(0.09, 0.0, abs(l - r)) * (1.0 - life);
	}
	return n;
}
#endif

void fragment() {
	vec2 p = rd; float ax = abs(p.x), aa = max(fwidth(p.x), 0.002);
	vec4 a = texture(t_asphalt, p / 1.2);
	vec4 w = texture(t_wear, vec2(p.x / 11.0 + 0.5, p.y / 30.0));
	vec4 big = texture(t_noise, vec2(p.x / 15.0 + 0.4, p.y / 60.0));
	vec4 far = texture(t_noise, v_wp.xz / 97.0);
	float rut = (abs(ax - 2.75) - 0.79) / 0.42, oil = (ax - 2.75) / 0.27;
	rut = exp(-rut * rut); oil = exp(-oil * oil);
	vec3 col = base * (a.a * 1.25) * (0.66 + 0.5 * big.r + 0.24 * far.r) * w.r;
	float rough = a.b - 0.1 * rut - 0.2 * oil - 0.22 * w.b;
	col *= 1.0 - 0.16 * rut - 0.26 * oil * (0.5 + big.g);
	float relief = 1.0 - 0.35 * rut - 0.4 * w.b;

	// paint: solid white edge lines, dashed yellow centre line, broken at junctions by the crossings
	float jd = abs(p.y - junction.x), open = step(jd, junction.y + 4.6);
	float white = band(ax - 5.08, 0.08, aa) * (1.0 - open);
	float along = max(fwidth(p.y), 0.002), dash = abs(mod(p.y, 12.0) - 2.0);
	float yellow = band(p.x, 0.08, aa) * smoothstep(2.0 + along, 2.0 - along, dash) * (1.0 - open);
	float cw = jd - junction.y - 2.1;                                     // zebra crossings either side of the cross street
	white = max(white, step(0.5, junction.y) * smoothstep(1.4 + along, 1.4 - along, abs(cw)) * smoothstep(0.24 + aa, 0.24 - aa, abs(mod(p.x + 0.5, 1.0) - 0.5)) * step(ax, 5.0));
	float life = smoothstep(0.18, 0.5, w.g + 0.25 * (a.a - 0.7));
	float pt = (white + yellow) * life;
	vec3 pc = mix(vec3(0.62, 0.61, 0.57), vec3(0.72, 0.4, 0.035), step(white, yellow)) * (0.62 + 0.38 * w.g);
	col = mix(col, pc * (0.75 + 0.25 * a.a), pt * 0.92);
	rough = mix(rough, 0.6, pt);
	relief *= 1.0 - 0.6 * pt;

	// the edge crumbles into the shoulder
	float e = smoothstep(5.0, 5.5, ax + (big.b - 0.5) * 0.7) * (1.0 - open * step(0.5, junction.y));
	col = mix(col, gravel * (a.a * 1.25), e * EDGE);
	vec3 emit = vec3(0.0), n = vec3(0.0, 1.0, 0.0);
	vec2 nxy = (a.rg * 2.0 - 1.0);

#ifdef WET
	float f = puddle(p) + (far.g - 0.5) * 0.06;
	float pud = smoothstep(level - 0.012, level + 0.03, f), film = wet * (0.62 + 0.38 * max(rut, oil));
	col *= mix(1.0, 0.42, film);
	rough = mix(rough, 0.3, film);
	col = mix(col, col * 0.55, pud);
	rough = mix(rough, 0.035, pud * min(1.0, wet * 1.3));
	relief *= (1.0 - 0.55 * film) * (1.0 - pud);
	vec2 rip = vec2(0.0);
#ifdef RIPPLES
	if (pud > 0.01 && VERTEX.z > -26.0) rip = ripples(p, TIME) * 0.16 * raining * pud * smoothstep(-26.0, -12.0, VERTEX.z);
#endif
	SPECULAR = 0.5;
#else
	SPECULAR = 0.35;
#endif

#ifdef NORMALS
	vec2 tn = nxy * relief;
#ifdef WET
	tn += rip;
#endif
	NORMAL_MAP = vec3(tn * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	n = normalize(vec3(tn.x, 1.0, -tn.y));
#endif

#ifdef LAMPS
	emit += col * lamp * lamp_diffuse(p, n);
#ifdef WET
	vec3 v = vec3(dot(VIEW, TANGENT), dot(VIEW, NORMAL), dot(VIEW, BINORMAL));
	float fr = 0.04 + 0.96 * pow(1.0 - clamp(v.y, 0.0, 1.0), 5.0);
	emit += lamp * lamp_streak(p, normalize(mix(vec3(0.0, 1.0, 0.0), n, 0.5)), v, mix(60.0, 900.0, pud)) * (0.05 + 0.6 * fr) * mix(0.35, 1.4, pud) * wet;
#endif
#endif

#ifdef MIRROR
	{
		vec2 uv = vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y);
#ifdef WET
		uv += rip * 0.05 + nxy * relief * 0.03;
		float m = mirror_on * max(pud, film * 0.4);
#else
		float m = 0.0;
#endif
		if (m > 0.004) RADIANCE = vec4(texture(t_mirror, uv).rgb, m);
	}
#endif
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.03, 1.0);
	EMISSION = emit;
}
