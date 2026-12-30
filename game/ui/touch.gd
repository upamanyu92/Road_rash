# On-screen buttons, and the customiser that moves them: position, size, colour, opacity, shadow, glow and press effect.
# Settings live in save.ctl with the same keys as the original game, so an old layout still fits.
class_name TouchPad
extends Control

const IDS := ["tLeft", "tRight", "tNitro", "tKick", "tPunch", "tBrake", "tGas"]
const NAMES := {"tLeft": "STEER LEFT", "tRight": "STEER RIGHT", "tNitro": "NITRO", "tKick": "KICK", "tPunch": "HIT / SWING", "tBrake": "BRAKE", "tGas": "GAS"}
const ACT := {"tLeft": "left", "tRight": "right", "tNitro": "nitro", "tKick": "kick", "tPunch": "punch", "tBrake": "brake", "tGas": "gas"}
# colour, then [w, h, font] on a normal screen and on a short one
const DEF := {
	"tLeft": ["#ffffff", [84, 84, 30], [76, 76, 30]], "tRight": ["#ffffff", [84, 84, 30], [76, 76, 30]],
	"tNitro": ["#6fd3ff", [66, 66, 21], [60, 60, 20]], "tKick": ["#ffffff", [66, 66, 21], [60, 60, 20]],
	"tPunch": ["#ff4a1f", [80, 80, 22], [72, 72, 21]], "tBrake": ["#ffffff", [80, 58, 21], [72, 52, 20]],
	"tGas": ["#3cc86e", [92, 92, 28], [82, 82, 25]],
}
const SWATCH := ["#ffffff", "#ff4a1f", "#ff9a1f", "#ffd23a", "#3cc86e", "#6fd3ff", "#4a7bff", "#b06bff", "#ff5fa2"]
const FX := [["steady", "STEADY"], ["breathe", "BREATHE"], ["flash", "FLASH"], ["ripple", "RIPPLE"]]


class Btn:
	extends Control
	var id := ""
	var pad: TouchPad
	var on := false
	var ripple := 9.0

	func _draw() -> void: pad.draw_key(self)


signal changed

var pad: Pad
var save: SaveGame
var safe := Vector4.ZERO
var keys := {}
var editing := false
var sel := "tGas"
var weapon := false                   # the hit button says SWING when armed
var finish := Callable()              # closes the customiser; also what the back button does while it is open

var _finger := {}                     # touch index -> key id
var _drag := {}
var _t := 0.0


func _init(p: Pad, s: SaveGame) -> void:
	pad = p
	save = s
	save.ctl = clean(save.ctl)
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	for id: String in IDS:
		var k := Btn.new()
		k.id = id
		k.pad = self
		k.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(k)
		keys[id] = k


static func clean(c: Dictionary) -> Dictionary:
	var num := func(d: Dictionary, k: String, lo: float, hi: float, dv: float) -> float: return clampf(float(d[k]), lo, hi) if d.get(k) is float or d.get(k) is int else dv
	var o := {"on": c.get("on") == true, "op": num.call(c, "op", 0.2, 1.0, 1.0), "sh": num.call(c, "sh", 0.0, 100.0, 40.0), "gl": num.call(c, "gl", 0.0, 100.0, 25.0), "fx": "flash", "b": {}}
	for f: Array in FX: if c.get("fx") == f[0]: o.fx = f[0]
	var b: Dictionary = c.b if c.get("b") is Dictionary else {}
	for id: String in IDS:
		var q: Variant = b.get(id)
		if q is Dictionary and q.has("x") and q.has("y"):
			o.b[id] = {"x": num.call(q, "x", 0, 1, 0.5), "y": num.call(q, "y", 0, 1, 0.5), "s": num.call(q, "s", 0.6, 1.8, 1.0), "c": q.c if q.get("c") is String and Color.html_is_valid(q.c) else DEF[id][0]}
	if o.b.size() < IDS.size(): o.on = false
	return o


func short() -> bool: return size.y <= 520.0 or size.x <= 460.0     # the smaller button set


