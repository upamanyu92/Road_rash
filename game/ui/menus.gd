# Garage, settings, results, pause, multiplayer lobby, notices and the loading screen.
class_name Menus
extends Control

var g: Main
var safe := Vector4.ZERO

var _garage: Control
var _sheet: Control                   # whichever sheet is open over the race or the garage
var _sheet_name := ""
var _loading: ColorRect
var _load_text: Label
var _load_bar: ColorRect
var _load_k := 0.0
var _notice: PanelContainer
var _notice_l: Label
var _notice_t := 0.0
var _wallet: Label
var _start: Button
var _perk: Label
var _lists := {}
var _size := Vector2.ZERO
var _res_table: GridContainer


func _init(main: Main) -> void:
	g = main
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_loading = ColorRect.new()
	_loading.color = Color("#08080a")
	_loading.set_anchors_preset(PRESET_FULL_RECT)
	_loading.z_index = 20
	add_child(_loading)
	var c := CenterContainer.new()
	c.set_anchors_preset(PRESET_FULL_RECT)
	c.mouse_filter = MOUSE_FILTER_IGNORE         # only the backdrop takes taps, and only until it starts to fade
	_loading.add_child(c)
	var v := VBoxContainer.new()
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_child(v)
	var l := logo(76)
	l.alignment = BoxContainer.ALIGNMENT_CENTER
	l.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(l)
	_load_text = Kit.label("", Kit.txt(false), 13, Kit.DIM)
	_load_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_load_text)
	var hold := CenterContainer.new()
	hold.custom_minimum_size.y = 24
	hold.mouse_filter = MOUSE_FILTER_IGNORE
	var tr := ColorRect.new()
	tr.mouse_filter = MOUSE_FILTER_IGNORE
	tr.color = Color(1, 1, 1, 0.12)
	tr.custom_minimum_size = Vector2(200, 3)
	_load_bar = ColorRect.new()
	_load_bar.color = Kit.ACC
	_load_bar.size = Vector2(0, 3)
	_load_bar.mouse_filter = MOUSE_FILTER_IGNORE
	tr.add_child(_load_bar)
	hold.add_child(tr)
	v.add_child(hold)
	_notice = PanelContainer.new()
	_notice.add_theme_stylebox_override("panel", Kit.box(Color(0.055, 0.055, 0.07, 0.94), Kit.ACC, 9, 16, 8))
	_notice.set_anchors_preset(PRESET_CENTER_TOP)
	_notice.grow_horizontal = GROW_DIRECTION_BOTH
	_notice.z_index = 10
	_notice.visible = false
	_notice_l = Kit.label("", Kit.txt(), 15)
	_notice.add_child(_notice_l)
	add_child(_notice)


static func logo(px: int) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", int(px * 0.14))
	for q: Array in [["REDLINE", Kit.INK], ["RIOT", Kit.ACC]]:
		var l := Kit.label(q[0], Kit.slant(), px, q[1])
		l.add_theme_constant_override("line_spacing", 0)
		h.add_child(l)
	return h


func _process(dt: float) -> void:
	if _loading.visible:
		_load_bar.size.x = lerpf(_load_bar.size.x, 200.0 * _load_k, 0.25)
		if _load_k < 0.0:
			_loading.modulate.a -= dt * 2.4
			if _loading.modulate.a <= 0.0: _loading.visible = false
	if _notice_t > 0.0:
		_notice_t -= dt
		if _notice_t <= 0.0: _notice.visible = false
	if size != _size:
		_size = size
		if _garage != null: garage()


func loading(on: bool, text := "", k := 0.0) -> void:
	if on:
		_loading.visible = true
		_loading.modulate.a = 1.0
		_loading.mouse_filter = MOUSE_FILTER_STOP
		if text != "": _load_text.text = text
		_load_k = maxf(0.001, k)
	else:
		_load_k = -1.0
		_loading.mouse_filter = MOUSE_FILTER_IGNORE


func notice(text: String) -> void:
	_notice_l.text = text
	_notice.visible = true
	_notice.offset_top = maxf(14.0, safe.y)
	_notice_t = 4.5


func click(fn: Callable) -> Callable:
	return func() -> void:
		g.sound.click()
		fn.call()


