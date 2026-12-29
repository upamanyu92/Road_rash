# Builds shaders and materials for the current track and quality tier. Tiers switch features with #defines, so a phone on Low
# compiles and runs programs that never mention normal maps, lamps or mirrors.
class_name Mats
extends RefCounted

static var _shaders := {}


static func shader(name_: String, defs: Array = []) -> Shader:
	var key := name_ + "|" + ",".join(defs)
	if _shaders.has(key): return _shaders[key]
	var src: Shader = load("res://shaders/%s.gdshader" % name_)
	var s := src
	if not defs.is_empty():
		s = Shader.new()
		s.code = src.code.replace("//DEFINES", "\n".join(defs.map(func(d: String) -> String: return "#define " + d)))
	_shaders[key] = s
	return s


static func make(name_: String, defs: Array = [], params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(name_, defs)
	for k: String in params: m.set_shader_parameter(k, params[k])
	return m
