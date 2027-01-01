// Joins the two paintings of the worn road (core/paint.gd): R tone, G paint life, BA slope of cracks, seams and patches plus the
// gentle unevenness every road has. 11 x 30 m, slopes reach +-0.8.
shader_type canvas_item;
render_mode blend_disabled, unshaded;
uniform sampler2D t_wear : filter_linear, repeat_enable;
uniform sampler2D t_relief : filter_linear, repeat_enable;
uniform vec2 size;

float h1(vec2 p, vec2 per) { p = mod(p, per); vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vn(vec2 p, vec2 per) {
	vec2 i = floor(p), f = fract(p); f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(h1(i, per), h1(i + vec2(1, 0), per), f.x), mix(h1(i + vec2(0, 1), per), h1(i + vec2(1, 1), per), f.x), f.y);
}
float h(vec2 uv) {                     // metres
	return texture(t_relief, uv).r * 0.022 + vn(uv * vec2(24.0, 60.0), vec2(24.0, 60.0)) * 0.011 + vn(uv * vec2(61.0, 167.0), vec2(61.0, 167.0)) * 0.0035;
}

void fragment() {
	vec2 e = 1.0 / size, m = vec2(11.0, 30.0) * e * 2.0; vec4 w = texture(t_wear, UV);
	vec2 s = vec2(h(UV + vec2(e.x, 0.0)) - h(UV - vec2(e.x, 0.0)), h(UV + vec2(0.0, e.y)) - h(UV - vec2(0.0, e.y))) / m;
	COLOR = vec4(w.r, w.g, clamp(s / 1.6 + 0.5, 0.0, 1.0));
}
