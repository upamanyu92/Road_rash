// Tiling material textures, baked once on the first launch (core/texlab.gd) and cached.
// RG = surface normal, B = roughness, A = brightness of the base colour, except mode 0 which is four plain noises.
shader_type canvas_item;
render_mode blend_disabled, unshaded;
uniform int mode = 0;
uniform float size = 512.0;

float h1(vec2 p, vec2 per) { p = mod(p, per); vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec2 h2(vec2 p, vec2 per) { return vec2(h1(p, per), h1(p + 71.7, per + 0.0)); }
float vn(vec2 p, vec2 per) {
	vec2 i = floor(p), f = fract(p); f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(h1(i, per), h1(i + vec2(1, 0), per), f.x), mix(h1(i + vec2(0, 1), per), h1(i + vec2(1, 1), per), f.x), f.y);
}
float fbm(vec2 uv, vec2 per, int oct) {
	float a = 0.5, s = 0.0, n = 0.0;
	for (int i = 0; i < oct; i++) { s += a * vn(uv * per + float(i) * 17.0, per); n += a; a *= 0.5; per *= 2.0; }
	return s / n;
}
// nearest and second nearest feature point, and that cell's random number
vec3 cells(vec2 uv, vec2 per) {
	vec2 p = uv * per, i = floor(p), f = fract(p); vec3 o = vec3(9.0, 9.0, 0.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y)); vec2 c = mod(i + g, per);
		vec2 r = g + vec2(h1(c, per), h1(c + 37.0, per + 91.0)) * 0.86 + 0.07 - f; float d = length(r);
		if (d < o.x) { o.y = o.x; o.x = d; o.z = h1(c + 5.0, per + 13.0); } else if (d < o.y) o.y = d;
	}
	return o;
}

// height in x, roughness in y, brightness in z
vec3 asphalt(vec2 uv) {
	vec3 a = cells(uv, vec2(58.0)), b = cells(uv + 0.31, vec2(118.0));
	float st = smoothstep(0.52, 0.12, a.x) * (0.55 + 0.45 * a.z), fi = smoothstep(0.55, 0.15, b.x) * (0.4 + 0.6 * b.z);
	float worn = fbm(uv, vec2(5.0), 4), h = st * 0.62 + fi * 0.3 + 0.12 * vn(uv * 256.0, vec2(256.0));
	h *= mix(0.55, 1.0, smoothstep(0.3, 0.7, worn));
	float br = 0.88 + 0.26 * (a.z - 0.5) * st + 0.2 * (b.z - 0.5) * fi + 0.16 * (worn - 0.5);
	return vec3(h, 0.94 - 0.16 * st - 0.1 * (1.0 - smoothstep(0.35, 0.65, worn)), br);
}
vec3 brick(vec2 uv) {
	vec2 n = vec2(8.0, 24.0), p = uv * n; p.x += 0.5 * mod(floor(p.y), 2.0);
	vec2 id = mod(floor(p), n), f = fract(p), px = vec2(0.24, 0.0725);
	float wob = (fbm(uv, vec2(24.0), 3) - 0.5) * 0.006;
	vec2 e = min(f, 1.0 - f) * px + wob; float d = min(e.x, e.y), body = smoothstep(0.0035, 0.0085, d);
	float r = h1(id, n), grain = fbm(uv, vec2(64.0), 3), pit = smoothstep(0.62, 0.75, vn(uv * 200.0, vec2(200.0)));
	float h = body * (0.72 + 0.16 * r + 0.2 * (grain - 0.5)) - 0.12 * pit * body + (1.0 - body) * 0.22 * grain;
	return vec3(h, mix(0.95, 0.74 + 0.16 * r + 0.1 * grain, body), mix(0.74 + 0.1 * grain, 0.84 + 0.34 * (r - 0.35) + 0.2 * (grain - 0.5), body));
}
vec3 leather(vec2 uv) {
	vec3 a = cells(uv, vec2(26.0)), b = cells(uv + 0.17, vec2(52.0));
	float crease = smoothstep(0.0, 0.34, a.y - a.x), fine = smoothstep(0.0, 0.3, b.y - b.x), wr = abs(fbm(uv, vec2(3.0, 5.0), 4) - 0.5) * 2.0;
	float h = crease * 0.7 + fine * 0.25 * crease + smoothstep(0.0, 0.12, wr) * 0.3;
	return vec3(h, 0.66 - 0.2 * crease + 0.14 * fbm(uv + 0.5, vec2(6.0), 3), 0.84 + 0.16 * crease * (0.8 + 0.4 * a.z));
}
vec3 paint(vec2 uv) {
	float peel = fbm(uv, vec2(22.0), 2), dust = fbm(uv + 0.4, vec2(3.0), 5), flake = h1(floor(uv * size), vec2(size));
	float swirl = smoothstep(0.93, 1.0, sin((uv.x * 3.0 + uv.y * 5.0 + fbm(uv, vec2(4.0), 3) * 1.6) * 88.0)) * smoothstep(0.55, 0.75, dust);
	return vec3(peel * 0.35, 0.5 + 0.34 * (dust - 0.5) * 2.0 + 0.22 * swirl, 0.94 + 0.12 * step(0.86, flake));
}
vec3 surf(vec2 uv) { return mode == 1 ? asphalt(uv) : mode == 2 ? brick(uv) : mode == 3 ? leather(uv) : paint(uv); }

