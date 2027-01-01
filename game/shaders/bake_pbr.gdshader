// Second pass of the material bake: height (R), roughness (G) and tone (B) come in; out go RG = slope of the surface along u and v
// (0.5 = level, +-1.6 at the ends), B = roughness, A = tone with the dirt and shade of the hollows in it (1.0 stored as 0.8).
shader_type canvas_item;
render_mode blend_disabled, unshaded;
uniform sampler2D t_h : filter_linear, repeat_enable;
uniform vec2 size = vec2(512.0);
uniform vec2 steep = vec2(4.0);        // height range / size of a texel, both in metres
uniform float cavity = 1.0;

float h(vec2 uv) { return texture(t_h, uv).r; }

void fragment() {
	vec2 e = 1.0 / size; vec4 c = texture(t_h, UV);
	float l = h(UV - vec2(e.x, 0.0)), r = h(UV + vec2(e.x, 0.0)), u = h(UV - vec2(0.0, e.y)), d = h(UV + vec2(0.0, e.y));
	float lu = h(UV - e), rd = h(UV + e), ld = h(UV + vec2(-e.x, e.y)), ru = h(UV + vec2(e.x, -e.y));
	vec2 s = vec2((r - l) * 2.0 + ru + rd - lu - ld, (d - u) * 2.0 + ld + rd - lu - ru) * 0.125 * steep;
	// how deep this spot lies among its surroundings, near and a little further out
	float occ = 0.0;
	for (int i = 0; i < 16; i++) {
		float a = float(i) * 2.39996, q = 1.6 + float(i) * 0.75; vec2 o = vec2(cos(a), sin(a)) * q;
		occ += clamp((h(UV + o * e) - c.r) * max(steep.x, steep.y) / q, 0.0, 1.0);
	}
	float ao = 1.0 - clamp(occ / 16.0 * 1.9 * cavity, 0.0, 0.75);
	COLOR = vec4(clamp(s / 3.2 + 0.5, 0.0, 1.0), clamp(c.g + (1.0 - ao) * 0.1, 0.0, 1.0), clamp(c.b * ao * 0.8, 0.0, 1.0));
}