func _stock() -> Dictionary:
	var i := 2 if short() else 1
	var out := {}
	var l := maxf(14.0, safe.x)
	var r := size.x - maxf(14.0, safe.z)
	var bt := size.y - maxf(20.0, safe.w)
	var g := 8.0 if short() else 10.0
	var wh := func(id: String) -> Vector2: return Vector2(DEF[id][i][0], DEF[id][i][1])
	var a: Vector2 = wh.call("tLeft")
	out.tLeft = Vector2(l + a.x * 0.5, bt - a.y * 0.5)
	out.tRight = Vector2(l + a.x * 1.5 + 14.0, bt - a.y * 0.5)
	var gas: Vector2 = wh.call("tGas")
	var br: Vector2 = wh.call("tBrake")
	var pu: Vector2 = wh.call("tPunch")
	var ki: Vector2 = wh.call("tKick")
	var ni: Vector2 = wh.call("tNitro")
	out.tGas = Vector2(r - gas.x * 0.5, bt - gas.y * 0.5)
	out.tBrake = Vector2(r - gas.x - g - br.x * 0.5, bt - br.y * 0.5)
	if size.y > size.x:              # portrait: nitro above, kick and hit side by side
		out.tPunch = Vector2(out.tGas.x, out.tGas.y - gas.y * 0.5 - g - pu.y * 0.5)
		out.tKick = Vector2(out.tBrake.x, out.tPunch.y)
		out.tNitro = Vector2(out.tGas.x, out.tPunch.y - pu.y * 0.5 - g - ni.y * 0.5)
	else:
		out.tPunch = Vector2(out.tGas.x, out.tGas.y - gas.y * 0.5 - g - pu.y * 0.5)
		out.tKick = Vector2(out.tBrake.x, out.tPunch.y + (pu.y - ki.y) * 0.5)
		out.tNitro = Vector2(out.tKick.x - ki.x * 0.5 - g - ni.x * 0.5, out.tKick.y)
	return out


func layout() -> void:
	var c := save.ctl
	var st := _stock()
	var i := 2 if short() else 1
	for id: String in IDS:
		var k: Btn = keys[id]
		var d: Array = DEF[id][i]
		var s: float = c.b[id].s if c.on else 1.0
		k.size = Vector2(d[0], d[1]) * s
		var p: Vector2 = Vector2(c.b[id].x, c.b[id].y) * size if c.on else st[id]
		k.position = (p - k.size * 0.5).clamp(Vector2.ZERO, size - k.size)
		k.pivot_offset = k.size * 0.5
		k.visible = editing or not ((id == "tGas" and pad.auto_gas) or (id in ["tLeft", "tRight"] and pad.tilt))
		k.modulate.a = c.op if c.on else 1.0
		k.queue_redraw()


# Turn the stock layout into explicit positions the first time the player edits.
func adopt() -> void:
	if save.ctl.on: return
	var st := _stock()
	for id: String in IDS: save.ctl.b[id] = {"x": st[id].x / size.x, "y": st[id].y / size.y, "s": 1.0, "c": DEF[id][0]}
	save.ctl.on = true


func draw_key(k: Btn) -> void:
	var c := save.ctl
	var custom: bool = c.on
	var col := Color(c.b[k.id].c if custom else DEF[k.id][0])
	var r := Rect2(Vector2.ZERO, k.size)
	var rad := int(minf(k.size.x, k.size.y) * 0.5) if k.id != "tBrake" else 14
	var sh: float = c.sh / 100.0 if custom else 0.0
	var gl: float = c.gl / 100.0 if custom else 0.0
	var boost := 2.2 if k.on else 1.0
	if custom and c.fx == "breathe" and not k.on: boost = 1.0 + 0.8 * (0.5 - 0.5 * cos(_t * TAU / 2.4))
	if sh > 0.0:
		var s := Kit.box(Color(0, 0, 0, 0), Color.TRANSPARENT, rad, 0, 0)
		s.shadow_color = Color(0, 0, 0, sh * 0.6)
		s.shadow_size = int(sh * 16.0)
		s.shadow_offset = Vector2(0, sh * 7.0)
		k.draw_style_box(s, r)
	if gl > 0.0:
		var s := Kit.box(Color(0, 0, 0, 0), Color.TRANSPARENT, rad, 0, 0)
		s.shadow_color = Color(col, minf(1.0, (0.12 + gl * 0.5) * boost))
		s.shadow_size = int(gl * 22.0 * boost) + 1
		k.draw_style_box(s, r)
	var tinted := custom or k.id in ["tPunch", "tGas"]
	var bg := Color(0.055, 0.055, 0.07, 0.42)
	if tinted: bg = bg.lerp(Color(col, 1.0), 0.62 if k.on else 0.26)
	elif k.on: bg = Color(1.0, 0.29, 0.12, 0.6)
	bg.a = 0.7 if k.on else 0.52
	var line := Color(col, 0.95) if tinted or k.id == "tNitro" else Color(1, 1, 1, 0.34)
	k.draw_style_box(Kit.box(bg, Color.WHITE if k.on and not custom else line, rad, 0, 0, 2), r)
	var ink := col.lerp(Color.WHITE, 0.7)
	var m := k.size * 0.5
	if k.id == "tLeft" or k.id == "tRight":
		var s := 1.0 if k.id == "tRight" else -1.0
		var q := minf(k.size.x, k.size.y) * 0.17
		k.draw_colored_polygon(PackedVector2Array([m + Vector2(s * q * 1.1, 0), m + Vector2(-s * q * 0.8, -q), m + Vector2(-s * q * 0.8, q)]), ink)
	else:
		var i := 2 if short() else 1
		var fs := int(DEF[k.id][i][2] * (k.size.x / DEF[k.id][i][0]))
		var t: String = {"tNitro": "N2O", "tKick": "KICK", "tPunch": "SWING" if weapon else "PUNCH", "tBrake": "BRAKE", "tGas": "GAS"}[k.id]
		var f := Kit.disp(false)
		k.draw_string(f, Vector2(0, m.y + fs * 0.33), t, HORIZONTAL_ALIGNMENT_CENTER, k.size.x, fs, ink)
	if custom and c.fx == "ripple" and k.ripple < 0.55:
		var t := k.ripple / 0.55
		var e := k.size * 0.275 * t
		k.draw_style_box(Kit.box(Color(0, 0, 0, 0), Color(col, 0.9 * (1.0 - t)), rad + int(e.x), 0, 0, 2), r.grow_individual(e.x, e.y, e.x, e.y))
	if editing: k.draw_style_box(Kit.box(Color(0, 0, 0, 0), Kit.ACC2 if k.id == sel else Color(1, 1, 1, 0.5), rad + 4, 0, 0, 2 if k.id == sel else 1), r.grow(4))


