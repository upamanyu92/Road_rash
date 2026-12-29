// Buildings: one unit box per building, scaled per instance. Bricks, windows and floors are worked out from the size on the wall.
// Instance colour = wall colour, alpha = style (0 brick, 1 glass tower); instance custom = (seed, lit share, storey height, bay width).
shader_type spatial;
//DEFINES
#include "res://shaders/common.gdshaderinc"
uniform sampler2D t_brick : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_noise : filter_linear_mipmap, repeat_enable;
uniform float u_lit = 1.0;            // window light: strong at night, almost nothing by day
uniform vec3 lamp = vec3(0.0);
uniform float wet = 0.0;
varying vec2 w_uv;                    // metres across the face, metres up
varying vec2 w_size;
varying flat vec4 v_data;
varying flat vec4 v_wall;
varying flat float v_roof;
varying vec3 v_t;
varying vec3 v_b;

void vertex() {
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	v_roof = step(0.5, NORMAL.y);
	bool side = abs(NORMAL.x) > 0.5;
	float span = side ? sc.z : sc.x, dir = side ? -sign(NORMAL.x) : sign(NORMAL.z);
	w_uv = vec2(((side ? VERTEX.z : VERTEX.x) * dir + 0.5) * span, VERTEX.y * sc.y);
	w_size = vec2(span, sc.y);
	v_data = INSTANCE_CUSTOM;
	v_wall = COLOR;
	v_t = normalize((MODELVIEW_MATRIX * vec4(side ? vec3(0.0, 0.0, dir) : vec3(dir, 0.0, 0.0), 0.0)).xyz);
	v_b = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = normalize(NORMAL / sc);
}

void fragment() {
	float glass_style = step(0.5, v_wall.a), sh = v_data.z, bays = max(1.0, floor(w_size.x / v_data.w + 0.5)), bw = w_size.x / bays;
	vec2 g = vec2(w_uv.x / bw, w_uv.y / sh), id = floor(g), f = fract(g), aa = max(fwidth(g), vec2(1e-4));
	float dist = clamp(1.0 - max(aa.x, aa.y) * 1.6, 0.0, 1.0);
	float seed = v_data.x * 97.0 + float(int(v_t.x * 3.0)) * 0.0, r = hash12(id + seed), r2 = hash12(id.yx + seed + 31.0);
	// window opening
	vec2 lo = mix(vec2(0.24, 0.26), vec2(0.045, 0.1), glass_style), hi = mix(vec2(0.76, 0.8), vec2(0.955, 0.93), glass_style);
	vec2 wm = smoothstep(lo - aa, lo + aa, f) * smoothstep(hi + aa, hi - aa, f);
	float win = wm.x * wm.y * step(1.0, id.y) * step(w_uv.y, w_size.y - 0.9) * (1.0 - v_roof);
	vec2 q = (f - lo) / (hi - lo);
	float bar = max(smoothstep(0.035, 0.02, abs(q.x - 0.5)), smoothstep(0.03, 0.016, abs(q.y - 0.52))) * (1.0 - glass_style) * dist;
	vec4 bk = texture(t_brick, w_uv / vec2(1.92, 1.74));
	float grime = texture(t_noise, vec2(w_uv.x / 23.0 + v_data.x, w_uv.y / 31.0)).r, streak = texture(t_noise, vec2(w_uv.x / 6.0, w_uv.y / 90.0 + v_data.x)).g;
	vec3 wall = v_wall.rgb * mix(bk.a * 1.25, 0.9, glass_style) * (0.55 + 0.55 * grime + 0.25 * streak);
	// floor bands, sills and lintels
	float bandy = smoothstep(0.05 + aa.y, 0.05 - aa.y, abs(f.y - 0.02)) * (1.0 - glass_style) * step(1.0, id.y);
	float sill = step(lo.x - 0.05, f.x) * step(f.x, hi.x + 0.05) * (smoothstep(0.03 + aa.y, 0.03 - aa.y, abs(f.y - lo.y + 0.03)) + smoothstep(0.035 + aa.y, 0.035 - aa.y, abs(f.y - hi.y - 0.035))) * (1.0 - glass_style) * step(1.0, id.y);
	vec3 stone = mix(vec3(0.3, 0.28, 0.25), v_wall.rgb * 1.6, 0.35) * (0.6 + 0.5 * grime);
	wall = mix(wall, stone, clamp(bandy * 0.7 + sill, 0.0, 1.0));
	wall *= mix(1.0, 0.72, smoothstep(5.0, 0.0, w_uv.y) * 0.8);
	// what is behind the glass
	float lit = step(r, v_data.y) * win;
	vec3 warm = mix(mix(vec3(1.0, 0.5, 0.18), vec3(1.0, 0.72, 0.42), fract(r2 * 5.0)), vec3(0.62, 0.8, 1.0), step(0.8, r2));
	float blind = step(q.y, 1.0 - step(0.55, r2) * (0.2 + 0.5 * fract(r2 * 7.0)));
	float room = (0.45 + 0.55 * q.y) * mix(0.25, 1.0, blind) * (1.0 - 0.5 * step(0.7, fract(r * 13.0)) * step(abs(q.x - 0.3 - 0.4 * r2), 0.12) * step(q.y, 0.6));
	vec3 pane = mix(vec3(0.012, 0.017, 0.024), vec3(0.03, 0.045, 0.06), glass_style * q.y);
	vec3 col = mix(wall, mix(pane, stone * 0.5, bar), win);
	ALBEDO = mix(col, vec3(0.05, 0.05, 0.055) * (0.6 + 0.6 * grime), v_roof);
	ROUGHNESS = mix(mix(bk.b, 0.6, glass_style), 0.08, win * (1.0 - bar));
	SPECULAR = 0.5;
	METALLIC = 0.0;
	float glow = lit * (1.0 - bar) * (0.12 + 0.95 * pow(fract(r * 71.0), 1.8));
	EMISSION = warm * room * glow * u_lit;
#ifdef NORMALS
	vec2 tn = (bk.rg * 2.0 - 1.0) * (1.0 - win) * (1.0 - glass_style) * (1.0 - v_roof) * dist;
	tn += (smoothstep(vec2(0.1), vec2(0.0), q) - smoothstep(vec2(0.9), vec2(1.0), q)) * win * 0.35 * dist * (1.0 - glass_style);      // reveals
	NORMAL = normalize(NORMAL + v_t * tn.x + v_b * tn.y);
#endif
#ifdef LAMPS
	EMISSION += col * lamp * 0.16 * exp(-w_uv.y * 0.16) * (1.0 - v_roof);
#endif
#ifdef WETGROUND
	ROUGHNESS = mix(ROUGHNESS, ROUGHNESS * 0.6, wet);
#endif
}