# -------------------------------------------------------------- garage
class Card:
	extends Button
	var head := ""
	var sub := ""
	var hot := ""                     # part of the sub line picked out in amber
	var badge := ""
	var stats: Array = []             # [[label, 0..1], ...]
	var sel := false
	var locked := false
	var done := false

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(Kit.box(Color(1.0, 0.29, 0.12, 0.24) if sel else Kit.GLASS, Kit.ACC if sel else Color(0.35, 0.88, 0.54, 0.45) if done else Kit.LINE, 10, 0, 0, 2 if sel else 1), r)
		var a := 0.5 if locked else 1.0
		var y := 24.0
		var w := size.x - 22.0
		draw_string(Kit.disp(false), Vector2(11, y), head, HORIZONTAL_ALIGNMENT_LEFT, w - (18.0 if badge != "" else 0.0), 24, Color(Kit.INK, a), TextServer.JUSTIFICATION_NONE)
		if badge != "": draw_string(Kit.disp(false), Vector2(size.x - 40, 20), badge, HORIZONTAL_ALIGNMENT_RIGHT, 31, 17, Color(Kit.DIM, 0.66 * a))
		for line: String in [sub, hot]:
			if line == "": continue
			y += 16.0
			draw_string(Kit.txt(false), Vector2(11, y), line, HORIZONTAL_ALIGNMENT_LEFT, w, 13, Color(Kit.ACC2 if line == hot else Kit.DIM, (1.0 if line == hot else 0.66) * a))
		for s: Array in stats:
			y += 13.0
			draw_string(Kit.txt(), Vector2(11, y + 2), s[0], HORIZONTAL_ALIGNMENT_LEFT, 40, 10, Color(Kit.DIM, 0.66 * a))
			draw_rect(Rect2(52, y - 4, w - 41, 4), Color(1, 1, 1, 0.16 * a))
			draw_rect(Rect2(52, y - 4, (w - 41) * clampf(s[1], 0, 1), 4), Color(Kit.ACC2, a))


