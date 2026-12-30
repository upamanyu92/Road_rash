// Bikes, riders, cars and street furniture. One program for all of them: the mesh carries colour, roughness, metal, emission and a
// surface mode per vertex; the instance carries a tint and one number (brake light, skin tone).
shader_type spatial;
//DEFINES
#ifdef STENCIL
stencil_mode write, 1;
#endif
uniform vec3 skins[10];
uniform float u_head = 1.0;      // headlight, tail light and lamp brightness
uniform float u_tail = 1.0;
uniform float u_lamp = 0.0;
#ifdef NORMALS
uniform sampler2D t_leather : filter_linear_mipmap, repeat_enable;       // RG normal, B roughness, A tone
uniform sampler2D t_paint : filter_linear_mipmap, repeat_enable;
#endif
varying vec3 v_col;
varying vec3 v_pbr;
varying vec3 v_em;
varying vec3 v_obj;
varying vec3 v_on;
varying flat int v_mode;

void vertex() {
	vec3 base = COLOR.rgb * COLOR.rgb;
	int mode = int(CUSTOM0.a * 15.94 + 0.5);
	vec3 tint = mode == 6 ? skins[int(INSTANCE_CUSTOM.a + 0.5)] : mix(vec3(1.0), INSTANCE_CUSTOM.rgb, COLOR.a);
	v_col = base * tint;
	v_pbr = CUSTOM0.rgb;
	v_mode = mode;
	v_obj = VERTEX;
	v_on = NORMAL;
	float e = 0.0;
	if (mode == 7) e = u_tail * (0.3 + 0.7 * INSTANCE_CUSTOM.a);
	else if (mode == 8) e = u_head;
	else if (mode == 9) e = 0.02;
	else if (mode == 10) e = 0.02;
	else if (mode == 11) e = u_lamp > 0.0 ? 0.9 : 0.5;
	else if (mode == 12) e = step(0.0, sin(TIME * 15.0 + base.b * 3.1416));
	else if (mode == 13) e = u_lamp;
	else if (mode == 14) e = 1.0;
	v_em = base * tint * e * CUSTOM0.b * 8.0;
}

#ifdef NORMALS
vec4 tri(sampler2D t, vec3 p, vec3 w) { return texture(t, p.zy) * w.x + texture(t, p.xz) * w.y + texture(t, p.xy) * w.z; }
#endif

void fragment() {
	vec3 col = v_col; float rough = v_pbr.x;
#ifdef NORMALS
	// leather and pads get their grain, paint its orange peel, flakes and dust; close up only, it is invisible past a few metres
	float near = smoothstep(-16.0, -5.0, VERTEX.z);
	if (near > 0.0 && (v_mode == 3 || v_mode == 4 || v_mode == 5)) {
		vec3 w = pow(abs(v_on), vec3(4.0)); w /= w.x + w.y + w.z;
		vec4 t = v_mode == 3 ? tri(t_paint, v_obj * 2.4, w) : tri(t_leather, v_obj * (v_mode == 4 ? 7.0 : 11.0), w);
		vec2 n = (t.rg * 2.0 - 1.0) * near * (v_mode == 3 ? 0.10 : 0.55);
		vec3 dx = normalize(dFdx(VERTEX)), b = normalize(cross(NORMAL, dx)); dx = cross(b, NORMAL);
		NORMAL = normalize(NORMAL + dx * n.x + b * n.y);
		rough = v_mode == 3 ? mix(rough, rough * (0.55 + 0.9 * t.b), near) : mix(rough, clamp(rough + (t.b - 0.55) * 0.5, 0.2, 1.0), near);
		col *= mix(1.0, t.a * 1.25, near * 0.8);
	}
#endif
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = v_pbr.y;
	SPECULAR = v_mode == 15 ? 0.7 : 0.5;
	EMISSION = v_em;
}