void fragment() {
	vec2 uv = UV;
	if (mode == 0) {           // puddle field, drifting mist, grit, clods
		vec3 c = cells(uv, vec2(24.0));
		COLOR = vec4(fbm(uv, vec2(6.0), 5), fbm(uv + 0.37, vec2(4.0), 6), vn(uv * 128.0, vec2(128.0)) * 0.5 + h1(floor(uv * size), vec2(size)) * 0.5, smoothstep(0.0, 0.5, c.y - c.x));
	} else if (mode == 5) {    // ground detail: grass, sand, concrete, loose gravel
		float g = 0.0; for (int i = 0; i < 3; i++) { vec2 q = uv * vec2(90.0, 14.0) + float(i) * 3.7; q.x += sin(uv.y * TAU * float(2 + i)) * 1.4; g = max(g, vn(vec2(q.x, q.y), vec2(90.0, 14.0)) * (0.6 + 0.4 * h1(floor(uv * 14.0) + float(i), vec2(14.0)))); }
		float cl = fbm(uv, vec2(5.0), 5), rip = 0.5 + 0.5 * sin((uv.y * 18.0 + fbm(uv, vec2(3.0), 4) * 3.0) * TAU);
		vec3 st = cells(uv, vec2(40.0)); vec2 sl = abs(fract(uv * 4.0) - 0.5); float joint = smoothstep(0.494, 0.488, max(sl.x, sl.y));
		COLOR = vec4(0.45 + 0.4 * g + 0.3 * (cl - 0.5), 0.62 + 0.16 * rip + 0.3 * (cl - 0.5) + 0.12 * (h1(floor(uv * size), vec2(size)) - 0.5),
			(0.74 + 0.24 * (cl - 0.5) + 0.1 * (h1(floor(uv * size), vec2(size)) - 0.5)) * mix(0.55, 1.0, joint), 0.5 + 0.5 * smoothstep(0.55, 0.1, st.x) * (0.5 + 0.7 * st.z));
	} else {
		float e = 1.0 / size; vec3 s = surf(uv);
		float hx = surf(uv + vec2(e, 0.0)).x - surf(uv - vec2(e, 0.0)).x, hy = surf(uv + vec2(0.0, e)).x - surf(uv - vec2(0.0, e)).x;
		float k = mode == 1 ? 1.5 : mode == 2 ? 2.2 : mode == 3 ? 1.5 : 1.0;
		vec3 n = normalize(vec3(-hx * k, hy * k, 0.42));
		COLOR = vec4(n.xy * 0.5 + 0.5, clamp(s.y, 0.0, 1.0), clamp(s.z * 0.8, 0.0, 1.0));      // brightness 1.0 is stored as 0.8
	}
}
