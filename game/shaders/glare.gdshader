// What a wet visor makes of a bright lamp: a hot core, a soft ball, thin rays and a long flat streak. Always faces the camera.
// Instance custom = colour, strength; the instance's scale is the radius of the ball.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
//DEFINES
uniform float u_rays = 1.0;
varying vec4 v_c;
varying vec2 v_q;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	float grow = 1.0 + clamp(-c.z / 60.0, 0.0, 2.2);                                       // far lights keep a size on screen
	c.z += min(0.7, s * 0.4);
	v_q = VERTEX.xy * vec2(2.6, 1.0);
	c.xy += v_q * s * grow;
	v_c = INSTANCE_CUSTOM;
	v_c.a *= smoothstep(420.0, 120.0, -c.z);
	POSITION = PROJECTION_MATRIX * c;
}

void fragment() {
	float d = length(v_q), a = max(0.0, 1.0 - d); a *= a;
	float flat_ = max(0.0, 1.0 - abs(v_q.x) / 2.6) * exp(-abs(v_q.y) * 42.0);
	vec2 q = abs(v_q); float ray = exp(-abs(q.x - q.y) * 34.0) + exp(-abs(q.x * 0.42 - q.y) * 26.0) * 0.6;
	ALBEDO = v_c.rgb * v_c.a * (a * 0.3 + a * a * a * a * 1.8 + (flat_ * flat_ * 0.5 + ray * a * 0.35) * u_rays);
}