# Cards are at least w wide and grow to fit what is written on them.
func _card(list: Control, c: Card, w: float, h: float, fn: Callable) -> Card:
	var need := Kit.disp(false).get_string_size(c.head, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + (20.0 if c.badge != "" else 0.0)
	for line: String in [c.sub, c.hot]: need = maxf(need, Kit.txt(false).get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
	c.custom_minimum_size = Vector2(clampf(ceilf(need) + 24.0, w, 232.0), h)
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	for k: String in ["normal", "hover", "pressed", "hover_pressed"]: c.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	c.add_theme_stylebox_override("focus", Kit.box(Color.TRANSPARENT, Kit.ACC2, 10, 0, 0, 2))
	c.pressed.connect(click(fn))
	list.add_child(c)
	return c


func garage() -> void:
	var keep := {}
	for k: String in _lists: keep[k] = (_lists[k] as ScrollContainer).scroll_horizontal
	if _garage != null: _garage.queue_free()
	var s := g.save
	var short := size.y <= 520.0
	var tall := size.y > size.x
	var root := Control.new()
	root.set_anchors_preset(PRESET_FULL_RECT)
	root.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(root)
	move_child(root, 0)
	_garage = root
	var sh := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.gradient = Gradient.new()
	gt.gradient.offsets = PackedFloat32Array([0.0, 0.26, 0.44, 0.8, 1.0])
	gt.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.6), Color(0, 0, 0, 0), Color(0, 0, 0, 0.05), Color(0, 0, 0, 0.82), Color(0, 0, 0, 0.88)])
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 128
	sh.texture = gt
	sh.set_anchors_preset(PRESET_FULL_RECT)
	sh.mouse_filter = MOUSE_FILTER_IGNORE
	root.add_child(sh)
	var m := MarginContainer.new()
	m.set_anchors_preset(PRESET_FULL_RECT)
	m.mouse_filter = MOUSE_FILTER_IGNORE
	for q: Array in [["margin_left", maxf(16, safe.x)], ["margin_top", maxf(8, safe.y)], ["margin_right", maxf(16, safe.z)], ["margin_bottom", maxf(10, safe.w)]]: m.add_theme_constant_override(q[0], int(q[1]))
	root.add_child(m)
	var v := VBoxContainer.new()
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 6 if short else 9)
	m.add_child(v)
	# header
	var hd := HBoxContainer.new()
	hd.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(hd)
	var left := VBoxContainer.new()
	left.mouse_filter = MOUSE_FILTER_IGNORE
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", -6)
	left.add_child(logo(int(clampf(size.x * 0.1, 46, 84)) if not short else 52))
	if g.test_build():
		var tb := PanelContainer.new()
		tb.add_theme_stylebox_override("panel", Kit.box(Kit.GLASS, Kit.LINE, 6, 9, 3))
		tb.size_flags_horizontal = SIZE_SHRINK_BEGIN
		tb.add_child(Kit.label("TEST BUILD · everything unlocked, your career is safe", Kit.txt(), 12, Kit.ACC2))
		left.add_child(tb)
	elif not short:
		var tag := Kit.label("Outlaw road racing. Weapons optional, brakes discouraged.", Kit.txt(false), 15, Kit.DIM)
		tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left.add_child(tag)
	hd.add_child(left)
	var wp := PanelContainer.new()
	wp.add_theme_stylebox_override("panel", Kit.box(Kit.GLASS, Kit.LINE, 8, 14, 1))
	wp.size_flags_vertical = SIZE_SHRINK_BEGIN
	_wallet = Kit.label("$" + U.money(s.cash), Kit.disp(false), 30, Kit.ACC2)
	wp.add_child(_wallet)
	hd.add_child(wp)
	var sp := Control.new()
	sp.size_flags_vertical = SIZE_EXPAND_FILL
	sp.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(sp)
	# the three shelves
	var shelves: BoxContainer = HBoxContainer.new() if short and not tall else VBoxContainer.new()
	shelves.add_theme_constant_override("separation", 12 if short else 7)
	v.add_child(shelves)
	var cw := 134.0 if short else 156.0
	var ch := 72.0 if short else 78.0
	for q: Array in [["LEVEL", 1.25], ["BIKE", 1.0], ["WEAPON", 1.0]]:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = SIZE_EXPAND_FILL
		col.size_flags_stretch_ratio = q[1]
		col.add_theme_constant_override("separation", 2)
		col.add_child(Kit.label(q[0], Kit.txt(), 12, Kit.DIM))
		var sc := Kit.scroll(true)
		sc.custom_minimum_size.y = ch + 2.0
		var row := HBoxContainer.new()
		row.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 9)
		sc.add_child(row)
		col.add_child(sc)
		_lists[q[0]] = sc
		if q[0] == "LEVEL": _levels(row, cw, ch)
		elif q[0] == "BIKE": _bikes(row, cw, ch)
		else: _weapons(row, cw, ch)
		if q[0] == "LEVEL" and not short:
			_perk = Kit.label(_next_perk(), Kit.txt(false), 13, Kit.DIM)
			_perk.clip_text = true
			col.add_child(_perk)
		shelves.add_child(col)
	# actions
	var act: BoxContainer = VBoxContainer.new() if size.x < 640.0 else HBoxContainer.new()
	act.add_theme_constant_override("separation", 10)
	var os := Kit.scroll(true)
	os.size_flags_horizontal = SIZE_EXPAND_FILL
	os.size_flags_vertical = SIZE_SHRINK_CENTER
	os.custom_minimum_size.y = 38
	var opts := HBoxContainer.new()
	opts.add_theme_constant_override("separation", 6)
	os.add_child(opts)
	var on := func(b: bool) -> String: return "ON" if b else "OFF"
	var mpb := Kit.button("MULTIPLAYER", click(func() -> void: lobby_open()), Kit.txt(), 12)
	mpb.add_theme_stylebox_override("normal", Kit.box(Color(ACC_(), 0.28), ACC_(), 8, 12, 8))
	opts.add_child(mpb)
	for q: Array in [["GRAPHICS: " + s.quality.to_upper(), func() -> void: g.cycle_quality()], ["SOUND: " + on.call(not s.muted), func() -> void: g.toggle_sound(); garage()], ["MUSIC: " + on.call(s.music), func() -> void: g.toggle_music(); garage()],
			["AUTO-GAS: " + on.call(s.auto_gas), func() -> void: g.toggle_auto_gas(); garage()], ["CONTROLS", func() -> void: g.edit_controls()], ["SETTINGS", func() -> void: settings()]]:
		opts.add_child(Kit.button(q[0], click(q[1]), Kit.txt(), 12))
	act.add_child(os)
	_start = Kit.primary("", func() -> void: g.press_start(), 26 if short else 30)
	_start.custom_minimum_size = Vector2(230 if size.x >= 640.0 else 0, 44 if short else 50)
	act.add_child(_start)
	if size.x < 640.0: act.move_child(_start, 0)
	v.add_child(act)
	_offer()
	_start.grab_focus.call_deferred()
	if keep.is_empty(): _centre.call_deferred()
	else:
		(func() -> void:
			for k: String in keep: if is_instance_valid(_lists.get(k)): (_lists[k] as ScrollContainer).scroll_horizontal = keep[k]).call_deferred()


