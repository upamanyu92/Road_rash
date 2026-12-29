# Paints with thousands of dabs in one draw call, in the order they were made. Used for leaves, needles, cracks, people.
class_name Brush
extends RefCounted

var buf := PackedFloat32Array()
var n := 0


static func hsl(h: float, s: float, l: float, a := 1.0) -> Color:
	s = clampf(s / 100.0, 0.0, 1.0)
	l = clampf(l / 100.0, 0.0, 1.0)
	var c := (1.0 - absf(2.0 * l - 1.0)) * s
	var hp := fposmod(h, 360.0) / 60.0
	var x := c * (1.0 - absf(fmod(hp, 2.0) - 1.0))
	var m := l - c / 2.0
	var q := [Vector3(c, x, 0), Vector3(x, c, 0), Vector3(0, c, x), Vector3(0, x, c), Vector3(x, 0, c), Vector3(c, 0, x)][int(hp) % 6] as Vector3
	return Color(q.x + m, q.y + m, q.z + m, a)


func _put(x: float, y: float, ax: float, ay: float, bx: float, by: float, c: Color, kind: float, half := 0.0, rad := 0.0) -> void:
	buf.append_array(PackedFloat32Array([ax, bx, 0.0, x, ay, by, 0.0, y, c.r, c.g, c.b, c.a, kind, half, rad, 0.0]))
	n += 1


func disc(x: float, y: float, rx: float, ry: float, rot: float, c: Color) -> void:
	_put(x, y, cos(rot) * rx, sin(rot) * rx, -sin(rot) * ry, cos(rot) * ry, c, 0.0)


func glow(x: float, y: float, r: float, c: Color) -> void:
	_put(x, y, r, 0, 0, r, c, 2.0)


func rect(x: float, y: float, w: float, h: float, c: Color) -> void:
	_put(x + w * 0.5, y + h * 0.5, w * 0.5, 0, 0, h * 0.5, c, 3.0)


func line(x0: float, y0: float, x1: float, y1: float, w: float, c: Color) -> void:
	var d := Vector2(x1 - x0, y1 - y0)
	var l := d.length()
	var u := d / l if l > 0.001 else Vector2.RIGHT
	var r := w * 0.5
	var e := l * 0.5 + r
	_put((x0 + x1) * 0.5, (y0 + y1) * 0.5, u.x * e, u.y * e, -u.y * r, u.x * r, c, 1.0, l * 0.5, r)


# Quadratic curve as a run of short lines.
func curve(a: Vector2, b: Vector2, d: Vector2, w0: float, w1: float, c: Color, seg := 6) -> void:
	var p := a
	for k in seg:
		var t := (k + 1.0) / seg
		var q := a.lerp(b, t).lerp(b.lerp(d, t), t)
		line(p.x, p.y, q.x, q.y, lerpf(w0, w1, t), c)
		p = q


# The canvas item that draws it all, `scale` pixels per unit.
func item(scale := 1.0) -> CanvasItem:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	mm.mesh = q
	mm.instance_count = n
	if n: mm.buffer = buf
	var mi := MultiMeshInstance2D.new()
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/brush.gdshader")
	mi.material = m
	mi.scale = Vector2(scale, scale)
	return mi
