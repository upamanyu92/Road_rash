# The race HUD. Every element is its own canvas item that redraws only when what it shows has changed.
class_name Hud
extends Control


class Item:
	extends Control
	var fn: Callable
	var key: Variant = null

	func _init(f: Callable) -> void:
		fn = f
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void: fn.call(self)

	func show_if_new(k: Variant) -> void:
		if typeof(k) == typeof(key) and k == key: return
		key = k
		queue_redraw()


signal pause_pressed
signal cam_pressed

var safe := Vector4.ZERO              # left, top, right, bottom insets in dp
var total := 10
var weapon_label := "FISTS"

var _h := {}
var _it := {}
var _msg_t := 9.0
var _msg := ["", "info"]
var _count_t := 9.0
var _count := ""
var _lights := -1
var _tower: Array = [{}, 1, {}]
var _short := false
var _tall := false
var _slot := Vector2.ZERO             # size the layout was made for
var _btn: Array[Button] = []


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	for q: Array in [["shade", _draw_shade], ["pos", _draw_pos], ["prog", _draw_prog], ["dots", _draw_dots], ["labels", _draw_labels], ["vitals", _draw_vitals], ["target", _draw_target], ["dial", _draw_dial], ["speed", _draw_speed],
			["tower", _draw_tower], ["lights", _draw_lights], ["tags", _draw_tags], ["msg", _draw_msg], ["count", _draw_count]]:
		var i := Item.new(q[1])
		i.name = q[0]
		_it[q[0]] = i
		add_child(i)
	for q: Array in [["CAM", cam_pressed], ["II", pause_pressed]]:
		var b := Kit.button(q[0], (q[1] as Signal).emit, Kit.txt(), 13, Vector2i(4, 4))
		b.focus_mode = FOCUS_NONE
		add_child(b)
		_btn.append(b)


