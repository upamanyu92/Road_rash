// Buildings: one unit box per building, scaled per instance; walls, windows and the rooms behind them are worked out from the place
// on the wall. Openings are really recessed: the line of sight is followed to the reveal, the pane or into the room (one ray
// against a few planes each, no marching). Instance colour = wall colour, alpha = kind of wall / 8 (the four wall layers of the
// material array, 7 = glass tower); instance custom = (seed, lit share, storey height, bay width). world/chunk.gd puts sills,
// balconies and the like on the same grid, so window_kind() there and here must agree.
shader_type spatial;
//DEFINES
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/fog.gdshaderinc"
uniform sampler2DArray t_mats : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_noise : filter_linear_mipmap, repeat_enable;
uniform float u_lit = 1.0;            // window light: strong at night, almost nothing by day
uniform float u_day = 0.0;            // daylight that finds its way into the rooms
uniform vec3 lamp = vec3(0.0);
uniform float wet = 0.0;
instance uniform vec4 frame = vec4(0.0, -9999.0, 0.0, 0.0);
varying vec4 v_q;                     // metres across the face and up; size of the face
varying flat vec4 v_data;
varying flat vec4 v_wall;
varying flat vec4 v_win;              // the opening as shares of a bay: left, sill, right, head
varying flat vec4 v_pane;             // panes across and up, arch, windows per bay
varying flat vec4 v_rn;               // normal in road axes; a = roof
varying vec3 v_rd;

void window_kind(float seed, float glassy, out vec4 win, out vec4 pane) {
	int k = int(seed * 6.0);
	win = k == 0 ? vec4(0.24, 0.24, 0.76, 0.8) : k == 1 ? vec4(0.17, 0.24, 0.83, 0.8) : k == 2 ? vec4(0.1, 0.2, 0.9, 0.86) : k == 3 ? vec4(0.27, 0.12, 0.73, 0.86) : k == 4 ? vec4(0.22, 0.22, 0.78, 0.86) : vec4(0.13, 0.28, 0.87, 0.78);
	pane = k == 0 ? vec4(1.0, 2.0, 0.0, 1.0) : k == 1 ? vec4(1.0, 2.0, 0.0, 2.0) : k == 2 ? vec4(4.0, 3.0, 0.0, 1.0) : k == 3 ? vec4(2.0, 3.0, 0.0, 1.0) : k == 4 ? vec4(2.0, 2.0, 1.0, 1.0) : vec4(3.0, 1.0, 0.0, 1.0);
	if (glassy > 0.5) { win = vec4(0.03, 0.2, 0.97, 0.985); pane = vec4(2.0, 1.0, 0.0, 1.0); }
}

void vertex() {
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)), wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bool side = abs(NORMAL.x) > 0.5;
	float span = side ? sc.z : sc.x, dir = side ? -sign(NORMAL.x) : sign(NORMAL.z);
	v_q = vec4(((side ? VERTEX.z : VERTEX.x) * dir + 0.5) * span, VERTEX.y * sc.y, span, sc.y);
	v_data = INSTANCE_CUSTOM;
	v_wall = COLOR;
	vec4 win, pane;
	window_kind(INSTANCE_CUSTOM.x, step(0.8, COLOR.a), win, pane);
	v_win = win;
	v_pane = pane;
	v_rd = road_axes(wp - frame.xyz, frame.w) + vec3(0.0, 0.0, 30.0);
	v_rn = vec4(road_axes(normalize((MODEL_MATRIX * vec4(NORMAL / (sc * sc), 0.0)).xyz), frame.w), step(0.5, NORMAL.y));
	NORMAL = normalize(NORMAL / sc);
	FOG_VERTEX(wp);
}

#ifdef NORMALS
// A lit box behind the glass. `at` = where the line of sight enters it, `k` = how far it slides per metre of depth.
vec3 room(vec2 at, vec2 k, vec2 dim, float deep, float r, float r2) {
	vec2 t = (step(vec2(0.0), k) * dim - at) / (k + vec2(1e-4) * sign(k + vec2(1e-6))); float z = min(deep, min(t.x, t.y));
	vec3 h = vec3(at + k * z, z), paper = mix(vec3(0.9, 0.74, 0.55), mix(vec3(0.62, 0.72, 0.66), vec3(0.8, 0.62, 0.6), step(0.5, fract(r * 23.0))), step(0.45, r2));
	float near = length((h - vec3(dim * vec2(0.5, 0.86), deep * 0.45)) * vec3(1.0, 1.0, 0.8)), light = 1.5 / (0.5 + near * near * 0.55);
	vec3 c = paper;
	if (z >= deep) {
		vec2 q = h.xy / dim; float d = step(abs(q.x - 0.25 - 0.5 * r2), 0.11) * step(q.y, 0.68);               // a door, a picture
		float p = step(abs(q.x - 0.8 + 0.55 * r2), 0.1) * step(abs(q.y - 0.56), 0.1);
		c = mix(mix(paper, paper * vec3(0.4, 0.26, 0.18), d), vec3(0.3, 0.34, 0.4) * (0.5 + r), p * (1.0 - d));
	} else if (t.y < t.x) c = k.y > 0.0 ? vec3(1.1, 1.05, 0.95) : vec3(0.26, 0.17, 0.1);
	else c = paper * 0.82;
	// furniture: a dark block against the far side
	vec2 f = at + k * deep * 0.6; float top = dim.y * (0.16 + 0.2 * fract(r * 41.0));
	if (deep * 0.6 < z && f.y < top && abs(f.x - dim.x * (0.3 + 0.4 * fract(r2 * 13.0))) < dim.x * 0.2) { c = vec3(0.16, 0.1, 0.07); light *= 0.8; }
	return c * light;
}
#endif

