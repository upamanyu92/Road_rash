// The road surface. UV = metres right of the centre line, metres along (wrapped every 120 m so the numbers stay small).
shader_type spatial;
//DEFINES
#ifdef GLINT
stencil_mode write, 2;
#endif
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/fog.gdshaderinc"
uniform sampler2D t_asphalt : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_wear : filter_linear_mipmap_anisotropic, repeat_enable;       // R tone, G paint life, BA slope of cracks, seams and patches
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
	FOG_VERTEX(v_wp);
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
	for (float k = 0.0; k < 3.0; k += 1.0) {
		vec2 g = p * (2.2 + 1.3 * k) + k * 7.3, id = floor(g), f = fract(g) - 0.5; vec2 h = hash22(id + k * 17.0);
		float life = fract(t * (1.1 + h.x) + h.y), r = life * 0.48; vec2 d = f - (h - 0.5) * 0.3; float l = length(d);
		n += d / max(l, 1e-3) * sin((l - r) * 42.0) * smoothstep(0.09, 0.0, abs(l - r)) * (1.0 - life);
	}
	return n;
}
#endif

void fragment() {
	vec2 p = rd; float ax = abs(p.x), aa = max(fwidth(p.x), 0.002);
	vec4 a = texture(t_asphalt, p / T_ASPHALT);
	vec4 w = texture(t_wear, vec2(p.x / 11.0 + 0.5, p.y / 30.0));
	vec4 big = texture(t_noise, vec2(p.x / 15.0 + 0.4, p.y / 60.0));
	vec4 far = texture(t_noise, v_wp.xz / 97.0);
	float rut = (abs(ax - 2.75) - 0.79) / 0.42, oil = (ax - 2.75) / 0.27, tar = smoothstep(0.55, 0.15, w.r);
	rut = exp(-rut * rut); oil = exp(-oil * oil);
	vec3 col = base * (a.a * 1.25) * (0.66 + 0.5 * big.r + 0.24 * far.r) * w.r;
	float rough = a.b - 0.1 * rut - 0.2 * oil - 0.25 * tar;
	col *= 1.0 - 0.16 * rut - 0.26 * oil * (0.5 + big.g);
	float relief = 1.0 - 0.35 * rut - 0.5 * tar;

	// paint: solid white edge lines, dashed yellow centre line, broken at junctions by the crossings
	float jd = abs(p.y - junction.x), open = step(jd, junction.y + 4.6);
	float white = band(ax - 5.08, 0.08, aa) * (1.0 - open);
	float along = max(fwidth(p.y), 0.002), dash = abs(mod(p.y, 12.0) - 2.0);
	float yellow = band(p.x, 0.08, aa) * smoothstep(2.0 + along, 2.0 - along, dash) * (1.0 - open);
	float cw = jd - junction.y - 2.1;                                     // zebra crossings either side of the cross street
	white = max(white, step(0.5, junction.y) * smoothstep(1.4 + along, 1.4 - along, abs(cw)) * smoothstep(0.24 + aa, 0.24 - aa, abs(mod(p.x + 0.5, 1.0) - 0.5)) * step(ax, 5.0));
	float life = smoothstep(0.18, 0.5, w.g + 0.5 * (a.a - 0.68));
	float pt = (white + yellow) * life;
	vec3 pc = mix(vec3(0.62, 0.61, 0.57), vec3(0.72, 0.4, 0.035), step(white, yellow)) * (0.62 + 0.38 * w.g);
	col = mix(col, pc * (0.7 + 0.4 * a.a), pt * 0.92);
	rough = mix(rough, 0.55, pt);
	relief *= 1.0 - 0.6 * pt;

	// the edge crumbles into the shoulder
	float e = smoothstep(5.0, 5.5, ax + (big.b - 0.5) * 0.7) * (1.0 - open * step(0.5, junction.y));
	col = mix(col, gravel * (a.a * 1.25), e * EDGE);
	vec3 emit = vec3(0.0), n = vec3(0.0, 1.0, 0.0);
	vec2 s1 = slope_of(a), s2 = (w.ba * 2.0 - 1.0) * 0.8;

#ifdef WET
	float f = puddle(p) + (far.g - 0.5) * 0.06 - dot(s2, s2) * 0.3;
	float pud = smoothstep(level - 0.012, level + 0.03, f), rim = smoothstep(level - 0.07, level, f), film = wet * (0.62 + 0.38 * max(rut, oil));
	col *= mix(1.0, 0.42, max(film, rim * wet));
	rough = mix(rough, 0.26 + 0.12 * (1.0 - rim), film);
	col = mix(col, col * 0.5 + vec3(0.0012, 0.0014, 0.0016), pud);
	rough = mix(rough, 0.03, pud * min(1.0, wet * 1.3));
	relief *= (1.0 - 0.6 * film) * (1.0 - pud);
	vec2 rip = vec2(0.0);
#ifdef RIPPLES
	if (rim > 0.01 && VERTEX.z > -30.0) rip = ripples(p, TIME) * 0.15 * raining * max(pud, rim * 0.5) * smoothstep(-30.0, -12.0, VERTEX.z);
#endif
	SPECULAR = 0.5;
#else
	SPECULAR = 0.35;
#endif

#ifdef NORMALS
	vec2 sl = s1 * relief * 0.8;
#ifdef WET
	sl += s2 * (1.0 - 0.9 * pud) + rip;
#else
	sl += s2;
#endif
	NORMAL = normalize(NORMAL - TANGENT * sl.x - BINORMAL * sl.y);
	n = normalize(vec3(-sl.x, 1.0, -sl.y));
#endif

#ifdef LAMPS
	emit += col * lamp * lamp_light(vec3(p.x, 0.0, p.y), n);
#ifdef WET
	vec3 v = vec3(dot(VIEW, TANGENT), max(n.y * 0.02, dot(VIEW, NORMAL)), dot(VIEW, BINORMAL));
	float fr = 0.04 + 0.96 * pow(1.0 - clamp(v.y, 0.0, 1.0), 5.0);
	emit += lamp * lamp_streak(p, normalize(mix(vec3(0.0, 1.0, 0.0), n, 0.5)), v, mix(60.0, 900.0, pud)) * (0.05 + 0.6 * fr) * mix(0.35, 1.4, pud) * wet;
#endif
#endif

#ifdef MIRROR
	{
		// Standing water shows the picture as it is, bent by ripples. The wet film between the stones only smears it: a rough
		// surface seen at a low angle stretches every light towards you, so the picture is gathered up and down the screen.
		vec2 uv = vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y);
#ifdef WET
		float near = clamp(6.0 / -VERTEX.z, 0.06, 1.0), m = mirror_on * max(pud, film * 0.92);
		vec3 sharp = texture(t_mirror, uv + rip * 0.06 + s2 * vec2(-0.02, 0.05) * near).rgb, soft = vec3(0.0);
		if (pud < 0.99) {
			vec2 q = uv + (s1 * 0.018 + s2 * 0.05) * near; float sum = 0.0;
			for (float i = 0.0; i < MTAPS; i += 1.0) {
				float t = (i + 0.5) / MTAPS * 2.0 - 1.0, k = 1.0 - t * t * 0.8;
				soft += min(texture(t_mirror, q + vec2(t * 0.006, t * abs(t) * 0.17) * (0.25 + 0.75 * near)).rgb, vec3(4.0)) * k; sum += k;
			}
			soft /= sum;
		}
		RADIANCE = vec4(mix(soft * 2.4, sharp * 1.15, pud), m);
#endif
	}
#endif
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.03, 1.0);
	EMISSION = emit;
	FOG_FRAGMENT;
}
