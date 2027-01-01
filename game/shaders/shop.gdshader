// Shop windows: one quad each, with a real room behind it. The line of sight is carried to a row of goods just behind the glass and on
// to the far wall, the sides, the floor or the ceiling lights. Instance colour = light inside (a = how bright; 0 = shutter down),
// instance custom = (which shop, width, height in metres, random number). Pictures come from the print atlas (core/paint.gd).
shader_type spatial;
//DEFINES
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/fog.gdshaderinc"
uniform sampler2D t_print : source_color, filter_linear_mipmap, repeat_disable;
uniform float u_glow = 1.0;
uniform float u_day = 0.0;
uniform vec2 back0 = vec2(0.0);        // first picture of a far wall and of a window display, one picture's size, all in atlas UV
uniform vec2 show0 = vec2(0.0);
uniform vec2 pic = vec2(0.1);
varying flat vec4 v_c;
varying flat vec4 v_l;
varying vec2 v_m;

void vertex() {
	v_c = INSTANCE_CUSTOM;
	v_l = COLOR;
	v_m = vec2(UV.x, 1.0 - UV.y) * INSTANCE_CUSTOM.yz;
	FOG_VERTEX((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

vec4 art(vec2 at, vec2 q, vec2 dx, vec2 dy) { q = clamp(q, vec2(0.004), vec2(0.996)); return textureGrad(t_print, at + vec2(v_c.x * pic.x * 1.0 + q.x * pic.x, (1.0 - q.y) * pic.y), dx, dy); }

void fragment() {
	vec2 dim = v_c.yz, q = v_m / dim; vec2 dx = dFdx(q) * pic, dy = dFdy(q) * pic * vec2(1.0, 1.0);
	float lit = v_l.a * 4.0 * u_glow + u_day, flick = 1.0;
	ROUGHNESS = 0.05; SPECULAR = 0.5; ALBEDO = vec3(0.012);
#ifdef NORMALS
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), across = cross(up, NORMAL);
	vec2 k = -vec2(dot(VIEW, across), dot(VIEW, up)) / max(dot(VIEW, NORMAL), 0.06);
#else
	vec2 k = vec2(0.0);
#endif
	if (v_l.a < 0.004) {                 // shutter
		float y = v_m.y * 9.0, rib = abs(fract(y) - 0.5);
		ALBEDO = vec3(0.13, 0.135, 0.14) * (0.5 + rib) * (0.7 + 0.3 * hash12(vec2(floor(y), v_c.w))); ROUGHNESS = 0.5;
#ifdef NORMALS
		NORMAL = normalize(NORMAL + up * (fract(y) - 0.5) * 0.9);
#endif
		vec4 tag = art(show0, q, dx, dy); ALBEDO = mix(ALBEDO, v_l.rgb * 0.5, tag.a * 0.35);
	} else {
		float deep = 3.4; vec2 t = (step(vec2(0.0), k) * dim - v_m) / (k + vec2(1e-4) * sign(k + vec2(1e-6))); float z = min(deep, min(t.x, t.y));
		vec3 h = vec3(v_m + k * z, z), c;
		if (z >= deep) c = art(back0, h.xy / dim, dx, dy).rgb;
		else if (t.y < t.x) c = k.y > 0.0 ? vec3(0.5) + 3.0 * smoothstep(0.3, 0.24, abs(fract(h.z / 1.3) - 0.5)) * smoothstep(0.42, 0.38, abs(fract(h.x / 1.5) - 0.5)) : vec3(0.3, 0.27, 0.23) * (0.7 + 0.5 * mod(floor(h.x * 2.0) + floor(h.z * 2.0), 2.0));
		else c = art(back0, vec2(h.z / deep * 0.6 + 0.2, h.y / dim.y), dx * 2.0, dy).rgb * 0.75;
		c *= 0.55 + 0.6 * h.y / dim.y - 0.06 * z;
		vec2 d = (v_m + k * 0.5) / dim;
		if (min(d.x, d.y) > 0.0 && max(d.x, d.y) < 1.0) { vec4 g = art(show0, d, dx, dy); c = mix(c, g.rgb * 1.3, g.a * step(0.5, z)); }
		EMISSION = c * v_l.rgb * lit;
	}
	FOG_FRAGMENT;
}
