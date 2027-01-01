// The whole sky of a level painted once into a panorama: scattering, clouds, ridges or a skyline, stars and moon. env = 1 paints
// the version used only for light and reflections, with coloured panels standing in for the neon of a city.
shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://shaders/common.gdshaderinc"
uniform int env = 0;
uniform int night = 0;
uniform int back = 0;                 // 0 open horizon, 1 ridges, 2 mesas, 3 skyline
uniform float gain = 1.0;             // exposure
uniform vec3 sun = vec3(0.0, 1.0, 0.0);
uniform vec3 beta_r; uniform vec3 beta_m; uniform float sun_e; uniform float mie_g = 0.8;
uniform vec3 zenith; uniform vec3 horizon; uniform vec3 glow;
uniform vec3 cloud_lit; uniform vec3 cloud_dark; uniform vec3 sun_col; uniform vec4 cloud = vec4(0.1, 0.4, 0.9, 1.0);   // cover, softness, alpha, scale
uniform vec3 haze; uniform float haze_k = 1.0;
uniform vec3 ground = vec3(0.1);
uniform vec3 hemi = vec3(0.0);
uniform vec3 ridge0; uniform vec3 ridge1; uniform vec3 ridge2;
uniform float seed = 1.0;
uniform float stars = 1.0;
uniform float day_k = 1.0;            // how bright the sky looks; the light it gives stays

float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1, 0)), f.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 6; i++) { s += a * vn(p); p = p * 2.03 + 17.1; a *= 0.5; } return s; }

// the same round the compass: x repeats after `per`
float vp(vec2 p, float per) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); float a = mod(i.x, per), b = mod(i.x + 1.0, per);
	return mix(mix(hash12(vec2(a, i.y)), hash12(vec2(b, i.y)), f.x), mix(hash12(vec2(a, i.y + 1.0)), hash12(vec2(b, i.y + 1.0)), f.x), f.y); }
float fp(vec2 p, float per) { float a = 0.5, s = 0.0; for (int i = 0; i < 4; i++) { s += a * vp(p, per); p *= 2.0; per *= 2.0; p.y += 9.7; a *= 0.5; } return s / 0.94; }

vec3 day(vec3 d) {
	float za = acos(clamp(d.y, 0.0, 1.0)), inv = 1.0 / (cos(za) + 0.15 * pow(93.885 - degrees(za), -1.253));
	vec3 fex = exp(-(beta_r * 8.4e3 * inv + beta_m * 1.25e3 * inv));
	float c = dot(d, sun), rp = 0.0596831 * (1.0 + pow(c * 0.5 + 0.5, 2.0)), g2 = mie_g * mie_g;
	float mp = 0.0795775 * (1.0 - g2) / pow(1.0 - 2.0 * mie_g * c + g2, 1.5);
	vec3 s = sun_e * (beta_r * rp + beta_m * mp) / (beta_r + beta_m);
	vec3 lin = pow(s * (1.0 - fex), vec3(1.5));
	lin *= mix(vec3(1.0), sqrt(s * fex), clamp(pow(1.0 - sun.y, 5.0), 0.0, 1.0));
	vec3 l0 = 0.1 * fex + sun_e * 19000.0 * fex * smoothstep(0.99990, 0.99996, c);
	return pow((lin + l0) * 0.04 + vec3(0.0, 0.0003, 0.00075), vec3(1.0 / 2.4));
}

float ridge(float a, float k, float mesa) {
	float s = 0.0, w = 1.0;
	for (float i = 0.0; i < 9.0; i += 1.0) { float n = 1.0 + floor(hash11(seed + k * 31.0 + i * 3.1) * (4.0 + i * 3.0)); s += w * sin(TAU * n * a + hash11(seed * 1.7 + k * 17.0 + i) * TAU); w *= 0.62; }
	return mix(s, floor(s * 2.2 + 0.5) / 2.2, mesa);
}

