// Bikes, riders, cars and street furniture. One program for all of them: the mesh carries colour, roughness, metal, emission and a
// surface mode per vertex (views/geo.gd, enum Mode); the instance carries a tint and one number (brake light, skin tone).
shader_type spatial;
//DEFINES
#ifdef STENCIL
stencil_mode write, 1;
#endif
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/fog.gdshaderinc"
uniform vec3 skins[10];
uniform float u_head = 1.0;      // headlight, tail light and lamp brightness
uniform float u_tail = 1.0;
uniform float u_lamp = 0.0;
uniform float u_wet = 0.0;       // everything out in the rain: darker, glossier, beaded with drops
#ifdef LAMPS
uniform vec3 lamp = vec3(0.0);
instance uniform vec4 frame = vec4(0.0, -9999.0, 0.0, 0.0);
varying vec3 v_lamp;
#endif
#ifdef NORMALS
uniform sampler2D t_leather : filter_linear_mipmap, repeat_enable;       // RG slope, B roughness, A tone, like the material array
uniform sampler2D t_paint : filter_linear_mipmap, repeat_enable;
#endif
uniform sampler2DArray t_mats : filter_linear_mipmap, repeat_enable;
varying vec3 v_col;
varying vec3 v_pbr;
varying vec3 v_em;
varying vec3 v_obj;
varying vec3 v_on;
varying flat int v_mode;
varying flat float v_rnd;
varying flat float v_num;

void vertex() {
#ifdef WELDED
	vec4 inst = vec4(CUSTOM1.rgb * 2.0, 0.0);
#else
	vec4 inst = INSTANCE_CUSTOM;
#endif
	int mode = int(CUSTOM0.a * 31.875 + 0.5); float metal = CUSTOM0.g, rough = CUSTOM0.r;
	if (mode == 27) { mode = int(inst.a + 0.5); if (mode == 18) { metal = 0.3; rough = 0.55; } }      // a plain box: the instance says what it is made of
	if (mode == 26) {                      // rotors: UV = place of the axle
		float a = TIME * (UV.y > 30.0 ? 0.9 : 2.6) + MODEL_MATRIX[3].x, c = cos(a), s = sin(a); vec2 q = VERTEX.xy - UV; mat2 m = mat2(vec2(c, s), vec2(-s, c));
		VERTEX.xy = UV + m * q; NORMAL.xy = m * NORMAL.xy;
	}
	vec3 base = COLOR.rgb * COLOR.rgb, sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)), wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 tint = mode == 6 ? skins[int(inst.a + 0.5)] : mix(vec3(1.0), inst.rgb, COLOR.a);
	v_col = base * tint;
	v_pbr = vec3(rough, metal, CUSTOM0.b);
	v_mode = mode;
	v_obj = VERTEX * sc;
	v_on = NORMAL;
	v_num = inst.a;
#ifdef WELDED
	v_rnd = 0.0;
#else
	v_rnd = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.73);
#endif
	float e = 0.0;
	if (mode == 7) e = u_tail * (0.3 + 0.7 * inst.a);
	else if (mode == 8) e = u_head;
	else if (mode == 9) e = 0.02;
	else if (mode == 10) e = 0.02;
	else if (mode == 11) e = u_lamp > 0.0 ? 0.9 : 0.5;
	else if (mode == 12) e = step(0.0, sin(TIME * 15.0 + base.b * 3.1416));
	else if (mode == 13) e = u_lamp;
	else if (mode == 14) e = 1.0;
	v_em = base * tint * e * CUSTOM0.b * 8.0;
#ifdef LAMPS
	v_lamp = lamp * lamp_light(road_axes(wp - frame.xyz, frame.w) + vec3(0.0, 0.0, 30.0), road_axes(normalize((MODEL_MATRIX * vec4(NORMAL / (sc * sc), 0.0)).xyz), frame.w));
#endif
	FOG_VERTEX(wp);
}

#ifdef NORMALS
vec4 tri(sampler2D t, vec3 p, vec3 w) { return texture(t, p.zy) * w.x + texture(t, p.xz) * w.y + texture(t, p.xy) * w.z; }
#endif

