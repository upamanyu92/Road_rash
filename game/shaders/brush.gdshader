// One dab per instance: ellipse, line with round ends, or a soft glow. Edges are smoothed to the pixel.
shader_type canvas_item;
render_mode blend_mix, unshaded;
varying vec2 q;
varying flat vec4 k;         // kind, half length, radius, unused

void vertex() { q = UV * 2.0 - 1.0; k = INSTANCE_CUSTOM; }

void fragment() {
	float d;
	if (k.x < 0.5) d = length(q);
	else if (k.x < 1.5) { vec2 p = vec2(q.x * (k.y + k.z), q.y * k.z); d = length(vec2(max(abs(p.x) - k.y, 0.0), p.y)) / k.z; }
	else if (k.x < 2.5) d = length(q);
	else d = 0.0;
	float aa = fwidth(d), a = k.x > 1.5 && k.x < 2.5 ? pow(max(0.0, 1.0 - d), 1.6) : smoothstep(1.0 + aa * 0.5, 1.0 - aa * 0.5, d);
	COLOR = vec4(COLOR.rgb, COLOR.a * (k.x > 2.5 ? 1.0 : a));
}
