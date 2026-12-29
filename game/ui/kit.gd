# Colours, fonts and the few widgets the menus are made of. All sizes are in dp: main.gd scales the canvas to the screen density.
class_name Kit

const ACC := Color("#ff4a1f")
const ACC2 := Color("#ffb020")
const INK := Color("#f5f2ea")
const DIM := Color(0.96, 0.95, 0.92, 0.66)
const GLASS := Color(0.04, 0.04, 0.055, 0.62)
const LINE := Color(1, 1, 1, 0.14)
const GOOD := Color("#58e08a")
const BAD := Color("#ff4a3a")

static var _f := {}


static func font(name_: String) -> Font:
	if not _f.has(name_): _f[name_] = load("res://assets/fonts/%s.woff2" % name_)
	return _f[name_]


static func disp(bold := true) -> Font: return font("teko-700" if bold else "teko-600")
static func txt(bold := true) -> Font: return font("rajdhani-700" if bold else "rajdhani-600")


# Teko leaning forward, for the big race type.
static func slant() -> Font:
	if not _f.has("slant"):
		var v := FontVariation.new()
		v.base_font = disp()
		v.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
		_f["slant"] = v
	return _f["slant"]


static func box(bg: Color, border := Color.TRANSPARENT, radius := 8, px := 10, py := 7, bw := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw if border.a > 0.0 else 0)
	s.set_corner_radius_all(radius)
	s.content_margin_left = px
	s.content_margin_right = px
	s.content_margin_top = py
	s.content_margin_bottom = py
	s.anti_aliasing_size = 0.6
	return s


static func label(text: String, f: Font, size: int, c := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	return l


static func button(text: String, fn: Callable, f: Font = null, size := 13, pad := Vector2i(12, 8)) -> Button:
	var b := Button.new()
	b.text = text
	style(b, box(GLASS, LINE, 8, pad.x, pad.y), box(Color(ACC, 0.28), ACC, 8, pad.x, pad.y), f if f else txt(), size)
	b.pressed.connect(fn)
	return b


static func style(b: Button, normal: StyleBoxFlat, down: StyleBoxFlat, f: Font, size: int) -> void:
	b.add_theme_stylebox_override("normal", normal)
	var h := normal.duplicate() as StyleBoxFlat
	h.bg_color = h.bg_color.lightened(0.06)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", down)
	b.add_theme_stylebox_override("hover_pressed", down)
	var d := normal.duplicate() as StyleBoxFlat
	d.bg_color.a *= 0.5
	b.add_theme_stylebox_override("disabled", d)
	var fo := box(Color.TRANSPARENT, ACC2, normal.corner_radius_top_left, 0, 0, 2)
	b.add_theme_stylebox_override("focus", fo)
	b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", size)
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(k, INK)
	b.add_theme_color_override("font_disabled_color", Color(INK, 0.45))


# The big orange one.
static func primary(text: String, fn: Callable, size := 28) -> Button:
	var b := Button.new()
	b.text = text
	var n := box(Color("#f04c1a"), Color.TRANSPARENT, 10, 26, 6)
	n.shadow_color = Color(1.0, 0.29, 0.12, 0.32)
	n.shadow_size = 9
	n.shadow_offset = Vector2(0, 4)
	style(b, n, box(Color("#c93a10"), Color.TRANSPARENT, 10, 26, 6), slant(), size)
	b.add_theme_stylebox_override("disabled", box(Color(0.32, 0.32, 0.33, 0.7), Color.TRANSPARENT, 10, 26, 6))
	b.clip_text = true
	b.pressed.connect(fn)
	return b


static func slider(lo: float, hi: float, step: float, v: float, fn: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = v
	s.custom_minimum_size = Vector2(110, 30)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tr := box(Color(1, 1, 1, 0.18), Color.TRANSPARENT, 3, 0, 2)
	var fi := box(ACC, Color.TRANSPARENT, 3, 0, 2)
	s.add_theme_stylebox_override("slider", tr)
	s.add_theme_stylebox_override("grabber_area", fi)
	s.add_theme_stylebox_override("grabber_area_highlight", fi)
	var im := Image.create(26, 26, false, Image.FORMAT_RGBA8)
	for y in 26: for x in 26: im.set_pixel(x, y, Color(1, 1, 1, clampf(12.0 - Vector2(x - 12.5, y - 12.5).length(), 0, 1)))
	var t := ImageTexture.create_from_image(im)
	for k: String in ["grabber", "grabber_highlight"]: s.add_theme_icon_override(k, t)
	s.value_changed.connect(fn)
	return s


static func scroll(horizontal: bool) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if horizontal else ScrollContainer.SCROLL_MODE_DISABLED
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if horizontal else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	s.scroll_deadzone = 8
	s.follow_focus = true
	return s
