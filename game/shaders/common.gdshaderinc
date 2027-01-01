// Shared by the world shaders.
float hash11(float p) { p = fract(p * 0.1031); p *= p + 33.33; p *= p + p; return fract(p); }
float hash12(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec2 hash22(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy); }

// The shared material array, t_mats (core/texlab.gd): RG = slope of the surface along u and v, B = roughness, A = tone with the shade
// of the hollows in it. Layers, and how many metres one tile covers:
const float M_BRICK = 0.0; const float M_ASHLAR = 1.0; const float M_STUCCO = 2.0; const float M_CLADDING = 3.0; const float M_PAVING = 4.0; const float M_GRAVEL = 5.0;
const float M_GRASS = 6.0; const float M_EARTH = 7.0; const float M_CONCRETE = 8.0; const float M_WOOD = 9.0; const float M_STEEL = 10.0; const float M_ROCK = 11.0;
const vec2 T_BRICK = vec2(1.92, 1.74); const float T_ASHLAR = 2.4; const float T_STUCCO = 3.0; const float T_CLADDING = 2.0; const float T_PAVING = 2.4; const float T_GRAVEL = 1.2;
const float T_GRASS = 1.8; const float T_EARTH = 3.0; const float T_CONCRETE = 2.0; const float T_WOOD = 1.2; const float T_STEEL = 1.5; const float T_ROCK = 4.0; const float T_ASPHALT = 2.4;
vec2 slope_of(vec4 m) { return (m.rg * 2.0 - 1.0) * 1.6; }
// The normal of a surface at `p` (view space) whose picture, laid out by `uv`, has slope `s`: directions come from how the two change
// from pixel to pixel, so nothing needs tangents.
vec3 bend(vec3 n, vec3 dx, vec3 dy, vec2 ux, vec2 uy, vec2 s) {
	float det = ux.x * uy.y - ux.y * uy.x; if (abs(det) < 1e-14) return n;
	return normalize(n - normalize((dx * uy.y - dy * ux.y) / det) * s.x - normalize((dy * ux.x - dx * uy.x) / det) * s.y);
}

// Street lamps stand at fixed places in every 60 m of city road: right side at 15 m, left side at 45 m. That makes their light a
// function of the road coordinates (x metres right of the centre line, y up, s metres along), with no light nodes involved.
const float LAMP_H = 8.1;
vec3 lamp_pos(float k) { return vec3(mod(k, 2.0) < 0.5 ? 3.7 : -3.7, LAMP_H, k * 30.0 + 15.0); }      // over the road, k-th lamp
float lamp_light(vec3 p, vec3 n) {
	float k = floor(p.z / 30.0), e = 0.0;
	for (float i = -1.0; i <= 1.0; i += 1.0) {
		vec3 l = lamp_pos(k + i) - p; float d2 = dot(l, l), c = max(l.y, 0.0) / sqrt(d2);
		e += max(dot(n, l) / sqrt(d2), 0.0) * c * c / (1.0 + d2 * 0.016);       // shaded lamp head: most of it goes straight down
	}
	return e;
}
// Long streaks the lamps draw on wet asphalt. v = towards the eye, in road axes.
float lamp_streak(vec2 rd, vec3 n, vec3 v, float gloss) {
	float k = floor(rd.y / 30.0), e = 0.0, dir = v.z > 0.0 ? -1.0 : 1.0;
	for (float i = 0.0; i < 5.0; i += 1.0) {
		vec3 l = normalize(lamp_pos(k + i * dir) - vec3(rd.x, 0.0, rd.y)), h = normalize(l + v);
		float nh = max(dot(n, h), 0.0), a = nh * nh;
		e += pow(a, gloss);
	}
	return e;
}
// Roadside things know where the lamps are from their chunk's frame: a point on the centre line half way along it (30 m into the
// pattern) and the heading there. Good to a metre or so over the length of a chunk. Without a frame there is no light.
vec3 road_axes(vec3 v, float heading) { float c = cos(heading), s = sin(heading); return vec3(dot(v.xz, vec2(-c, s)), v.y, dot(v.xz, vec2(s, c))); }
