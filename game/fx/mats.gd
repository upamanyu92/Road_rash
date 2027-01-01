# Builds shaders and materials for the current track and quality tier. Tiers switch features with #defines, so a phone on Low
# compiles and runs programs that never mention normal maps, lamps or mirrors.
class_name Mats
extends RefCounted

# Phones without usable Vulkan get the engine's OpenGL renderer instead of the Mobile one. See port() for what that changes.
static var compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"

static var base: Array = []          # switches every shader gets: FOG_FLAT on tiers that do their fog per vertex

static var _shaders := {}


static func shader(name_: String, defs: Array = []) -> Shader:
	defs = base + defs
	var key := name_ + "|" + ",".join(defs)
	if _shaders.has(key): return _shaders[key]
	var src: Shader = load("res://shaders/%s.gdshader" % name_)
	var s := src
	if compat or not defs.is_empty():
		s = Shader.new()
		s.code = port(src.code.replace("//DEFINES", "\n".join(defs.map(func(d: String) -> String: return "#define " + d))))
	_shaders[key] = s
	return s


static func make(name_: String, defs: Array = [], params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(name_, defs)
	for k: String in params: m.set_shader_parameter(k, params[k])
	return m


# ------------------------------------------------- the OpenGL renderer
# The shaders are written for the Mobile renderer, which works in linear light. The OpenGL one hands over sRGB textures as they
# are and expects colours back in sRGB, so there the code gets conversions at both ends.
static func port(code: String) -> String:
	if not compat or code.contains("shader_type canvas_item"): return code
	var sky := code.contains("shader_type sky")
	var at := code.find("{", code.find("void sky()" if sky else "void fragment()"))
	var depth := 0
	for i in range(at, code.length()):
		if code[i] == "{": depth += 1
		elif code[i] == "}": depth -= 1
		if depth == 0:
			# light added on top is blended in sRGB too: there a plain factor comes closer than converting it
			var out := "\tCOLOR = _enc(COLOR);\n" if sky else "\tALBEDO *= 2.2;\n" if code.contains("blend_add") else "\tALBEDO = _enc(ALBEDO);\n" + ("\tEMISSION = _enc(EMISSION);\n" if code.contains("EMISSION") else "")
			code = code.insert(i, out)
			break
	for t: String in ["t_print", "t_atlas"]: code = code.replace("texture(%s, UV)" % t, "_dec(texture(%s, UV))" % t)
	var fns := """
vec3 _enc(vec3 c) { c = max(c, vec3(0.0)); return mix(12.92 * c, 1.055 * pow(c, vec3(0.41667)) - 0.055, step(vec3(0.0031308), c)); }
vec4 _dec(vec4 c) { return vec4(mix(c.rgb / 12.92, pow((c.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c.rgb)), c.a); }
"""
	return code.insert(code.find(";", code.find("shader_type")) + 1, fns)


# That renderer also reads a missing per-instance colour as black, so every MultiMesh there carries a white one.
static func whiten(m: MultiMesh) -> void:
	if not compat or m.use_colors: return
	m.use_colors = true


static func fill_white(m: MultiMesh) -> void:
	if compat: for i in m.instance_count: m.set_instance_color(i, Color.WHITE)


# Instance data laid out as transform + custom, with a white colour slipped in between.
static func widen(b: PackedFloat32Array, n: int) -> PackedFloat32Array:
	var o := PackedFloat32Array()
	for i in n:
		o.append_array(b.slice(i * 16, i * 16 + 12))
		o.append_array(PackedFloat32Array([1.0, 1.0, 1.0, 1.0]))
		o.append_array(b.slice(i * 16 + 12, i * 16 + 16))
	return o
