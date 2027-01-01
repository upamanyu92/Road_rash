# The baked materials, each tiled twice and lit from the side: -- out=/tmp/x.png size=1024 only=0,1,2 zoom=2 ang=0.9 tone=1
extends SceneTree
var arg := {}
func _init() -> void:
	for a in OS.get_cmdline_user_args(): arg[a.get_slice("=", 0)] = a.get_slice("=", 1)
	_run.call_deferred()
func _run() -> void:
	var lab := TexLab.new()
	root.add_child(lab)
	lab.open()
	var size := int(arg.get("size", "1024"))
	var t := Time.get_ticks_msec()
	await lab.materials(size)
	lab.close()
	print("baked %d, loaded %d in %d ms, puddle level for a third: %.4f" % [lab.baked, lab.loaded, Time.get_ticks_msec() - t, lab.puddle_level(1.0 / 3.0)])
	var list: Array = range(TexLab.ASPHALT + 3) if not arg.has("only") else Array(arg.only.split(",")).map(func(x: String) -> int: return int(x))
	var sh := Shader.new()
	sh.code = """shader_type canvas_item; render_mode unshaded, blend_disabled;
uniform sampler2DArray t_mats : filter_linear_mipmap, repeat_enable; uniform sampler2D t_one : filter_linear_mipmap, repeat_enable; uniform int k = 0; uniform float zoom = 2.0; uniform vec3 col = vec3(0.3); uniform float tone = 0.0; uniform float ang = 0.9;
void fragment() { vec2 uv = UV * zoom; vec4 a = k >= 0 ? texture(t_mats, vec3(uv, float(k))) : texture(t_one, uv); vec2 s = (a.rg * 2.0 - 1.0) * 1.6; vec3 n = normalize(vec3(-s, 1.0)), l = normalize(vec3(-sin(ang), -sin(ang) * 0.7, cos(ang))), v = normalize(vec3(0.0, 0.5, 1.0)), h = normalize(l + v);
float r = a.b * a.b, d = dot(n, h) * dot(n, h) * (r * r - 1.0) + 1.0; vec3 c = col * a.a * 1.25; c = tone > 0.5 ? c * 1.4 : c * (0.35 + 2.0 * max(dot(n, l), 0.0)) + 0.04 * r * r / (d * d) * max(dot(n, l), 0.0); COLOR = vec4(pow(c, vec3(0.4545)), 1.0); }"""
	var cols := [Color(0.25, 0.1, 0.06), Color(0.3, 0.27, 0.22), Color(0.34, 0.3, 0.24), Color(0.2, 0.22, 0.24), Color(0.2, 0.2, 0.2), Color(0.25, 0.23, 0.2), Color(0.1, 0.16, 0.04), Color(0.4, 0.26, 0.15), Color(0.3, 0.3, 0.28), Color(0.22, 0.13, 0.07), Color(0.2, 0.2, 0.21), Color(0.3, 0.22, 0.16), Color(0.08, 0.08, 0.085), Color(0.12, 0.12, 0.12), Color(0.5, 0.05, 0.03)]
	var w := 400
	var across := mini(5, list.size())
	var g := Node2D.new()
	for i in list.size():
		var k: int = list[i]
		var r := ColorRect.new()
		r.position = Vector2(i % across * w, i / across * w)
		r.size = Vector2(w - 4, w - 4)
		var m := ShaderMaterial.new()
		m.shader = sh
		if k < TexLab.ASPHALT: m.set_shader_parameter("t_mats", lab.tex["mats%d" % (size / 2)])
		else: m.set_shader_parameter("t_one", lab.tex[["asphalt%d" % size, "leather", "paint"][k - TexLab.ASPHALT]])
		m.set_shader_parameter("k", k if k < TexLab.ASPHALT else -1)
		m.set_shader_parameter("zoom", float(arg.get("zoom", "1.0")))
		m.set_shader_parameter("tone", float(arg.get("tone", "0")))
		m.set_shader_parameter("ang", float(arg.get("ang", "0.9")))
		var c: Color = cols[k]
		m.set_shader_parameter("col", Vector3(c.r, c.g, c.b))
		r.material = m
		g.add_child(r)
	var im: Image = await lab.shot(g, across * w, ceili(list.size() / float(across)) * w)
	im.convert(Image.FORMAT_RGB8)
	im.save_png(arg.get("out", "/tmp/shots/tex.png"))
	quit()