static func ACC_() -> Color: return Kit.ACC


func _centre() -> void:
	await get_tree().process_frame
	for k: String in _lists:
		if not is_instance_valid(_lists[k]): continue
		var sc: ScrollContainer = _lists[k]
		for c: Control in sc.get_child(0).get_children():
			if c is Card and c.sel: sc.scroll_horizontal = int(c.position.x - (sc.size.x - c.size.x) * 0.5)


func _next_perk() -> String:
	var s := g.save
	var cur: Dictionary = Cfg.TRACKS[g.sel_track]
	if g.sel_track < s.cleared: return "Level %d cleared." % cur.level + (" Next up: level %d." % (s.cleared + 1) if s.cleared < Cfg.TRACKS.size() else " You have cleared them all.")
	return "Finish %s to clear level %d and earn: %s" % ["1st" if cur.qualify == 1 else "in the top %d" % cur.qualify, cur.level, Cfg.PERKS[g.sel_track].text]


func _levels(row: Control, w: float, h: float) -> void:
	var s := g.save
	for i in Cfg.TRACKS.size():
		var t: Dictionary = Cfg.TRACKS[i]
		var c := Card.new()
		var best: Variant = s.best.get(t.id)
		c.locked = i > s.cleared
		c.done = i < s.cleared
		c.sel = i == g.sel_track
		c.head = t.name
		c.badge = str(t.level)
		c.sub = t.tag
		c.hot = "Locked · clear level %d" % (t.level - 1) if c.locked else "%.1f km%s%s" % [t.length / 1000.0, " · Cleared" if c.done else "", " · Best %d%s" % [int(best), U.ordinal(int(best))] if best != null else ""]
		_card(row, c, w, h, func() -> void: g.select_track(i))


func _bikes(row: Control, w: float, h: float) -> void:
	var s := g.save
	for i in Cfg.BIKES.size():
		var k: Dictionary = Cfg.BIKES[i]
		var c := Card.new()
		var owned := s.bikes[i]
		c.locked = not owned and k.get("perk", false) and not g.perks.bikes.has(k.id)
		c.sel = i == g.sel_bike
		c.head = k.name
		c.sub = ("Owned" if owned else "Locked · level %d" % (_perk_level("bike", k.id)) if c.locked else "$" + U.money(k.price)) + " · %d km/h" % int(round(k.vmax * 3.6))
		c.stats = [["SPEED", k.vmax / 92.0], ["ACCEL", k.accel / 25.0]]
		_card(row, c, w, h, func() -> void: g.select_bike(i))


static func _perk_level(kind: String, id: String) -> int:
	for i in Cfg.PERKS.size(): if Cfg.PERKS[i].get(kind, "") == id: return i + 1
	return 0