func _txt(c: CanvasItem, f: Font, s: String, p: Vector2, size_: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	c.draw_string_outline(f, p, s, align, w, size_, 4, Color(0.02, 0.02, 0.03, 0.62))       # has to hold against a bright sky
	c.draw_string(f, p, s, align, w, size_, Color(col, maxf(col.a, 0.86)))


static func skew(c: CanvasItem, r: Rect2, col: Color, k := 0.33) -> void:
	var d := r.size.y * k * 0.5
	c.draw_colored_polygon(PackedVector2Array([r.position + Vector2(d, 0), Vector2(r.end.x + d, r.position.y), r.end - Vector2(d, 0), Vector2(r.position.x - d, r.end.y)]), col)


func _meter(c: CanvasItem, r: Rect2, v: float, a: Color, b: Color) -> void:
	skew(c, r, Color(0, 0, 0, 0.5))
	var w := r.size.x * clampf(v, 0.0, 1.0)
	if w > 0.5:
		var d := r.size.y * 0.165
		var y0 := r.position.y + 1.0
		var y1 := r.end.y - 1.0
		var x0 := r.position.x
		c.draw_polygon(PackedVector2Array([Vector2(x0 + d, y0), Vector2(x0 + w + d, y0), Vector2(x0 + w - d, y1), Vector2(x0 - d, y1)]), PackedColorArray([a, a.lerp(b, v), a.lerp(b, v), a]))


func layout() -> void:
	_slot = size
	_short = size.y <= 520.0
	_tall = size.y > size.x
	var x0 := maxf(14.0, safe.x)
	var x1 := size.x - maxf(14.0, safe.z)
	var y0 := maxf(8.0, safe.y)
	for k: String in _it:
		_it[k].position = Vector2.ZERO
		_it[k].size = size
		_it[k].key = null
	_it.shade.queue_redraw()
	_btn[1].size = Vector2(42, 42)
	_btn[0].size = Vector2(42, 42)
	_btn[1].position = Vector2(x1 - 42, y0)
	_btn[0].position = Vector2(x1 - 42 - 50, y0)
	var ps := 78.0 if _short else 100.0
	_it.pos.position = Vector2(x0, y0 - 4.0)
	var pe := x1 - 100.0 - (0.0 if _tall else 84.0)
	_it.prog.position = Vector2(x0 + ps + 30.0, y0 + 10.0)
	_it.prog.size = Vector2(pe - _it.prog.position.x - 8.0, 30)
	_it.dots.position = _it.prog.position
	_it.dots.size = _it.prog.size
	_it.labels.position = _it.prog.position
	_it.labels.size = _it.prog.size
	var vw := minf(190.0, size.x * 0.34)
	_it.vitals.position = Vector2(x0, y0 + (54.0 if _short else 76.0)) if not _tall else Vector2(x0, size.y - 262.0 - safe.w)
	_it.vitals.size = Vector2(vw, 64)
	_it.target.position = Vector2(x1 - vw, y0 + (54.0 if _short else 76.0)) if not _tall else Vector2(x1 - vw, size.y - 380.0 - safe.w)
	_it.target.size = Vector2(vw, 34)
	var dw := 170.0 if _short or _tall else 210.0
	_it.dial.position = Vector2(size.x * 0.5 - dw * 0.5, size.y - maxf(10.0, safe.w) - dw * 0.55 - 30.0) if not _tall else Vector2(size.x * 0.5 - dw * 0.5, y0 + 116.0)
	_it.dial.size = Vector2(dw, dw * 0.55 + 28.0)
	_it.speed.position = _it.dial.position
	_it.speed.size = _it.dial.size
	_it.tower.position = Vector2(x0, y0 + (122.0 if _short else 166.0)) if not _tall else Vector2(x0, y0 + 250.0)
	_it.tower.size = Vector2(150.0 if _short else 188.0, 84)
	_it.lights.position = Vector2(size.x * 0.5 - 84.0, y0 + 52.0 if not _tall else y0 + 84.0)
	_it.lights.size = Vector2(168, 40)
	_it.tags.position = Vector2.ZERO
	_it.msg.position = Vector2(0, size.y * 0.27)
	_it.msg.size = Vector2(size.x, 70)
	_it.msg.pivot_offset = _it.msg.size * 0.5
	_it.count.position = Vector2(0, size.y * 0.24)
	_it.count.size = Vector2(size.x, 200)
	_it.count.pivot_offset = _it.count.size * 0.5


func begin(total_: int) -> void:
	total = total_
	_msg_t = 9.0
	_count_t = 9.0
	for k: String in _it: _it[k].key = null


# ------------------------------------------------------------- content
# h: pos, progress, dots [[p, cop]], dist, total_km, time, cash, hp, bike, weapon, target {name, hp} or null, speed, rpm, gear, nitro, cop, draft
func update(h: Dictionary) -> void:
	if size != _slot: layout()
	_h = h
	_it.pos.show_if_new(h.pos)
	_it.prog.show_if_new(int(h.progress * 500.0))
	var dk := ""
	for d: Vector2 in h.dots: dk += "%d," % int(d.x * 220.0)
	_it.dots.show_if_new(dk)
	_it.labels.show_if_new([int(h.dist / 100.0), int(h.time * 10.0), int(h.cash)])
	_it.vitals.show_if_new([int(h.hp * 50.0), int(h.bike * 50.0), h.weapon])
	_it.target.show_if_new([h.target.name, int(h.target.hp * 50.0)] if h.target != null else 0)
	_it.dial.show_if_new([int(h.rpm * 50.0), int(h.nitro * 60.0)])
	_it.speed.show_if_new([int(roundf(h.speed)), h.gear])
	_it.tags.show_if_new([h.draft, h.cop and int(Time.get_ticks_msec() / 220) % 2 == 0, h.cop])


func tower(t: Array) -> void:
	_tower = t
	_it.tower.show_if_new(str(t))


func lights(n: int) -> void:
	_lights = n
	_it.lights.show_if_new(n)


func message(text: String, kind := "info") -> void:
	_msg = [text, kind]
	_msg_t = 0.0
	_it.msg.queue_redraw()


func countdown(text: String) -> void:
	_count = text
	_count_t = 0.0
	_it.count.queue_redraw()


func _process(dt: float) -> void:
	if _msg_t < 1.7:
		_msg_t += dt
		var t := _msg_t / 1.6
		var m: Control = _it.msg
		m.modulate.a = clampf(t / 0.12, 0, 1) if t < 0.75 else clampf(1.0 - (t - 0.75) / 0.25, 0, 1)
		var s := lerpf(1.5, 1.0, ease(clampf(t / 0.12, 0, 1), 0.4))
		m.scale = Vector2(s, s)
		m.position.y = size.y * 0.27 - 16.0 * clampf((t - 0.75) / 0.25, 0, 1)
		if t >= 1.0: m.modulate.a = 0.0
	if _count_t < 1.0:
		_count_t += dt
		var t := _count_t / 0.9
		var m: Control = _it.count
		m.modulate.a = clampf(t / 0.18, 0, 1) if t < 0.7 else clampf(1.0 - (t - 0.7) / 0.3, 0, 1)
		var s := lerpf(2.2, 1.0, ease(clampf(t / 0.18, 0, 1), 0.4)) if t < 0.7 else lerpf(1.0, 0.8, clampf((t - 0.7) / 0.3, 0, 1))
		m.scale = Vector2(s, s)
		if t >= 1.0: m.modulate.a = 0.0


# ------------------------------------------------------------- drawing
func _draw_shade(c: Item) -> void:
	c.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, 74), Vector2(0, 74)]), PackedColorArray([Color(0, 0, 0, 0.6), Color(0, 0, 0, 0.6), Color(0, 0, 0, 0), Color(0, 0, 0, 0)]))


