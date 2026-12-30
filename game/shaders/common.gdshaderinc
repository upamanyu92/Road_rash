// Shared by the world shaders.
float hash11(float p) { p = fract(p * 0.1031); p *= p + 33.33; p *= p + p; return fract(p); }
float hash12(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec2 hash22(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy); }

// Street lamps stand at fixed places in every 60 m of city road: right side at 15 m, left side at 45 m. That makes their light a
// function of the road coordinates (x metres right of the centre line, s metres along), with no light nodes involved.
const float LAMP_H = 8.1;
vec3 lamp_pos(float k) { return vec3(mod(k, 2.0) < 0.5 ? 3.7 : -3.7, LAMP_H, k * 30.0 + 15.0); }      // over the road, k-th lamp
float lamp_diffuse(vec2 rd, vec3 n) {
	float k = floor(rd.y / 30.0), e = 0.0;
	for (float i = -1.0; i <= 1.0; i += 1.0) {
		vec3 l = lamp_pos(k + i) - vec3(rd.x, 0.0, rd.y); float d2 = dot(l, l);
		float c = l.y / sqrt(d2);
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