func _weapons(row: Control, w: float, h: float) -> void:
	var s := g.save
	var add := func(id: String, name_: String, state: String, dmg: float, reach: float, locked: bool) -> void:
		var c := Card.new()
		c.sel = g.sel_weapon == id
		c.locked = locked
		c.head = name_
		c.sub = state
		c.stats = [["HURT", dmg / 84.0], ["REACH", reach / 2.5]]
		_card(row, c, w, h, func() -> void: g.select_weapon(id))
	add.call("", "Fists", "Free · snatch what you can", Cfg.FIST.dmg, Cfg.FIST.reach, false)
	for id: String in Cfg.SHOP_WEAPONS:
		var q: Dictionary = Cfg.WEAPONS[id]
		var owned: bool = s.weapons.get(id, false)
		var locked: bool = not owned and not g.perks.weapons.has(id)
		add.call(id, q.name, ("In hand" if s.weapon == id else "Owned") if owned else "Locked · clear level %d" % q.unlock if locked else "$" + U.money(q.price) + (" · lethal" if q.lethal else ""), q.dmg, q.reach, locked)


func _offer() -> void:
	var o := g.offer()
	if o.is_empty():
		_start.text = "START RACE"
		_start.disabled = false
	else:
		_start.disabled = o.locked > 0 or g.save.cash < o.price
		_start.text = "CLEAR LEVEL %d FIRST" % o.locked if o.locked else "BUY %s · $%s" % [o.name.to_upper(), U.money(o.price)] if g.save.cash >= o.price else "NEED $%s" % U.money(o.price)


func garage_hide() -> void:
	if _garage != null: _garage.queue_free()
	_garage = null
	_lists.clear()


func garage_open() -> bool: return _garage != null


# -------------------------------------------------------------- sheets
func _open(name_: String, w := 470.0) -> VBoxContainer:
	close()
	_sheet_name = name_
	var bg := ColorRect.new()
	bg.color = Color(0.016, 0.016, 0.024, 0.66)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	bg.z_index = 5
	add_child(bg)
	_sheet = bg
	var c := CenterContainer.new()
	c.set_anchors_preset(PRESET_FULL_RECT)
	bg.add_child(c)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(Color(0.055, 0.055, 0.07, 0.93), Kit.LINE, 14, 20, 12))
	p.custom_minimum_size.x = minf(w, size.x - 32.0 - safe.x - safe.z)
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	p.add_child(v)
	return v


func close() -> void:
	if _sheet != null: _sheet.queue_free()
	_sheet = null
	_sheet_name = ""
	_res_table = null


func sheet() -> String: return _sheet_name


func _title(v: Control, t: String, c := Kit.INK, sub := "") -> void:
	var l := Kit.label(t, Kit.slant(), 44 if size.y <= 520.0 else 58, c)
	l.add_theme_constant_override("line_spacing", 0)
	v.add_child(l)
	if sub != "":
		var q := Kit.label(sub, Kit.txt(false), 15, Kit.DIM)
		q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(q)


# A row of buttons, the main one last and wider. On narrow screens it gets a row of its own.
func _buttons(v: Control, list: Array) -> void:
	var narrow := size.x < 480.0 and list.size() > 2
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	for q: Array in list:
		var main: bool = q.size() > 2 and q[2]
		var b: Button = Kit.primary(q[0], click(q[1]), 23) if main else Kit.button(q[0], click(q[1]), Kit.disp(false), 21, Vector2i(10, 7))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = 1.6 if main else 1.0
		b.custom_minimum_size.y = 42
		if main and narrow: v.add_child(b)
		else: h.add_child(b)
		if main: b.grab_focus.call_deferred()


func pause(sub: String, mp: bool) -> void:
	var v := _open("pause")
	_title(v, "PAUSED", Kit.INK, sub)
	if mp: _buttons(v, [["CONTROLS", func() -> void: g.edit_controls()], ["LEAVE RACE", func() -> void: g.quit_race()], ["KEEP RACING", func() -> void: g.toggle_pause(), true]])
	else: _buttons(v, [["CONTROLS", func() -> void: g.edit_controls()], ["QUIT", func() -> void: g.quit_race()], ["RESTART", func() -> void: g.retry()], ["RESUME", func() -> void: g.toggle_pause(), true]])


func _table(v: Control, rows: Array, cols: int) -> GridContainer:
	var t := GridContainer.new()
	t.columns = cols
	t.add_theme_constant_override("h_separation", 12)
	t.add_theme_constant_override("v_separation", 0)
	v.add_child(t)
	_fill(t, rows)
	return t


