// Four tiling noises in one texture, baked once on the first launch (core/texlab.gd) and cached: puddle field, drifting mist, grit, clods.
shader_type canvas_item;
render_mode blend_disabled, unshaded;
uniform float size = 512.0;

float h1(vec2 p, vec2 per) { p = mod(p, per); vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vn(vec2 p, vec2 per) {
	vec2 i = floor(p), f = fract(p); f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(h1(i, per), h1(i + vec2(1, 0), per), f.x), mix(h1(i + vec2(0, 1), per), h1(i + vec2(1, 1), per), f.x), f.y);
}
float fbm(vec2 uv, vec2 per, int oct) {
	float a = 0.5, s = 0.0, n = 0.0;
	for (int i = 0; i < oct; i++) { s += a * vn(uv * per + float(i) * 17.0, per); n += a; a *= 0.5; per *= 2.0; }
	return s / n;
}
vec2 cells(vec2 uv, vec2 per) {
	vec2 p = uv * per, i = floor(p), f = fract(p), o = vec2(9.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y)), c = mod(i + g, per);
		float d = length(g + vec2(h1(c, per), h1(c + 37.0, per + 91.0)) * 0.86 + 0.07 - f);
		if (d < o.x) { o.y = o.x; o.x = d; } else if (d < o.y) o.y = d;
	}
	return o;
}

void fragment() {
	vec2 uv = UV, c = cells(uv, vec2(24.0));
	COLOR = vec4(fbm(uv, vec2(6.0), 5), fbm(uv + 0.37, vec2(4.0), 6), vn(uv * 128.0, vec2(128.0)) * 0.5 + h1(floor(uv * size), vec2(size)) * 0.5, smoothstep(0.0, 0.5, c.y - c.x));
}