func _draw_pos(c: Item) -> void:
	if _h.is_empty(): return
	var px := 46 if _short else 58
	var f := Kit.slant()
	var s := str(_h.pos)
	_txt(c, f, s, Vector2(0, px * 0.86), px, Kit.INK)
	var w := f.get_string_size(s, 0, -1, px).x + 3.0
	_txt(c, f, U.ordinal(_h.pos), Vector2(w, px * 0.5), int(px * 0.42), Kit.ACC2)
	_txt(c, Kit.disp(false), "/ %d" % total, Vector2(w + 6, px * 0.86), int(px * 0.38), Kit.DIM)


func _draw_prog(c: Item) -> void:
	if _h.is_empty(): return
	var w := c.size.x
	c.draw_style_box(Kit.box(Color(1, 1, 1, 0.2), Color.TRANSPARENT, 3, 0, 0), Rect2(0, 0, w, 6))
	var p: float = w * _h.progress
	if p > 6.0: c.draw_style_box(Kit.box(Kit.ACC, Color.TRANSPARENT, 3, 0, 0), Rect2(0, 0, p, 6))


func _draw_dots(c: Item) -> void:
	if _h.is_empty(): return
	var w := c.size.x
	for d: Vector2 in _h.dots:
		if d.x < 0.0: continue
		var cop := d.y > 0.5
		c.draw_rect(Rect2(w * d.x - 2, -3, 4, 12), Color("#4aa3ff") if cop else Color(1, 1, 1, 0.75))
	c.draw_rect(Rect2(w * float(_h.progress) - 4, -6, 8, 18), Kit.ACC2)


func _draw_labels(c: Item) -> void:
	if _h.is_empty(): return
	var f := Kit.txt(false)
	_txt(c, f, "%.1f / %s KM" % [_h.dist / 1000.0, _h.total_km], Vector2(0, 26), 14, Kit.DIM)
	_txt(c, f, U.clock(_h.time), Vector2(c.size.x - 70, 26), 14, Kit.DIM, HORIZONTAL_ALIGNMENT_RIGHT, 70)
	if not _tall: _txt(c, Kit.disp(false), "$" + U.money(_h.cash), Vector2(c.size.x + 8, 17), 28, Kit.ACC2, HORIZONTAL_ALIGNMENT_RIGHT, 76)


func _draw_vitals(c: Item) -> void:
	if _h.is_empty(): return
	var f := Kit.txt()
	var w := c.size.x
	for q: Array in [["RIDER", 0.0, _h.hp, Color("#3bd17a"), Color("#b8f04a")], ["BIKE", 17.0, _h.bike, Color("#ffb020"), Color("#ff4a1f")]]:
		_txt(c, f, q[0], Vector2(0, q[1] + 10), 11, Kit.DIM)
		_meter(c, Rect2(46, q[1] + 2, w - 48, 9), q[2], q[3], q[4])
	_txt(c, Kit.disp(false), _h.weapon, Vector2(0, 54), 21, Kit.ACC2)


func _draw_target(c: Item) -> void:
	if _h.is_empty() or _h.target == null: return
	_txt(c, Kit.txt(), _h.target.name, Vector2(0, 12), 13, Color("#ffb9a8"), HORIZONTAL_ALIGNMENT_RIGHT, c.size.x)
	_meter(c, Rect2(2, 18, c.size.x - 4, 9), _h.target.hp, Color("#ff4a3a"), Color("#ff8a3a"))


func _draw_dial(c: Item) -> void:
	if _h.is_empty(): return
	var w := c.size.x
	var r := w * 0.44
	var m := Vector2(w * 0.5, w * 0.5)
	c.draw_arc(m, r, PI, TAU, 40, Color(0, 0, 0, 0.45), w * 0.06, true)
	var v: float = _h.rpm
	if v > 0.01: c.draw_arc(m, r, PI, PI + PI * v, maxi(3, int(40 * v)), Color("#ff4a1f") if v > 0.88 else Kit.ACC2, w * 0.035, true)
	var nr := Rect2(w * 0.5 - 75, w * 0.55 - 2, 150, 8)
	_meter(c, nr, _h.nitro, Color("#27c4ff"), Color("#9be7ff"))
	_txt(c, Kit.txt(), "NITRO", Vector2(0, nr.end.y + 13), 11, Color("#8fdcff"), HORIZONTAL_ALIGNMENT_CENTER, w)