void fragment() {
	float roof = v_rn.a, glassy = step(0.8, v_wall.a), style = floor(v_wall.a * 8.0 + 0.5), sh = v_data.z;
	float bays = max(1.0, floor(v_q.z / v_data.w + 0.5)) * v_pane.w, seed = v_data.x * 97.0;
	vec2 cell = vec2(v_q.z / bays, sh), g = v_q.xy / cell, id = floor(g), f = fract(g), aa = max(fwidth(g), vec2(1e-4));
	float r = hash12(id + seed), r2 = hash12(id.yx + seed + 31.0), r3 = hash12(id * 1.7 + seed + 71.0);
	vec2 lo = v_win.xy, hi = v_win.zw, span = (hi - lo) * cell;
	float arch = hi.y - v_pane.z * pow(abs((f.x - lo.x) / (hi.x - lo.x) * 2.0 - 1.0), 2.5) * 0.15;
	vec2 wm = smoothstep(lo - aa, lo + aa, f) * vec2(smoothstep(hi.x + aa.x, hi.x - aa.x, f.x), smoothstep(arch + aa.y, arch - aa.y, f.y));
	float win = wm.x * wm.y * step(1.0, id.y) * step(v_q.y, v_q.w - 0.9) * (1.0 - roof);
	float lod = clamp(1.25 - max(aa.x, aa.y) * 2.4, 0.0, 1.0);

	// --- the wall
	vec2 tile = style < 0.5 ? T_BRICK : vec2(style < 1.5 ? T_ASHLAR : style < 2.5 ? T_STUCCO : T_CLADDING);
	vec4 m = glassy > 0.5 ? vec4(0.5, 0.5, 0.34, 0.72) : texture(t_mats, vec3(v_q.xy / tile * vec2(1.0, -1.0), style));
	float grime = texture(t_noise, vec2(v_q.x / 23.0 + v_data.x, v_q.y / 31.0)).r, streak = texture(t_noise, vec2(v_q.x / 6.0, v_q.y / 90.0 + v_data.x)).g;
	vec3 wall = v_wall.rgb * (m.a * 1.25) * (0.5 + 0.6 * grime + 0.3 * streak), stone = mix(vec3(0.3, 0.28, 0.25), v_wall.rgb * 1.6, 0.35) * (0.6 + 0.5 * grime);
	float plain = (1.0 - glassy) * step(1.0, id.y), rough = m.b;
	float trim = smoothstep(0.045 + aa.y, 0.045 - aa.y, abs(f.y - 0.03)) * 0.7;
	float around = step(lo.x - 0.06, f.x) * step(f.x, hi.x + 0.06);
	trim += around * (smoothstep(0.028 + aa.y, 0.028 - aa.y, abs(f.y - lo.y + 0.03)) + smoothstep(0.04 + aa.y, 0.04 - aa.y, abs(f.y - arch - 0.04)));
	float edge = min(v_q.x, v_q.z - v_q.x), quoin = step(edge, 0.3 + 0.24 * step(0.5, fract(v_q.y / 1.1))) * step(style, 0.5) * step(0.5, fract(v_data.x * 31.0));
	trim = clamp(trim + quoin, 0.0, 1.0) * plain;
	wall = mix(wall, stone, trim);
	wall *= 1.0 - 0.4 * plain * around * smoothstep(0.22, 0.0, lo.y - f.y) * step(f.y, lo.y - 0.05) * (0.4 + streak);      // soot and water marks under the sills
	wall *= mix(1.0, 0.72, smoothstep(5.0, 0.0, v_q.y) * 0.8);
	vec2 s = slope_of(m) * (1.0 - trim * 0.8) * vec2(1.0, -1.0);
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), across = cross(up, NORMAL), n0 = NORMAL;
	vec3 col = wall, glow = vec3(0.0);
	float gloss = 0.5;

	// --- openings
	if (win > 0.01) {
		vec2 at = (f - lo) * cell;
		float on = step(r, v_data.y), power = on * (0.16 + 0.95 * pow(fract(r * 71.0), 1.8));
		vec3 bulb = mix(mix(vec3(1.0, 0.5, 0.18), vec3(1.0, 0.72, 0.42), fract(r2 * 5.0)), vec3(0.62, 0.8, 1.0), step(0.8, r2));
		vec3 glass = mix(vec3(0.012, 0.016, 0.022), vec3(0.03, 0.045, 0.06) * (0.5 + 0.5 * f.y), glassy), c = glass;
		float gl = 0.06, shut = step(0.62, r3) * (0.25 + 0.5 * fract(r3 * 9.0)) * (1.0 - glassy);
#ifdef NORMALS
		vec3 e = vec3(dot(VIEW, across), dot(VIEW, up), max(dot(VIEW, n0), 0.04)); vec2 k = -e.xy / e.z, px = aa * cell;
		float deep = mix(0.26, 0.07, glassy) * lod; vec2 p = at + k * deep;
		vec2 far = (step(vec2(0.0), k) * span - at) / (k + vec2(1e-4) * sign(k + vec2(1e-6)));          // depth at which the reveals are met
		if (min(far.x, far.y) < deep) {
			// the side, head or sill of the opening
			bool flank = far.x < far.y; float z = min(far.x, far.y);
			c = mix(stone, wall, 0.4) * mix(1.0, 0.5, z / 0.26) * (flank ? 0.85 : k.y > 0.0 ? 0.45 : 1.1); gl = 0.85; gloss = 0.3;
			NORMAL = normalize(mix(n0, flank ? -sign(k.x) * across : -sign(k.y) * up, 0.8)); s = vec2(0.0);
			glow = bulb * power * u_lit * 0.1;
		} else {
			vec2 b = min(p, span - p), n = v_pane.xy, bar = abs(fract(p / span * n + 0.5) - 0.5) * span / n;
			float fr = max(smoothstep(0.06 + px.x, 0.06 - px.x, b.x), smoothstep(0.06 + px.y, 0.06 - px.y, b.y)) * (1.0 - glassy * 0.4);
			fr = max(fr, max(smoothstep(0.022 + px.x, 0.022 - px.x, bar.x) * step(1.5, n.x), smoothstep(0.022 + px.y, 0.022 - px.y, bar.y) * step(1.5, n.y))) * clamp(lod * 2.0, 0.0, 1.0);
			s = (vec2(r, r2) - 0.5) * 0.05 * (1.0 - fr);               // no two panes hang quite straight
			float blind = smoothstep(-px.y, px.y, p.y / span.y - 1.0 + shut) * step(0.02, shut);
			vec3 inside = vec3(0.0);
			if (power + u_day > 0.0) {
				inside = room(p + lo * cell, k, cell, 3.2 + 2.0 * r2, r, r2);
				vec2 cu = (p + k * 0.14) / span; float drawn = step(r3, 0.62) * (0.1 + 0.3 * fract(r3 * 17.0)), fold = 0.75 + 0.25 * sin(cu.x * 74.0 + r * 9.0);
				float curtain = max(smoothstep(drawn + 0.01, drawn - 0.01, cu.x), smoothstep(1.0 - drawn - 0.01, 1.0 - drawn + 0.01, cu.x)) * (1.0 - glassy);
				inside = mix(inside, mix(vec3(0.75, 0.66, 0.5), vec3(0.6, 0.34, 0.26), step(0.5, fract(r2 * 7.0))) * fold * 0.55, curtain);
				inside = mix(inside, vec3(0.62, 0.55, 0.44) * (0.62 + 0.38 * step(0.3, fract(p.y * 22.0))), blind);
				inside = mix(vec3(dot(inside, vec3(0.3))), inside, lod);
			}
			c = mix(glass, stone * mix(0.5, 0.25, step(0.5, fract(v_data.x * 13.0))), fr);
			glow = inside * (bulb * power * u_lit + vec3(u_day) * (1.0 - on)) * (1.0 - fr);
			gl = mix(0.05, 0.5, fr);
		}
#else
		float bar = max(smoothstep(0.035, 0.02, abs(at.x / span.x - 0.5)), smoothstep(0.03, 0.016, abs(at.y / span.y - 0.52))) * (1.0 - glassy) * lod;
		c = mix(glass, stone * 0.5, bar);
		glow = bulb * power * u_lit * (1.0 - bar) * (0.45 + 0.55 * at.y / span.y) * mix(1.0, 0.35, step(1.0 - shut, at.y / span.y) * step(0.02, shut));
#endif
		col = mix(wall, c, win);
		rough = mix(rough, gl, win);
		glow *= win;
	}
	col = mix(col, vec3(0.05, 0.05, 0.055) * (0.6 + 0.6 * grime), roof);
#ifdef NORMALS
	NORMAL = normalize(NORMAL - (across * s.x + up * s.y) * lod * (1.0 - roof));
#endif
	ALBEDO = col;
	ROUGHNESS = mix(rough, 0.9, roof);
	SPECULAR = gloss;
	EMISSION = glow;
#ifdef LAMPS
	EMISSION += col * lamp * lamp_light(v_rd, v_rn.xyz) * (1.0 - roof);
#endif
#ifdef WETGROUND
	ROUGHNESS = mix(ROUGHNESS, ROUGHNESS * 0.6, wet);
#endif
	FOG_FRAGMENT;
}
