// Tiling height fields of the building, ground and prop materials. First of two passes (core/texlab.gd): this one writes height,
// roughness and tone, bake_pbr.gdshader turns the height into slopes and occlusion. Every layer repeats after one tile, whose
// size in metres is in TexLab.MATS.
shader_type canvas_item;
render_mode blend_disabled, unshaded;
uniform int mode = 0;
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
float ridge(vec2 uv, vec2 per, int oct) {          // 1 on the crests of the noise, thin lines
	float a = 0.5, s = 0.0, n = 0.0;
	for (int i = 0; i < oct; i++) { float v = 1.0 - abs(vn(uv * per + float(i) * 11.0, per) * 2.0 - 1.0); s += a * v * v; n += a; a *= 0.5; per *= 2.0; }
	return s / n;
}
// nearest and second nearest feature point, that cell's random number
vec3 cells(vec2 uv, vec2 per) {
	vec2 p = uv * per, i = floor(p), f = fract(p); vec3 o = vec3(9.0, 9.0, 0.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y)); vec2 c = mod(i + g, per);
		vec2 r = g + vec2(h1(c, per), h1(c + 37.0, per + 91.0)) * 0.86 + 0.07 - f; float d = length(r);
		if (d < o.x) { o.y = o.x; o.x = d; o.z = h1(c + 5.0, per + 13.0); } else if (d < o.y) o.y = d;
	}
	return o;
}
// the nearest cell seen from its middle: offset xy, distance to the border, random number; for broken faces that each lie their own way
vec4 facet(vec2 uv, vec2 per, out vec2 tilt) {
	vec2 p = uv * per, i = floor(p), f = fract(p), at = vec2(0.0), id = vec2(0.0); float best = 99.0, second = 99.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y)), c = mod(i + g, per), r = g + vec2(h1(c, per), h1(c + 37.0, per + 91.0)) * 0.86 + 0.07 - f;
		float d = abs(r.x) * 0.75 + abs(r.y) * 0.75 + 0.35 * length(r);
		if (d < best) { second = best; best = d; at = r; id = c; } else if (d < second) second = d;
	}
	tilt = vec2(h1(id + 11.0, per + 17.0), h1(id + 23.0, per + 29.0)) - 0.5;
	return vec4(-at, second - best, h1(id + 5.0, per + 13.0));
}
float speck(vec2 uv) { return h1(floor(uv * size), vec2(size)); }