void fragment() {
	vec3 col = v_col; float rough = v_pbr.x, soak = 0.0, metal = v_pbr.y;
	if (v_mode >= 16 && v_mode <= 22) {
		// stone, wood, steel and so on: one look-up, on whichever plane the face lies closest to
		vec3 a = abs(v_on); vec2 q = a.y > max(a.x, a.z) ? v_obj.xz : a.x > a.z ? v_obj.zy : v_obj.xy; q.y = -q.y;
		float layer = v_mode == 16 ? M_CONCRETE : v_mode == 17 ? M_WOOD : v_mode == 18 ? M_STEEL : v_mode == 19 ? M_ROCK : v_mode == 20 ? M_BRICK : v_mode == 21 ? M_STUCCO : M_CLADDING;
		vec2 tile = v_mode == 16 ? vec2(T_CONCRETE) : v_mode == 17 ? vec2(T_WOOD) : v_mode == 18 ? vec2(T_STEEL) : v_mode == 19 ? vec2(T_ROCK) : v_mode == 20 ? T_BRICK : v_mode == 21 ? vec2(T_STUCCO) : vec2(T_CLADDING);
		vec4 t = texture(t_mats, vec3(q / tile + v_rnd * 7.0, layer));
		float fade = smoothstep(-110.0, -40.0, VERTEX.z);
		col *= mix(1.0, t.a * 1.25, max(fade, 0.3));
		if (v_mode == 18) { float rust = smoothstep(0.62, 0.5, t.a); col = mix(col, vec3(0.13, 0.045, 0.018), rust * 0.8 * fade); metal *= 1.0 - rust; }
		rough = clamp(rough + (t.b - (v_mode == 18 ? 0.5 : 0.84)) * fade, 0.1, 1.0);
		soak = v_mode == 18 || v_mode == 22 ? 0.2 : 1.0;
#ifdef NORMALS
		NORMAL = bend(NORMAL, dFdx(VERTEX), dFdy(VERTEX), dFdx(q), dFdy(q), slope_of(t) * fade);
#endif
	}
	if (v_mode == 25) {                    // helmet graphics, a different set for every third rider
		vec3 d = normalize(v_obj); float aa = max(fwidth(d.y), max(fwidth(d.x), fwidth(d.z))) * 1.2, kind = mod(v_num, 3.0), black, white; d.x = abs(d.x);
		if (kind < 0.5) {                 // swept band and a crown stripe
			float b = d.y - 0.1 + 0.5 * d.z; black = max(smoothstep(0.07 + aa, 0.07, abs(b)), smoothstep(0.2 + aa, 0.2, d.x) * step(0.1, d.y)); white = max(smoothstep(0.03 + aa, 0.03, abs(b - 0.12)), smoothstep(0.1 + aa, 0.1, d.x) * step(0.1, d.y));
		} else if (kind < 1.5) {          // flames from the brow
			float f = d.y * 1.1 - 0.15 - 0.16 * sin(d.x * 17.0 + d.z * 9.0) - 0.3 * d.z; black = smoothstep(-aa, aa, f); white = smoothstep(0.05 + aa, 0.05, abs(f)); 
		} else {                          // chequers round the back
			vec2 q = vec2(atan(d.x, -d.z) * 5.0, d.y * 7.0); float ch = step(0.5, fract((floor(q.x) + floor(q.y)) * 0.5)); float on = step(-0.3, d.y) * step(d.y, 0.56) * step(d.z, -0.05); black = on; white = on * ch;
		}
		black = max(black, smoothstep(-0.48, -0.48 - aa, d.y));
		col = mix(col, vec3(0.016), black); col = mix(col, vec3(0.72, 0.72, 0.7), white * step(-0.48, d.y));
	}
#ifdef NORMALS
	// leather, textile and pads get their grain, paint its orange peel, flakes and dust; close up only, it is invisible past a few metres
	float near = smoothstep(-16.0, -5.0, VERTEX.z);
	vec3 ax = normalize(dFdx(VERTEX)), ay = normalize(cross(NORMAL, ax)); ax = cross(ay, NORMAL);
	if (near > 0.0 && (v_mode == 3 || v_mode == 4 || v_mode == 5 || v_mode == 25)) {
		vec3 w = pow(abs(v_on), vec3(4.0)); w /= w.x + w.y + w.z;
		bool gloss = v_mode == 3 || v_mode == 25; vec4 t = gloss ? tri(t_paint, v_obj * 2.4, w) : tri(t_leather, v_obj * (v_mode == 4 ? 7.0 : 11.0), w);
		vec2 n = (t.rg * 2.0 - 1.0) * near * (gloss ? 0.35 : 0.8);
		NORMAL = normalize(NORMAL - ax * n.x - ay * n.y);
		rough = gloss ? mix(rough, rough * (0.55 + 0.9 * t.b), near) : mix(rough, clamp(rough + (t.b - 0.55) * 0.5, 0.2, 1.0), near);
		col *= mix(1.0, t.a * 1.25, near * 0.8);
	}
	if (v_mode == 1) {                     // tyre: curved grooves either side of the crown, fine ribs on the wall
		float x = UV.y < 0.5 ? UV.y : UV.y - 1.0, a = abs(x), zone = smoothstep(0.012, 0.03, a) * smoothstep(0.17, 0.15, a), q = fract(UV.x * 30.0 + sign(x) * 0.25 + a * 5.0) - 0.5;
		float w = max(fwidth(UV.x) * 30.0, 0.02), cut = smoothstep(0.11 + w, 0.11 - w, abs(q)) * zone * clamp(1.6 - w * 2.0, 0.0, 1.0);
		col *= 1.0 - 0.75 * cut; col *= mix(0.8, 1.5, smoothstep(0.1, 0.0, a)) ; rough = mix(rough, 0.7, smoothstep(0.14, 0.05, a));
		NORMAL = normalize(NORMAL + ax * cut * sign(q) * 0.5 * near);
	}
	if (v_mode == 24 && near > 0.0) {      // stretch panel: ribs across the limb
		float q = v_obj.y * 560.0, w = clamp(1.5 - fwidth(q) * 0.5, 0.0, 1.0) * near; vec3 up = dFdy(VERTEX) * dFdy(q) + dFdx(VERTEX) * dFdx(q);
		NORMAL = normalize(NORMAL + normalize(up + vec3(1e-6)) * cos(q) * 0.55 * w); col *= 1.0 - 0.45 * w * (0.5 - 0.5 * sin(q)); rough = 0.85;
	}
	if (v_mode == 23 && near > 0.0) {      // carbon fibre: a twill that catches the light in turns
		vec2 q = (abs(v_on.y) > 0.6 ? v_obj.xz : abs(v_on.x) > 0.6 ? v_obj.zy : v_obj.xy) * 130.0, c = floor(q); float tw = step(1.5, mod(c.x + c.y, 4.0));
		col *= mix(1.0, 0.55 + 0.9 * tw, near); NORMAL = normalize(NORMAL + (tw - 0.5) * near * 0.16 * ax);
	}
#endif
	if (v_mode == 4 || v_mode == 6) soak = 0.55;
	float w0 = u_wet * (v_mode == 15 ? 0.0 : 1.0);
	col *= 1.0 - 0.45 * soak * w0;
	rough = mix(rough, rough * mix(0.72, 0.42, soak), w0);
#ifdef DROPS
	if (w0 > 0.0 && VERTEX.z > -9.0 && v_mode != 1) {       // beads of water
		vec3 p = v_obj * 62.0, i = floor(p); vec3 h = vec3(hash12(i.xy + i.z * 7.1), hash12(i.yz + i.x * 3.7), hash12(i.zx + i.y * 5.3)), d = fract(p) - 0.25 - 0.5 * h;
		float l = length(d), bead = smoothstep(0.34, 0.12, l) * step(0.55, h.x) * smoothstep(-9.0, -5.0, VERTEX.z) * w0;
		NORMAL = normalize(NORMAL + (ax * d.x + ay * d.y + ay * d.z) * bead * 1.6); rough = mix(rough, 0.06, bead);
	}
#endif
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = v_mode == 15 ? 0.7 : 0.5;
	EMISSION = v_em;
#ifdef LAMPS
	EMISSION += col * v_lamp;
#endif
	FOG_FRAGMENT;
}
