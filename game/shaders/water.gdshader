// The sea: a flat sheet that follows the camera; swell and glitter come from two layers of drifting noise.
shader_type spatial;
render_mode cull_disabled;
//DEFINES
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/fog.gdshaderinc"
uniform sampler2D t_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep = vec3(0.004, 0.034, 0.05);
uniform vec3 shallow = vec3(0.015, 0.09, 0.1);
varying vec3 v_wp;

void vertex() { v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = v_wp.xz; float t = TIME, e = 0.6, far = clamp(-VERTEX.z / 900.0, 0.0, 1.0);
	vec2 u1 = p / 34.0 + vec2(t * 0.021, t * 0.012), u2 = p / 11.0 - vec2(t * 0.03, -t * 0.02);
	float a0 = texture(t_noise, u1).g, b0 = texture(t_noise, u2).r;
	vec2 g = vec2(texture(t_noise, u1 + vec2(0.012, 0.0)).g - a0, texture(t_noise, u1 + vec2(0.0, 0.012)).g - a0) * 5.0
		+ vec2(texture(t_noise, u2 + vec2(0.01, 0.0)).r - b0, texture(t_noise, u2 + vec2(0.0, 0.01)).r - b0) * 3.4;
	vec3 n = normalize(vec3(-g.x, 2.2 + 5.0 * far, -g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float crest = smoothstep(0.66, 0.8, a0 * 0.6 + b0 * 0.4);
	ALBEDO = mix(mix(deep, shallow, a0), vec3(0.5, 0.55, 0.56), crest * 0.5 * (1.0 - far));
	ROUGHNESS = mix(0.09, 0.3, far) + crest * 0.4;
	SPECULAR = 0.5;
	// the sea lies far below the mist on the road: count no more of it than there is above the mist's floor, and thin that out short of
	// the horizon, or the sea would vanish
	vec3 d = v_wp - CAMERA_POSITION_WORLD; d.y = max(d.y, min(fog_col.a - CAMERA_POSITION_WORLD.y, 0.0));
	vec4 f = fog_at(d, CAMERA_POSITION_WORLD); f.a *= mix(0.5, 1.0, smoothstep(700.0, 2800.0, length(d)));
	FOG = f;
}