void fragment() {
	float az = (UV.x - 0.5) * TAU, th = UV.y * PI;
	vec3 d = vec3(sin(az) * sin(th), cos(th), -cos(az) * sin(th)), col;
	float h = max(d.y, 0.0);
	if (night == 1) {
		col = mix(horizon, zenith, smoothstep(0.0, 0.55, h)) + glow * exp(-h * 7.0);
		vec2 sp = vec2(az, th) * 90.0; vec2 id = floor(sp); vec2 q = fract(sp) - 0.5 - (hash22(id) - 0.5) * 0.7;
		float st = step(0.986, hash12(id + 7.0)) * smoothstep(0.09, 0.0, length(q * vec2(max(sin(th), 0.2), 1.0)));
		col += st * stars * vec3(0.8, 0.88, 1.0) * smoothstep(0.08, 0.4, h) * (0.4 + hash12(id) * 1.2);
		float md = distance(d, sun);
		col += (smoothstep(0.034, 0.031, md) * (0.75 + 0.35 * fbm(d.xy * 40.0)) * 2.2 + 0.10 * exp(-md * 9.0) + 0.05 * exp(-md * 2.6)) * sun_col;
	} else col = day(d) * (env == 1 ? 1.0 : day_k);
	// clouds
	if (d.y > 0.004) {
		vec2 p = d.xz / (d.y + 0.09) * cloud.w + seed * 3.7;
		float n = fbm(p), dens = smoothstep(cloud.x + 0.5, cloud.x + 0.5 + cloud.y, n);
		float n2 = fbm(p + normalize(sun.xz + vec2(1e-4)) * 0.16), sh = clamp((n - n2) * 3.2 + 0.55, 0.0, 1.0);
		vec3 cc = mix(cloud_dark, cloud_lit, sh) + sun_col * pow(max(dot(d, sun), 0.0), 10.0) * (1.0 - dens * 0.55) * (night == 1 ? 0.0 : 1.0);
		col = mix(col, cc, dens * cloud.z * smoothstep(0.004, 0.2, d.y));
	}
	// haze gathers at the horizon and swallows the edge of the world
	col = mix(col, haze, exp(-h * 16.0) * haze_k);
	float el = asin(clamp(d.y, -1.0, 1.0)), aa = fwidth(el);
	if (back == 1 || back == 2) {
		float from = sign(sin(atan(sun.x, -sun.z) - az));            // which flank the sun is on
		for (float k = 0.0; k < 3.0; k += 1.0) {
			float top = (0.088 - k * 0.026) + ridge(UV.x, k, back == 2 ? 0.8 : 0.0) * (0.034 - k * 0.008), slope = ridge(UV.x + 0.0015, k, 0.0) - ridge(UV.x - 0.0015, k, 0.0);
			float rough = fp(vec2(UV.x * 160.0, el * 130.0 + k * 31.0), 160.0), fine = vp(vec2(UV.x * 1400.0, k * 5.0), 1400.0);
			if (back == 1) top += (fine - 0.5) * 0.0026 * (1.0 + k);                                  // trees along the crest
			vec3 rc = k < 0.5 ? ridge0 : k < 1.5 ? ridge1 : ridge2;
			rc *= mix(0.72, 1.22, smoothstep(-0.05, 0.05, slope * from * 1.6 + (rough - 0.5) * 0.14));
			rc *= back == 2 ? 0.8 + 0.4 * smoothstep(0.3, 0.7, vp(vec2(UV.x * 20.0, el * 620.0 + rough * 3.0), 20.0)) : 0.78 + 0.44 * rough;
			col = mix(col, mix(rc, haze, 0.55 * exp(-max(el, 0.0) * 34.0) + 0.16 * (1.0 - k * 0.5)), smoothstep(top + aa, top - aa, el));
		}
	} else if (back == 3) {
		for (float k = 0.0; k < 3.0; k += 1.0) {
			float cols = 210.0 - k * 50.0, x = UV.x * cols + k * 7.7, id = floor(x), f = fract(x), r = hash12(vec2(id, seed + k * 13.0)), r2 = hash12(vec2(id + 40.0, seed));
			float top = 0.03 + pow(r, 2.4) * (0.22 - k * 0.05) + 0.02 * k, in_b = step(0.04, f) * step(f, 0.96) * smoothstep(top + aa, top - aa, el);
			vec2 wc = vec2(f * (7.0 + floor(r2 * 6.0)), el * 420.0); vec2 wi = floor(wc), wf = fract(wc);
			float on = step(hash12(wi + id * 9.1 + k * 5.0), 0.3) * step(0.25, wf.x) * step(wf.x, 0.78) * step(0.3, wf.y) * step(wf.y, 0.8);
			vec3 wl = mix(vec3(1.0, 0.62, 0.28), vec3(0.6, 0.8, 1.0), step(0.75, hash12(wi + 3.0)));
			vec3 bc = mix(vec3(0.010, 0.009, 0.016), haze, 0.55 - 0.18 * k) + wl * on * (0.24 + 0.2 * k) * step(0.0, el);
			col = mix(col, bc, in_b);
		}
	}
	if (d.y < 0.0) col = mix(haze, ground, smoothstep(0.0, env == 1 ? 0.12 : 0.05, -d.y));
	if (env == 1) {
		col = min(col, vec3(6.0));
		if (back == 3) {
			// tall and soft: on wet asphalt a sign is a streak that runs towards you, not a picture of itself
			for (float k = 0.0; k < 2.0; k += 1.0) {
				float x = UV.x * (74.0 + 57.0 * k) + k * 3.3, id = floor(x), f = fract(x) - 0.5, r = hash12(vec2(id, seed + k));
				vec3 nc = 0.5 + 0.5 * cos(TAU * (hash12(vec2(id, 4.0 + k)) + vec3(0.0, 0.33, 0.67)));
				nc = mix(vec3(dot(nc, vec3(0.333))), nc, 0.62);
				float up = max(el, 0.0), tall = smoothstep(0.0, 0.05, el) * exp(-up * mix(3.2, 8.0, hash12(vec2(id, 9.0))));
				col += nc * nc * (0.4 + 2.2 * hash12(vec2(id, 21.0))) * tall * exp(-f * f * 26.0) * step(0.42, r);
			}
		}
		col += hemi * (d.y > 0.0 ? 1.0 : 0.45);
	}
	COLOR = vec4(col * gain, 1.0);
}