func _draw_speed(c: Item) -> void:
	if _h.is_empty(): return
	var w := c.size.x
	var px := int(w * 0.325)
	_txt(c, Kit.slant(), str(int(roundf(_h.speed))), Vector2(0, w * 0.4), px, Kit.INK, HORIZONTAL_ALIGNMENT_CENTER, w)
	_txt(c, Kit.txt(), "KM/H", Vector2(0, w * 0.49), 13, Kit.DIM, HORIZONTAL_ALIGNMENT_CENTER, w)
	_txt(c, Kit.disp(false), str(_h.gear), Vector2(w * 0.8, w * 0.24), 24, Kit.ACC2)


func _draw_tower(c: Item) -> void:
	var y := 0.0
	var fs := 12 if _short else 14
	for k in 3:
		var me := k == 1
		var row: Dictionary = {"pos": _tower[1], "name": "YOU", "gap": NAN} if me else _tower[k]
		if row.is_empty(): continue
		c.draw_rect(Rect2(0, y, c.size.x, 24), Color(0.24, 0.16, 0.03, 0.74) if me else Color(0.03, 0.03, 0.043, 0.62))
		c.draw_rect(Rect2(0, y, 3, 24), Kit.ACC2 if me else Color(1, 1, 1, 0.28))
		c.draw_string(Kit.disp(false), Vector2(4, y + 19), str(row.pos), HORIZONTAL_ALIGNMENT_CENTER, 22, 19, Kit.INK)
		c.draw_string(Kit.txt(), Vector2(30, y + 17), row.name, HORIZONTAL_ALIGNMENT_LEFT, c.size.x - 74, fs, Kit.ACC2 if me else Kit.INK)
		if not is_nan(row.gap): c.draw_string(Kit.txt(), Vector2(c.size.x - 48, y + 17), ("−" if row.gap >= 0.0 else "+") + "%.1f" % minf(99.9, absf(row.gap)), HORIZONTAL_ALIGNMENT_RIGHT, 42, fs, Kit.DIM)
		y += 26.0


func _draw_lights(c: Item) -> void:
	if _lights < 0: return
	c.draw_style_box(Kit.box(Color("#060607"), Color("#2a2a2e"), 9, 0, 0), Rect2(0, 0, 168, 38))
	for i in 5:
		var p := Vector2(22 + i * 31, 19)
		if i < _lights:
			for k in 4: c.draw_circle(p, 20.0 - k * 3.0, Color(1.0, 0.15, 0.08, 0.1), true, -1, true)
		c.draw_circle(p, 11, Color("#ff2414") if i < _lights else Color("#2a0707"), true, -1, true)


func _draw_tags(c: Item) -> void:
	if _h.is_empty(): return
	if _h.draft:
		var r := Rect2(size.x * 0.5 - 76, size.y - maxf(14.0, safe.w) - (142.0 if _short else 176.0), 152, 26) if not _tall else Rect2(size.x - 134 - safe.z, maxf(8.0, safe.y) + 256, 120, 24)
		c.draw_style_box(Kit.box(Color(0.04, 0.12, 0.17, 0.6), Color(0.47, 0.84, 1.0, 0.5), 4, 0, 0), r)
		c.draw_string(Kit.disp(false), r.position + Vector2(0, r.size.y - 6), "SLIPSTREAM", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20 if not _tall else 16, Color("#9be7ff"))
	if _h.cop:
		var y := maxf(8.0, safe.y) + (58.0 if not _tall else 290.0)
		var r := Rect2(size.x * 0.5 - 58, y, 116, 28)
		c.draw_style_box(Kit.box(Color("#dd1111") if c.key is Array and c.key[1] else Color("#1166ff"), Color.TRANSPARENT, 4, 0, 0), r)
		c.draw_string(Kit.disp(false), r.position + Vector2(0, 22), "POLICE", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 23, Color.WHITE)


func _draw_msg(c: Item) -> void:
	var px := int(clampf(size.x * 0.07, 34, 60))
	var f := Kit.slant()
	var w := f.get_string_size(_msg[0], 0, -1, px).x
	if w > size.x - 24.0: px = int(px * (size.x - 24.0) / w)
	_txt(c, f, _msg[0], Vector2(0, 52), px, {"good": Kit.GOOD, "bad": Kit.BAD, "warn": Color("#6ab7ff")}.get(_msg[1], Kit.ACC2), HORIZONTAL_ALIGNMENT_CENTER, size.x)


func _draw_count(c: Item) -> void:
	_txt(c, Kit.slant(), _count, Vector2(0, 150), int(clampf(size.x * 0.24, 110, 180)), Kit.INK, HORIZONTAL_ALIGNMENT_CENTER, size.x)