func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	_t += dt
	var c := save.ctl
	for id: String in IDS:
		var k: Btn = keys[id]
		if k.ripple < 0.6: k.ripple += dt
		if c.on and (c.fx == "breathe" or (c.fx == "ripple" and k.ripple < 0.6)): k.queue_redraw()


func set_weapon(on: bool) -> void:
	if on == weapon: return
	weapon = on
	keys.tPunch.queue_redraw()


# -------------------------------------------------------------- fingers
func _at(p: Vector2, slack: float) -> String:
	var best := ""
	var bd := 1e9
	for id: String in IDS:
		var k: Btn = keys[id]
		if not k.visible: continue
		var q := (p - k.position - k.size * 0.5) / (k.size * 0.5)
		var d := q.length()
		if d < slack and d < bd:
			bd = d
			best = id
	return best


func _hold(id: String, on: bool) -> void:
	var k: Btn = keys[id]
	if k.on == on: return
	k.on = on
	if on: k.ripple = 0.0
	k.scale = Vector2(0.94, 0.94) if on else Vector2.ONE
	k.queue_redraw()
	var a: String = ACT[id]
	if a in ["punch", "kick"]:
		if on: pad.press(a)
	else: pad.touch[a] = 1.0 if on else 0.0
	if on: pad.buzz(12, 0.25)


func let_go() -> void:
	_finger.clear()
	_drag.clear()
	for id: String in IDS: _hold(id, false)


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if e is InputEventScreenTouch:
		var p: Vector2 = get_global_transform().affine_inverse() * e.position
		if editing:
			if e.pressed:
				var id := _at(p, 1.2)
				if id != "":
					sel = id
					_drag = {"i": e.index, "id": id, "o": p - keys[id].position - keys[id].size * 0.5}
					changed.emit()
					layout()
					get_viewport().set_input_as_handled()
			elif _drag.get("i", -1) == e.index:
				_drag.clear()
				save.store()
			return
		if e.pressed:
			var id := _at(p, 1.32)
			if id != "":
				_finger[e.index] = id
				_hold(id, true)
				get_viewport().set_input_as_handled()
		elif _finger.has(e.index):
			var id: String = _finger[e.index]
			_finger.erase(e.index)
			if not _finger.values().has(id): _hold(id, false)
	elif e is InputEventScreenDrag:
		var p: Vector2 = get_global_transform().affine_inverse() * e.position
		if editing:
			if _drag.get("i", -1) == e.index:
				var q: Vector2 = (p - _drag.o) / size
				save.ctl.b[_drag.id].x = clampf(q.x, 0.03, 0.97)
				save.ctl.b[_drag.id].y = clampf(q.y, 0.05, 0.97)
				layout()
				get_viewport().set_input_as_handled()
		elif _finger.has(e.index) and _finger[e.index] in ["tLeft", "tRight"]:
			var id := _at(p, 1.5)           # a thumb may slide from one arrow to the other
			var was: String = _finger[e.index]
			if id in ["tLeft", "tRight"] and id != was:
				_finger[e.index] = id
				_hold(was, false)
				_hold(id, true)