// running bond, chipped corners, a few burnt and a few pale ones
vec3 brick(vec2 uv) {
	vec2 n = vec2(8.0, 24.0), p = uv * n; p.x += 0.5 * mod(floor(p.y), 2.0);
	vec2 id = mod(floor(p), n), f = fract(p), px = vec2(0.24, 0.0725);
	float r = h1(id, n), r2 = h1(id + 3.0, n + 7.0), wob = (fbm(uv, vec2(28.0), 3) - 0.5) * 0.009;
	vec2 e = min(f, 1.0 - f) * px; float d = min(e.x, e.y) - 0.35 * max(0.0, 0.012 - length(e)) * step(0.6, r2) + wob, body = smoothstep(0.003, 0.0095, d);
	float grain = fbm(uv, vec2(64.0), 3), pit = smoothstep(0.66, 0.78, vn(uv * 170.0, vec2(170.0)));
	float h = body * (0.8 + 0.2 * (r - 0.5) + 0.22 * (grain - 0.5) + 0.1 * (r2 - 0.5) * (f.x - 0.5)) - 0.16 * pit * body + (1.0 - body) * (0.2 + 0.2 * grain);
	float tone = 0.86 + 0.34 * (r - 0.5) + 0.22 * (grain - 0.5) - 0.3 * step(0.93, r) + 0.22 * step(r, 0.05);
	return vec3(h, mix(0.96, 0.8 + 0.12 * r + 0.1 * grain, body), mix(0.78 + 0.2 * grain, tone, body));
}
// squared blocks with worked faces and wide chamfers
vec3 ashlar(vec2 uv) {
	vec2 n = vec2(3.0, 6.0), p = uv * n; p.x += 0.5 * mod(floor(p.y), 2.0);
	vec2 id = mod(floor(p), n), f = fract(p), e = min(f, 1.0 - f) * vec2(0.8, 0.4);
	float d = min(e.x, e.y) + (fbm(uv, vec2(40.0), 2) - 0.5) * 0.008, body = smoothstep(0.003, 0.022, d), r = h1(id, n);
	float face = fbm(uv + r, vec2(16.0), 5), tool = vn(uv * vec2(190.0, 60.0) + r * 9.0, vec2(190.0, 60.0)); vec3 c = cells(uv, vec2(46.0));
	float pit = smoothstep(0.34, 0.16, c.x) * step(0.8, c.z);
	return vec3(body * (0.8 + 0.12 * (r - 0.5) + 0.3 * (face - 0.5) + 0.06 * tool) - 0.16 * pit * body + 0.06, 0.84 + 0.12 * face, mix(0.5, 0.9 + 0.24 * (r - 0.5) + 0.4 * (face - 0.5) - 0.12 * pit, smoothstep(0.0, 0.01, d)));
}
// trowelled render with hairline cracks and patches that fell off
vec3 stucco(vec2 uv) {
	float big = fbm(uv, vec2(3.0), 4), swirl = fbm(uv + vec2(big * 0.0, 0.0), vec2(14.0, 9.0), 4), grain = vn(uv * 220.0, vec2(220.0));
	float cr = smoothstep(0.965, 0.995, ridge(uv + 0.2, vec2(4.0), 3)) * smoothstep(0.45, 0.6, fbm(uv + 0.7, vec2(4.0), 2));
	float off = smoothstep(0.735, 0.75, fbm(uv + 0.37, vec2(5.0), 5));
	float h = 0.72 + 0.26 * (swirl - 0.5) + 0.1 * grain - 0.5 * cr - 0.34 * off + off * 0.2 * vn(uv * 60.0, vec2(60.0));
	float run = fbm(uv, vec2(26.0, 2.0), 3);
	return vec3(h, 0.88 + 0.08 * grain, (0.9 + 0.3 * (big - 0.5) + 0.14 * (swirl - 0.5) - 0.22 * smoothstep(0.55, 0.8, run)) * mix(1.0, 0.62, off) * (1.0 - 0.5 * cr));
}
// standing-seam metal sheet: ribs, a lap joint, rivets, dents
vec3 cladding(vec2 uv) {
	float f = fract(uv.x * 5.0), rib = smoothstep(0.0, 0.05, f) * smoothstep(0.24, 0.19, f), lap = fract(uv.y * 2.0);
	float dent = fbm(uv, vec2(6.0, 4.0), 3), scr = vn(uv * vec2(210.0, 12.0), vec2(210.0, 12.0));
	vec2 rv = vec2((f - 0.62) * 0.4, (min(lap, 1.0 - lap) - 0.03) * 1.0); float riv = smoothstep(0.011, 0.007, length(rv));
	float seam = smoothstep(0.006, 0.0, abs(lap - 0.006)), id = h1(vec2(floor(uv.x * 5.0), floor(uv.y * 2.0)), vec2(5.0, 2.0));
	float rust = smoothstep(0.58, 0.8, fbm(uv + 0.3, vec2(9.0, 5.0), 5)) * smoothstep(0.35, 0.0, lap);
	return vec3(0.3 + 0.5 * rib + 0.16 * (dent - 0.5) + 0.12 * riv - 0.3 * seam, 0.5 + 0.2 * dent + 0.35 * rust, 0.9 + 0.14 * (id - 0.5) + 0.1 * (scr - 0.5) + 0.2 * (dent - 0.5) - 0.42 * rust - 0.3 * seam);
}
// staggered slabs: each lies a little crooked, edges chipped, dirt in the joints, gum
vec3 paving(vec2 uv) {
	vec2 n = vec2(4.0), p = uv * n; p.x += 0.5 * mod(floor(p.y), 2.0);
	vec2 id = mod(floor(p), n), f = fract(p), e = min(f, 1.0 - f) * 0.6; float r = h1(id, n), r2 = h1(id + 9.0, n + 5.0), r3 = h1(id + 21.0, n + 3.0);
	float d = min(e.x, e.y) - 0.5 * max(0.0, 0.03 + 0.05 * r3 - length(e)) * step(0.55, r2) + (fbm(uv, vec2(50.0), 2) - 0.5) * 0.006, body = smoothstep(0.0025, 0.009, d);
	float grit = vn(uv * 250.0, vec2(250.0)), cl = fbm(uv + r, vec2(9.0), 4), tilt = (r - 0.5) * (f.x - 0.5) + (r2 - 0.5) * (f.y - 0.5);
	float gum = smoothstep(0.05, 0.035, cells(uv + 0.13, vec2(13.0)).x), crack = step(0.86, r3) * smoothstep(0.985, 0.998, ridge(uv + 0.1, vec2(5.0), 2));
	float h = body * (0.74 + 0.14 * (r3 - 0.5) + 0.26 * tilt + 0.07 * (cl - 0.5) + 0.05 * grit) + 0.05 * gum * body - 0.5 * crack * body;
	return vec3(h, 0.8 + 0.1 * cl + 0.08 * grit, mix(0.42 + 0.2 * cl, (0.88 + 0.24 * (r - 0.5) + 0.3 * (cl - 0.5) + 0.1 * (grit - 0.5)) * (1.0 - 0.4 * gum) * (1.0 - 0.45 * crack), body));
}
vec3 gravel(vec2 uv) {
	vec2 ta, tb, tc; vec4 a = facet(uv, vec2(17.0), ta), b = facet(uv + 0.29, vec2(36.0), tb), c = facet(uv + 0.61, vec2(80.0), tc);
	float ha = smoothstep(0.0, 0.3, a.z) * (0.72 + 0.28 * a.w + dot(a.xy, ta) * 0.9) * step(0.45, a.w), hb = smoothstep(0.0, 0.3, b.z) * (0.52 + 0.2 * b.w + dot(b.xy, tb) * 0.6), hc = smoothstep(0.0, 0.35, c.z) * (0.3 + 0.16 * c.w);
	float h = max(ha, max(hb, hc)), t = ha >= h ? a.w : hb >= h ? b.w : c.w, grain = vn(uv * 200.0, vec2(200.0));
	return vec3(h + 0.05 * grain, 0.86 + 0.1 * t, (0.7 + 0.46 * fract(t * 7.0)) * (0.6 + 0.4 * smoothstep(0.1, 0.7, h)) + 0.12 * (grain - 0.5));
}
// blades over clumps
vec3 grass(vec2 uv) {
	float cl = fbm(uv, vec2(7.0), 4), sway = fbm(uv + 0.3, vec2(5.0), 3) - 0.5, h = 0.0, t = 0.5;
	for (int i = 0; i < 6; i++) {
		float k = float(i); vec2 per = vec2(64.0 + 9.0 * k, 15.0 + 2.0 * k), q = uv * per;
		q.x += sway * (k - 2.5) * 5.0 + sin(uv.y * TAU * (1.0 + mod(k, 3.0)) + k * 2.1) * 0.9 + (k - 2.5) * 0.9 * sin(uv.y * TAU); q += k * 5.3;
		float col = floor(q.x), along = q.y + h1(vec2(col, 3.0), vec2(per.x, 99.0)), id = h1(vec2(col, floor(along)), per), tip = 1.0 - pow(abs(fract(along) * 2.0 - 1.0), 2.0);
		float v = (1.0 - abs(fract(q.x) * 2.0 - 1.0)) * (0.35 + 0.65 * id) * (0.3 + 0.7 * tip) * (0.7 + 0.6 * cl);
		if (v > h) { h = v; t = id; }
	}
	return vec3(h * 0.8 + 0.25 * cl, 0.94, (0.46 + 0.6 * h) * (0.76 + 0.44 * t) + 0.34 * (cl - 0.5));
}
// dry soil: ripples, crusts, small stones
vec3 earth(vec2 uv) {
	float big = fbm(uv, vec2(4.0), 5), rip = sin((uv.y * 15.0 + fbm(uv + 0.2, vec2(3.0), 3) * 3.2) * TAU) * 0.5 + 0.5, fine = vn(uv * 190.0, vec2(190.0));
	vec2 ta, tb; vec4 a = facet(uv, vec2(26.0), ta), b = facet(uv + 0.4, vec2(64.0), tb); vec3 cr = cells(uv + 0.43, vec2(9.0));
	float sa = smoothstep(0.1, 0.34, a.z) * step(0.9, a.w), sb = smoothstep(0.1, 0.36, b.z) * step(0.84, b.w) * (1.0 - sa), stone = max(sa * (0.8 + dot(a.xy, ta)), sb * 0.4);
	float crack = smoothstep(0.03, 0.0, cr.y - cr.x + (fine - 0.5) * 0.02) * smoothstep(0.56, 0.7, big), lump = fbm(uv + 0.7, vec2(14.0), 4);
	return vec3(0.36 + 0.24 * (big - 0.5) + 0.22 * (lump - 0.5) + 0.1 * rip * (1.0 - smoothstep(0.48, 0.58, big)) + 0.36 * stone - 0.16 * crack + 0.05 * fine, 0.93 - 0.12 * stone,
		(0.84 + 0.36 * (big - 0.5) + 0.26 * (lump - 0.5) + 0.07 * (rip - 0.5) + 0.12 * (fine - 0.5)) * (1.0 - 0.3 * crack) * mix(1.0, 0.66 + 0.5 * fract(a.w * 31.0), max(sa, sb)));
}
// cast concrete: pour lines, air holes, stains
vec3 concrete(vec2 uv) {
	float mott = fbm(uv, vec2(5.0), 5), fine = vn(uv * 230.0, vec2(230.0)); vec3 a = cells(uv, vec2(34.0));
	float hole = smoothstep(0.17, 0.09, a.x) * step(0.74, a.z), pour = smoothstep(0.012, 0.0, abs(fract(uv.y * 3.0 + (mott - 0.5) * 0.03) - 0.5)), run = fbm(uv + 0.1, vec2(30.0, 2.0), 3);
	float crack = smoothstep(0.975, 0.997, ridge(uv + 0.5, vec2(3.0), 3)) * smoothstep(0.5, 0.62, mott);
	return vec3(0.76 + 0.12 * (mott - 0.5) + 0.05 * fine - 0.5 * hole - 0.1 * pour - 0.4 * crack, 0.86 + 0.1 * fine, (0.92 + 0.36 * (mott - 0.5) + 0.1 * (fine - 0.5) - 0.2 * smoothstep(0.55, 0.8, run)) * (1.0 - 0.45 * hole) * (1.0 - 0.14 * pour) * (1.0 - 0.45 * crack));
}
// boards, grain along v
vec3 wood(vec2 uv) {
	float n = 8.0, p = uv.x * n, id = floor(p), f = fract(p), r = h1(vec2(id, 2.0), vec2(n, 50.0)), e = min(f, 1.0 - f);
	float warp = fbm(uv + r, vec2(8.0, 3.0), 3), ring = vn(vec2(uv.x * 96.0 + warp * 9.0 + r * 40.0, uv.y * 5.0 + r * 5.0), vec2(96.0, 5.0)), fine = vn(uv * vec2(256.0, 20.0), vec2(256.0, 20.0));
	float gap = smoothstep(0.02, 0.055, e), nail = smoothstep(0.05, 0.03, length(vec2((f - 0.5) * 0.9, (fract(uv.y * 2.0) - 0.5) * 3.6 - 1.6)));
	return vec3(gap * (0.7 + 0.14 * (r - 0.5) + 0.16 * (ring - 0.5) + 0.1 * (fine - 0.5)) - 0.15 * nail, 0.8 + 0.12 * ring, mix(0.25, 0.86 + 0.34 * (r - 0.5) + 0.34 * (ring - 0.5) + 0.16 * (fine - 0.5), gap) * (1.0 - 0.5 * nail));
}
// painted or galvanised steel gone rusty where the chips are
vec3 steel(vec2 uv) {
	float dust = fbm(uv, vec2(4.0), 5), chip = smoothstep(0.7, 0.72, fbm(uv + 0.5, vec2(9.0), 5)), scr = smoothstep(0.9, 1.0, vn(uv * vec2(18.0, 240.0), vec2(18.0, 240.0)));
	float halo = smoothstep(0.6, 0.72, fbm(uv + 0.5, vec2(9.0), 5)), g = vn(uv * 200.0, vec2(200.0));
	return vec3(0.7 - 0.26 * chip + chip * 0.14 * g + 0.1 * (fbm(uv, vec2(3.0), 2) - 0.5) - 0.06 * scr, 0.46 + 0.22 * dust + 0.4 * chip + 0.12 * halo, (0.95 + 0.16 * (dust - 0.5) + 0.06 * scr) * mix(1.0, 0.8, halo) * mix(1.0, 0.42 + 0.3 * g, chip));
}
// broken strata
vec3 rock(vec2 uv) {
	float w = fbm(uv, vec2(3.0), 4), lay = fract(uv.y * 6.0 + (w - 0.5) * 2.2 + sin(uv.x * TAU) * 0.3), grain = fbm(uv, vec2(40.0), 3);
	vec2 q = uv + (vec2(w, fbm(uv + 0.5, vec2(4.0), 3)) - 0.5) * 0.1, ta, tb; vec4 a = facet(q, vec2(5.0, 8.0), ta), b = facet(q + 0.4, vec2(13.0, 19.0), tb);
	float h = 0.44 + 0.34 * (a.w - 0.5) + dot(a.xy, ta) * 0.55 + 0.16 * (b.w - 0.5) + dot(b.xy, tb) * 0.22 + 0.16 * smoothstep(0.0, 0.8, lay) + 0.14 * (grain - 0.5);
	float crack = smoothstep(0.05, 0.0, a.z) * step(0.5, fract(a.w * 13.0));
	return vec3(h - 0.24 * crack, 0.88 + 0.1 * grain, (0.84 + 0.26 * (a.w - 0.5) + 0.18 * (b.w - 0.5) + 0.4 * (w - 0.5) + 0.3 * (grain - 0.5)) * (1.0 - 0.35 * crack));
}