func _fill(t: GridContainer, rows: Array) -> void:
	for c in t.get_children(): c.queue_free()
	for r: Array in rows:                     # [text..., colour]
		var col: Color = r[-1]
		for i in r.size() - 1:
			var last := i == r.size() - 2
			var l := Kit.label(str(r[i]), Kit.disp(false) if last and t.columns == 2 else Kit.txt(), 20 if last and t.columns == 2 else 15, col)
			if last: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			if i == r.size() - 3 or (t.columns == 2 and i == 0): l.size_flags_horizontal = SIZE_EXPAND_FILL
			t.add_child(l)


static func _class_rows(cls: Array) -> Array: return cls.map(func(c: Dictionary) -> Array: return [c.pos, c.name, c.time, Kit.ACC2 if c.me else Kit.INK])


func results(r: Dictionary) -> void:
	var wide := size.x > 720.0 and size.y <= 520.0
	var v := _open("results", 740.0 if wide else 470.0)
	_title(v, r.title, Kit.ACC2 if r.good else Kit.BAD, r.sub)
	var body: BoxContainer = HBoxContainer.new() if wide else VBoxContainer.new()
	body.add_theme_constant_override("separation", 26 if wide else 8)
	var sc := Kit.scroll(false)
	sc.size_flags_horizontal = SIZE_EXPAND_FILL
	sc.custom_minimum_size.y = clampf(size.y - 190.0 - safe.y - safe.w, 120.0, 420.0) if not wide else clampf(size.y - 178.0 - safe.y - safe.w, 110.0, 260.0)
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	sc.add_child(body)
	v.add_child(sc)
	var a := VBoxContainer.new()
	a.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(a)
	_table(a, r.rows.map(func(q: Array) -> Array: return [q[0], q[1], Kit.ACC2 if q.size() > 2 else Kit.INK]), 2)
	if r.perk != "":
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", Kit.box(Color(0.35, 0.88, 0.54, 0.12), Color(0.35, 0.88, 0.54, 0.5), 8, 12, 6))
		var l := Kit.label("UNLOCKED: " + r.perk, Kit.txt(), 15, Kit.GOOD)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pc.add_child(l)
		a.add_child(pc)
	var b := VBoxContainer.new()
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(b)
	b.add_child(Kit.label("CLASSIFICATION", Kit.txt(), 11, Kit.DIM))
	_res_table = _table(b, _class_rows(r.cls), 3)
	if r.sec != "": b.add_child(Kit.label(r.sec, Kit.txt(false), 13, Kit.DIM))
	var acts := []
	if not r.mp or r.host: acts.append(["RACE AGAIN" if r.mp else "RETRY", func() -> void: g.retry(), not r.next])
	acts.append(["LEAVE" if r.mp else "GARAGE", func() -> void: g.leave_results(), r.mp and not r.host])
	if r.next: acts.append(["NEXT LEVEL", func() -> void: g.next_level(), true])
	_buttons(v, acts)
	_shrink(sc, body)


# Let a scrolling part be no taller than what is in it.
func _shrink(sc: ScrollContainer, body: Control) -> void:
	await get_tree().process_frame
	if is_instance_valid(sc) and is_instance_valid(body): sc.custom_minimum_size.y = minf(sc.custom_minimum_size.y, body.get_combined_minimum_size().y + 6.0)


func results_class(cls: Array) -> void:
	if _res_table != null: _fill(_res_table, _class_rows(cls))