# ------------------------------------------------------------ customiser
func editor(done: Callable) -> Control:
	var all := [false]
	var root := Control.new()
	root.set_anchors_preset(PRESET_FULL_RECT)
	root.mouse_filter = MOUSE_FILTER_IGNORE
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Kit.box(Color(0.055, 0.055, 0.07, 0.94), Kit.LINE, 12, 14, 9))
	pc.set_anchors_preset(PRESET_CENTER_TOP)
	pc.grow_horizontal = GROW_DIRECTION_BOTH
	pc.offset_top = maxf(6.0, safe.y)
	pc.custom_minimum_size.x = minf(640.0, size.x * 0.94)
	root.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	pc.add_child(v)
	var head := HBoxContainer.new()
	var title := Kit.label("", Kit.disp(false), 22, Kit.ACC2)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(title)
	v.add_child(head)
	var body := GridContainer.new()
	body.columns = 2 if size.x > 560.0 else 1
	body.add_theme_constant_override("h_separation", 18)
	var sl := {}
	var ids := func() -> Array: return IDS if all[0] else [sel]
	for q: Array in [["SIZE", 60, 180, func(x: float) -> void: for id: String in ids.call(): save.ctl.b[id].s = x / 100.0], ["OPACITY", 20, 100, func(x: float) -> void: save.ctl.op = x / 100.0],
			["SHADOW", 0, 100, func(x: float) -> void: save.ctl.sh = x], ["GLOW", 0, 100, func(x: float) -> void: save.ctl.gl = x]]:
		var row := HBoxContainer.new()
		row.size_flags_horizontal = SIZE_EXPAND_FILL
		var l := Kit.label(q[0], Kit.txt(), 12, Kit.DIM)
		l.custom_minimum_size.x = 58
		row.add_child(l)
		sl[q[0]] = Kit.slider(q[1], q[2], 1, 100, func(x: float) -> void:
			(q[3] as Callable).call(x)
			layout()
			save.store())
		row.add_child(sl[q[0]])
		body.add_child(row)
	v.add_child(body)
	var sw := HBoxContainer.new()
	sw.add_theme_constant_override("separation", 7)
	sw.add_child(Kit.label("COLOUR", Kit.txt(), 12, Kit.DIM))
	for h: String in SWATCH:
		var b := Button.new()
		b.custom_minimum_size = Vector2(28, 28)
		var n := Kit.box(Color(h), Color(1, 1, 1, 0.3), 14, 0, 0, 2)
		Kit.style(b, n, Kit.box(Color(h), Kit.ACC2, 14, 0, 0, 3), Kit.txt(), 10)
		b.pressed.connect(func() -> void:
			for id: String in ids.call(): save.ctl.b[id].c = h
			layout()
			save.store())
		sw.add_child(b)
	v.add_child(sw)
	var fx := HBoxContainer.new()
	fx.add_theme_constant_override("separation", 6)
	fx.add_child(Kit.label("EFFECT", Kit.txt(), 12, Kit.DIM))
	var fb := {}
	var sync := func() -> void:
		title.text = "ALL BUTTONS" if all[0] else NAMES[sel]
		var c := save.ctl
		sl.SIZE.set_value_no_signal(c.b[sel].s * 100.0)
		sl.OPACITY.set_value_no_signal(c.op * 100.0)
		sl.SHADOW.set_value_no_signal(c.sh)
		sl.GLOW.set_value_no_signal(c.gl)
		for k: String in fb: (fb[k] as Button).set_pressed_no_signal(k == c.fx)
	for f: Array in FX:
		var b := Kit.button(f[1], func() -> void:
			save.ctl.fx = f[0]
			layout()
			save.store()
			sync.call(), Kit.txt(), 11, Vector2i(9, 6))
		b.toggle_mode = true
		fb[f[0]] = b
		fx.add_child(b)
	v.add_child(fx)
	var end := HBoxContainer.new()
	end.alignment = BoxContainer.ALIGNMENT_END
	end.add_theme_constant_override("separation", 8)
	var ab := Kit.button("EDIT ALL", func() -> void: pass, Kit.txt(), 12)
	ab.toggle_mode = true
	ab.toggled.connect(func(on: bool) -> void:
		all[0] = on
		sync.call())
	var fold := Kit.button("HIDE OPTIONS", func() -> void: pass, Kit.txt(), 12)
	fold.pressed.connect(func() -> void:
		for c: Control in [body, sw, fx]: c.visible = not c.visible
		fold.text = "HIDE OPTIONS" if body.visible else "SHOW OPTIONS"
		pc.size.y = 0)
	head.add_child(fold)
	end.add_child(ab)
	end.add_child(Kit.button("RESET", func() -> void:
		save.ctl = clean({})
		adopt()
		save.store()
		layout()
		sync.call(), Kit.txt(), 12))
	finish = func() -> void:
		editing = false
		if changed.is_connected(sync): changed.disconnect(sync)
		let_go()
		layout()
		save.store()
		root.queue_free()
		done.call()
	end.add_child(Kit.primary("DONE", finish, 20))
	v.add_child(end)
	editing = true
	let_go()
	adopt()
	layout()
	changed.connect(sync)
	sync.call()
	return root
