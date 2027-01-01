// Grass along the verge: blades made of triangles, no cut-outs, so they cost little to fill. One instance is a patch of a dozen blades in
// the colour of the soil it grows in; instance custom = colour of its flowers (black: none). Mesh (world/flora.gd, turf()): VERTEX is
// a point on the middle line of a blade, NORMAL points to its edge, UV = (half width, how far up), UV2 = (random number, 1 for a flower).
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
//DEFINES
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/fog.gdshaderinc"
uniform vec3 back_light = vec3(0.0);
uniform float reach = 60.0;           // blades shrink into the ground before this
varying vec3 v_col;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz, side = NORMAL; float t = UV.y, d = distance(o, CAMERA_POSITION_WORLD), there = smoothstep(reach, reach * 0.6, d);
	if (UV2.y > 0.5) { v_col = INSTANCE_CUSTOM.rgb * (0.8 + 0.4 * UV2.x); there *= step(0.02, max(v_col.r, max(v_col.g, v_col.b))); }
	else v_col = COLOR.rgb * mix(0.45, 1.12, t) * (0.74 + 0.42 * UV2.x);
	VERTEX += side * UV.x * (1.0 + d * 0.06);           // never much thinner than a pixel, or they would flicker
	float w = TIME * 2.1 + dot(o.xz, vec2(0.31, 0.23));
	VERTEX.xz += vec2(sin(w + UV2.x * 2.0), cos(w * 0.7)) * t * t * 0.07;
	VERTEX *= there;
	NORMAL = normalize(vec3(side.z * 0.4, 1.0, -side.x * 0.4));
	FOG_VERTEX((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	ALBEDO = min(v_col, vec3(1.0));
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) NORMAL = -NORMAL;
#ifdef TRANSLUCENT
	BACKLIGHT = back_light * v_col;
#endif
	FOG_FRAGMENT;
}