// rolled asphalt: stones in tar, some of them lost, some pale; tar-rich and worn areas; hair cracks
vec3 asphalt(vec2 uv) {
	vec3 a = cells(uv, vec2(190.0)), b = cells(uv + 0.31, vec2(400.0)); float worn = fbm(uv, vec2(5.0), 4), wav = fbm(uv + 0.6, vec2(9.0), 3);
	float st = smoothstep(0.56, 0.2, a.x) * step(0.16, a.z), fi = smoothstep(0.6, 0.2, b.x), rich = smoothstep(0.5, 0.82, fbm(uv + 0.23, vec2(7.0), 4));
	float h = max(st * (0.55 + 0.4 * a.z), fi * (0.3 + 0.35 * b.z)) * mix(0.62, 1.0, smoothstep(0.3, 0.65, worn)) * (1.0 - 0.55 * rich) + 0.34 * (wav - 0.5) + 0.12;
	float crack = smoothstep(0.978, 0.998, ridge(uv + 0.17, vec2(4.0), 4)) * smoothstep(0.5, 0.6, fbm(uv + 0.8, vec2(3.0), 3));
	float tone = 0.84 + st * (0.5 * (a.z - 0.5) + 0.34 * step(0.9, a.z)) + 0.26 * (b.z - 0.5) * fi * (1.0 - st) + 0.2 * (worn - 0.5) - 0.14 * rich;
	return vec3(h - 0.4 * crack, 0.95 - 0.2 * st * smoothstep(0.35, 0.65, worn) - 0.1 * rich, tone * (1.0 - 0.5 * crack));
}
vec3 leather(vec2 uv) {
	vec3 a = cells(uv, vec2(26.0)), b = cells(uv + 0.17, vec2(52.0));
	float crease = smoothstep(0.0, 0.34, a.y - a.x), fine = smoothstep(0.0, 0.3, b.y - b.x), wr = ridge(uv, vec2(3.0, 5.0), 3);
	return vec3(crease * 0.6 + fine * 0.22 * crease - 0.35 * smoothstep(0.72, 0.95, wr) + 0.3, 0.68 - 0.2 * crease + 0.14 * fbm(uv + 0.5, vec2(6.0), 3), 0.86 + 0.14 * crease * (0.8 + 0.4 * a.z));
}
// orange peel, polishing swirls, dust, metal flakes
vec3 paint(vec2 uv) {
	float dust = fbm(uv + 0.4, vec2(3.0), 5), swirl = smoothstep(0.93, 1.0, sin((uv.x * 3.0 + uv.y * 5.0 + fbm(uv, vec2(4.0), 3) * 1.6) * 88.0)) * smoothstep(0.55, 0.75, dust);
	return vec3(fbm(uv, vec2(22.0), 2) * 0.7, 0.5 + 0.68 * (dust - 0.5) + 0.22 * swirl, 0.94 + 0.12 * step(0.86, speck(uv)));
}

void fragment() {
	vec2 uv = UV; vec3 s;
	if (mode == 0) s = brick(uv);
	else if (mode == 1) s = ashlar(uv);
	else if (mode == 2) s = stucco(uv);
	else if (mode == 3) s = cladding(uv);
	else if (mode == 4) s = paving(uv);
	else if (mode == 5) s = gravel(uv);
	else if (mode == 6) s = grass(uv);
	else if (mode == 7) s = earth(uv);
	else if (mode == 8) s = concrete(uv);
	else if (mode == 9) s = wood(uv);
	else if (mode == 10) s = steel(uv);
	else if (mode == 11) s = rock(uv);
	else if (mode == 12) s = asphalt(uv);
	else if (mode == 13) s = leather(uv);
	else s = paint(uv);
	COLOR = vec4(clamp(s, 0.0, 1.25), 1.0);
}