# ------------------------------------------------------------ settings
func settings() -> void:
	var s := g.save
	var v := _open("settings", 560.0)
	_title(v, "SETTINGS")
	var sc := Kit.scroll(false)
	sc.custom_minimum_size.y = clampf(size.y - 170.0 - safe.y - safe.w, 130.0, 460.0)
	v.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 7)
	sc.add_child(list)
	var row := func(name_: String, c: Control) -> void:
		var h := HBoxContainer.new()
		var l := Kit.label(name_, Kit.txt(), 14, Kit.DIM)
		l.custom_minimum_size.x = 150
		h.add_child(l)
		c.size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(c)
		list.add_child(h)
	var pick := func(name_: String, opts: Array, cur: int, fn: Callable) -> void:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 5)
		var bg := ButtonGroup.new()
		for i in opts.size():
			var b := Kit.button(opts[i], func() -> void: pass, Kit.txt(), 12, Vector2i(6, 8))
			b.toggle_mode = true
			b.button_group = bg
			b.button_pressed = i == cur
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			b.pressed.connect(click(fn.bind(i)))
			h.add_child(b)
		row.call(name_, h)
	pick.call("GRAPHICS", Quality.ORDER.map(func(q: String) -> String: return q.to_upper()), Quality.ORDER.find(s.quality), func(i: int) -> void: g.set_quality(Quality.ORDER[i]))
	pick.call("STEERING", ["BUTTONS", "TILT"], 1 if s.tilt else 0, func(i: int) -> void: g.set_tilt(i == 1))
	row.call("TILT SENSITIVITY", Kit.slider(0.4, 2.0, 0.05, s.tilt_sens, func(x: float) -> void: g.set_tilt_sens(x)))
	pick.call("AUTO-GAS", ["OFF", "ON"], int(s.auto_gas), func(i: int) -> void: if bool(i) != s.auto_gas: g.toggle_auto_gas())
	pick.call("HAPTICS", ["OFF", "ON"], int(s.haptics), func(i: int) -> void: g.set_haptics(i == 1))
	pick.call("MOTION", ["FULL", "REDUCED"], int(s.reduced), func(i: int) -> void: g.set_reduced(i == 1))
	pick.call("COLOUR GRADE", ["OFF", "ON"], int(s.grade), func(i: int) -> void: g.set_grade(i == 1))
	pick.call("SOUND", ["OFF", "ON"], int(not s.muted), func(i: int) -> void: if (i == 0) != s.muted: g.toggle_sound())
	pick.call("MUSIC", ["OFF", "ON"], int(s.music), func(i: int) -> void: if bool(i) != s.music: g.toggle_music())
	var t := HBoxContainer.new()
	t.add_theme_constant_override("separation", 6)
	for q: Array in [["10 MINUTES", 600.0], ["1 MINUTE", 60.0]]: t.add_child(Kit.button(q[0], click(func() -> void: g.bench(q[1])), Kit.txt(), 12))
	row.call("PERFORMANCE TEST", t)
	var last := Bench.last_summary()
	if last != "":
		var l := Kit.label(last, Kit.txt(false), 13, Kit.DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(l)
	var lic := HBoxContainer.new()
	lic.add_child(Kit.button("LICENCES", click(func() -> void: licences()), Kit.txt(), 12))
	row.call("ABOUT", lic)
	list.add_child(Kit.label("Version %s (%s)" % [g.version_name(), g.version_code()], Kit.txt(false), 12, Color(Kit.DIM, 0.4)))
	_buttons(v, [["CONTROLS", func() -> void: g.edit_controls()], ["DONE", func() -> void:
		close()
		garage(), true]])


# The notices that come with Godot, the libraries inside it and the typefaces.
func licences() -> void:
	var v := _open("licences", 640.0)
	_title(v, "LICENCES")
	var sc := Kit.scroll(false)
	sc.custom_minimum_size.y = clampf(size.y - 180.0, 130.0, 460.0)
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var t := "Redline Riot is made with Godot Engine.\n\n" + Engine.get_license_text() + "\n\nTypefaces: Teko and Rajdhani, SIL Open Font License 1.1.\n"
	for f in ["Teko", "Rajdhani"]: t += "\n" + FileAccess.get_file_as_string("res://assets/fonts/%s-OFL.txt" % f)
	t += "\n\nGodot includes these components:\n"
	for c: Dictionary in Engine.get_copyright_info():
		t += "\n" + c.name
		for q: Dictionary in c.parts: t += "\n   © " + "\n   © ".join(PackedStringArray(q.copyright)) + "\n   Licence: " + q.license
	var all := Engine.get_license_info()
	for k: String in all: t += "\n\n\n" + k + "\n\n" + all[k]
	var l := Kit.label(t, Kit.txt(false), 11, Kit.DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	sc.add_child(l)
	v.add_child(sc)
	_buttons(v, [["BACK", func() -> void: settings(), true]])


func bench_report(text: String) -> void:
	var v := _open("bench", 600.0)
	_title(v, "TEST DONE")
	var sc := Kit.scroll(false)
	sc.custom_minimum_size.y = clampf(size.y - 180.0, 130.0, 380.0)
	var l := Kit.label(text, Kit.txt(false), 14)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	sc.add_child(l)
	v.add_child(sc)
	_buttons(v, [["COPY", func() -> void:
		DisplayServer.clipboard_set(text)
		notice("Copied")], ["DONE", func() -> void:
		close()
		g.to_menu(), true]])


# --------------------------------------------------------------- lobby
func lobby_open() -> void: lobby(g.net)


# Draw the lobby for the current session, or the host / join choice when there is none.
func lobby(n: Session) -> void:
	var v := _open("lobby", 480.0)
	var s := g.save
	var list: Array = []
	var acts: Array = []
	var sub := ""
	if n == null:
		if not g.can_multiplayer():
			sub = "Bluetooth racing for 2 to 4 riders needs an Android phone with Bluetooth."
			acts = [["CLOSE", func() -> void: close(), true]]
		else:
			sub = "Race 2 to 4 riders over Bluetooth. One phone hosts, the others join; the host picks the level in the garage first. AI fills the rest of the grid."
			acts = [["CLOSE", func() -> void: close()], ["JOIN A RACE", func() -> void: g.mp_open("client")], ["HOST A RACE", func() -> void: g.mp_open("host"), true]]
	else:
		var lvl: Dictionary = Cfg.TRACKS[n.level]
		var who := func(p: Dictionary) -> Array: return [p.name, Cfg.BIKES[clampi(int(p.bike), 0, 4)].name + (" · HOST" if int(p.id) == 0 else ""), Kit.ACC2 if int(p.id) == n.my_id else Kit.INK]
		if n.host:
			sub = "Level %d · %s. %s. Other phones: MULTIPLAYER, then JOIN A RACE." % [lvl.level, lvl.name, n.status if n.status != "" else "Waiting for riders to join"]
			list = n.players.map(who)
			acts = [["CLOSE RACE", func() -> void: g.mp_close()]]
			acts.append(["WAITING FOR RIDERS", func() -> void: pass] if n.players.size() < 2 else ["START · %d RIDERS" % n.players.size(), func() -> void: n.start(), true])
		elif n.linked and not n.players.is_empty():
			sub = "Level %d · %s. Waiting for the host to start." % [lvl.level, lvl.name]
			list = n.players.map(who)
			acts = [["LEAVE", func() -> void: g.mp_close()]]
		else:
			sub = (n.status if n.status != "" else "Searching for a host nearby") + ". Tap the host phone when it appears."
			acts = [["LEAVE", func() -> void: g.mp_close()]]
			if not n.linked: acts.append(["SEARCH AGAIN", func() -> void: n.scan()])
	_title(v, "MULTIPLAYER", Kit.INK, sub)
	if n == null and g.can_multiplayer():
		var e := LineEdit.new()
		e.placeholder_text = "YOUR NAME"
		e.text = s.name
		e.max_length = 10
		e.add_theme_font_override("font", Kit.txt())
		e.add_theme_font_size_override("font_size", 17)
		e.add_theme_stylebox_override("normal", Kit.box(Color(1, 1, 1, 0.08), Kit.LINE, 8, 12, 8))
		e.add_theme_stylebox_override("focus", Kit.box(Color(1, 1, 1, 0.08), Kit.ACC, 8, 12, 8))
		e.text_changed.connect(func(t: String) -> void:
			var out := ""
			for ch in t.to_upper(): if ch in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 ": out += ch
			s.name = out.left(10)
			s.store())
		v.add_child(e)
	if not list.is_empty(): _table(v, list, 2)
	if n != null and not n.host and not n.linked:
		var sc := Kit.scroll(false)
		sc.custom_minimum_size.y = clampf(size.y * 0.3, 90, 240)
		var q := VBoxContainer.new()
		q.size_flags_horizontal = SIZE_EXPAND_FILL
		sc.add_child(q)
		for d: Dictionary in n.devices: q.add_child(Kit.button("%s   ·   %s" % [d.name, "PAIRED" if d.paired else "NEARBY"], click(func() -> void: n.join(d.address)), Kit.txt(), 16))
		v.add_child(sc)
	_buttons(v, acts)
