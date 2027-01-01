// Air. Three things in closed form, no marching: distance haze that hides the end of the world, a layer of mist that thins with
// height (the exact integral of an exponential along the view ray) and drifts in banks, and light scattered out of the sun's
// direction. world/sky.gd sets the numbers every frame. Tiers that count every instruction work it out per vertex.
global uniform vec4 fog_dist;         // where the haze begins, 1 / its length, density of the mist at its floor, 1 / its height
global uniform vec4 fog_col;          // colour; height of the floor in a
global uniform vec4 fog_sun;          // what the sun or moon adds when you look towards it; how tight in a
global uniform vec4 fog_dir;          // towards the sun; drift clock in a
global uniform vec4 fog_low;          // glow of street light caught near the ground; 1 / its height in a

vec3 fog_light(vec3 v, float y) {
	float s = pow(max(dot(v, fog_dir.xyz), 0.0), fog_sun.a);
	return fog_col.rgb + fog_sun.rgb * s + fog_low.rgb * exp(-max(y - fog_col.a, 0.0) * fog_low.a);
}

// `d` = from the eye to the point
vec4 fog_at(vec3 d, vec3 eye) {
	float l = length(d); vec3 v = d / max(l, 0.01);
	float a = clamp((l - fog_dist.x) * fog_dist.y, 0.0, 1.0); a = a * a * (3.0 - 2.0 * a);
	float h0 = max(eye.y - fog_col.a, 0.0) * fog_dist.w, dh = clamp(d.y * fog_dist.w, -6.0, 30.0);
	float m = fog_dist.z * l * exp(-h0) * (abs(dh) > 0.01 ? (1.0 - exp(-dh)) / dh : 1.0 - 0.5 * dh);
	// banks: looked up half way along the ray, so that they slide against the ground as you ride
	vec3 q = eye + v * min(l * 0.5, 70.0);
	float b = sin(q.x * 0.047 + fog_dir.a * 0.31 + 1.9 * sin(q.z * 0.033 - fog_dir.a * 0.17)) * sin(q.z * 0.053 - fog_dir.a * 0.23 + 1.3 * sin(q.x * 0.029) + q.y * 0.3);
	m *= 1.0 + 0.75 * b;
	return vec4(fog_light(v, eye.y + d.y * 0.5), 1.0 - (1.0 - a) * exp(-m));
}

// For the sky: what a ray collects on its way out of the mist.
vec4 fog_sky(vec3 v, vec3 eye) {
	float h0 = max(eye.y - fog_col.a, 0.0) * fog_dist.w;
	float m = fog_dist.z / max(fog_dist.w, 1e-4) * exp(-h0) / max(v.y, 0.004);
	return vec4(fog_light(v, eye.y + 30.0), 1.0 - exp(-m));
}
#ifdef FOG_FLAT
varying vec4 v_fog;
#define FOG_VERTEX(wp) v_fog = fog_at((wp) - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD)
#define FOG_FRAGMENT FOG = v_fog
#else
#define FOG_VERTEX(wp)
#define FOG_FRAGMENT FOG = fog_at((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz, CAMERA_POSITION_WORLD)
#endif
