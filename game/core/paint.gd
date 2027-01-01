# The painted textures: leaves and branches, signs, shop fronts, spectators, road wear. All drawn here, nothing is a file.
class_name Paint


# A canvas item that calls a function to draw itself (text and flat shapes).
class Easel:
	extends Node2D
	var fn: Callable
	func _draw() -> void: fn.call(self)


# A copy of its own: the font the screens use would keep the huge letters drawn here in memory for good.
static func _font() -> Font:
	var f := FontFile.new()
	f.data = (load("res://assets/fonts/teko-700.woff2") as FontFile).data
	return f


# ---------------------------------------------------------------- flora
# Atlas of 4 x 4 cells. Top half: four tall cells for whole trees, photographed from the 3D ones (world/flora.gd).
# Third row: two leaf clusters or branches, a frond, bark. Bottom row: two bushes, grass, fern.
static func leaves(b: Brush, cx: float, cy: float, rad: float, r: Rng, hue: float, sat: float, l0: float, l1: float, cnt: int, size := 1.0) -> void:
	for i in cnt:
		var a := r.f() * TAU
		var d := sqrt(r.f()) * rad
		var x := cx + cos(a) * d
		var y := cy + sin(a) * d * 0.86
		var up := clampf(0.5 - (y - cy) / rad * 0.55, 0.0, 1.0)
		var l := lerpf(l0, l1, clampf(up * 0.85 + (r.f() - 0.5) * 0.5, 0.0, 1.0))
		var s := rad * (0.075 + r.f() * 0.07) * size
		b.disc(x, y, s, s * 0.5, r.f() * PI, Brush.hsl(hue + (r.f() - 0.5) * 24.0, sat + (r.f() - 0.5) * 12.0, l))


static func cluster(b: Brush, x0: float, y0: float, w: float, r: Rng, hue: float, sat: float) -> void:
	var cx := x0 + w * 0.5
	var cy := y0 + w * 0.5
	for i in 9:
		var a := r.f() * TAU
		b.line(cx, cy, cx + cos(a) * w * 0.38, cy + sin(a) * w * 0.38, w * 0.011, Color("#33261c"))
	for k in 16:
		var a := k / 16.0 * TAU + r.f() * 0.4
		var d := w * (0.1 + 0.2 * r.f())
		leaves(b, cx + cos(a) * d, cy + sin(a) * d, w * (0.13 + r.f() * 0.05), r, hue, sat, 7.0 + 5.0 * r.f(), 22.0 + 18.0 * r.f(), 60, 1.3)


# A flat bough seen from above, growing up the cell from the trunk (bottom) to the tip (top).
static func bough(b: Brush, x0: float, y0: float, w: float, h: float, r: Rng, hue: float) -> void:
	var cx := x0 + w * 0.5
	var by := y0 + h * 0.99
	b.line(cx, by, cx, y0 + h * 0.06, w * 0.022, Color("#3a2a1e"))
	for k in 24:
		var f := k / 23.0
		var y := lerpf(by - h * 0.04, y0 + h * 0.05, f)
		var len := w * 0.46 * pow(1.0 - f, 0.62) * (0.8 + r.f() * 0.3) + w * 0.03
		for s: float in [-1.0, 1.0]:
			var ex := cx + s * len
			var ey := y - len * 0.55
			b.line(cx, y, ex, ey, w * 0.009, Color("#3a2a1e"))
			var steps := 5 + int(len / w * 34.0)
			for q in steps:
				var u := (q + r.f()) / steps
				var px := lerpf(cx, ex, u)
				var py := lerpf(y, ey, u)
				var nl := w * 0.052 * (0.7 + r.f() * 0.6)
				for z in 3:
					var a := -PI * 0.5 + s * (0.35 + 0.5 * r.f()) + (r.f() - 0.5) * 1.5
					b.line(px, py, px + cos(a) * nl, py + sin(a) * nl, w * 0.0085, Brush.hsl(hue + r.f() * 18.0, 24.0 + r.f() * 12.0, 8.0 + 18.0 * r.f() * (0.5 + 0.6 * u)))


static func frond(b: Brush, x0: float, y0: float, w: float, h: float, r: Rng) -> void:
	var cx := x0 + w * 0.5
	var by := y0 + h * 0.99
	for k in 58:
		var f := k / 57.0
		var y := lerpf(by - h * 0.06, y0 + h * 0.04, f)
		var len := w * 0.44 * pow(sin(PI * (0.1 + f * 0.86)), 0.55)
		for s: float in [-1.0, 1.0]:
			b.curve(Vector2(cx, y), Vector2(cx + s * len * 0.55, y - len * 0.5), Vector2(cx + s * len * (0.92 + r.f() * 0.12), y - len * (0.42 + r.f() * 0.2)), w * 0.02, w * 0.006, Brush.hsl(80 + r.f() * 26.0, 40.0, 13.0 + r.f() * 20.0), 4)
	b.line(cx, by, cx, y0 + h * 0.05, w * 0.018, Brush.hsl(62, 34, 28))


static func bark(b: Brush, x0: float, y0: float, w: float, r: Rng, hue: float, l: float) -> void:
	b.rect(x0, y0, w, w, Brush.hsl(hue, 24, l))
	for i in 420:
		var x := x0 + r.f() * w
		var y := y0 + r.f() * w
		b.line(x, y, clampf(x + (r.f() - 0.5) * w * 0.04, x0, x0 + w), minf(y + w * (0.05 + r.f() * 0.16), y0 + w * 0.985), w * (0.006 + r.f() * 0.014), Brush.hsl(hue + r.f() * 8.0, 20.0, l * (0.35 + r.f() * 1.3), 0.55))


static func bush(b: Brush, x0: float, y0: float, w: float, r: Rng, hue: float, sat: float, dry: bool) -> void:
	var cx := x0 + w * 0.5
	var by := y0 + w * 0.985
	if dry:
		for i in 330:
			var a := -PI * (0.06 + r.f() * 0.88)
			var l := w * (0.35 + r.f() * 0.55)
			var c := Brush.hsl(28, 22, 16 + r.f() * 12) if i < 40 else Brush.hsl(hue + r.f() * 20.0, sat, lerpf(18, 50, r.f()))
			b.curve(Vector2(cx + (r.f() - 0.5) * w * 0.14, by), Vector2(cx + cos(a) * l * 0.3, by + sin(a) * l * 0.75), Vector2(cx + cos(a) * l * 0.52, by + sin(a) * l), w * 0.012, w * 0.005, c, 4)
		return
	for i in 9:
		var a := -PI * (0.2 + r.f() * 0.6)
		b.line(cx, by, cx + cos(a) * w * 0.3, by + sin(a) * w * 0.5, w * 0.012, Color("#33261c"))
	for i in 70:
		var a := -PI * r.f()
		var d := pow(r.f(), 0.55)
		var q := r.f()
		var light := clampf(0.5 - sin(a) * d * 0.5, 0.0, 1.0) * (0.45 + 0.55 * q)
		leaves(b, cx + cos(a) * d * w * 0.4, by - w * 0.1 + sin(a) * d * w * 0.62, w * (0.075 + q * 0.05), r, hue, sat, lerpf(6, 12, light), lerpf(16, 40, light), 34, 1.2)


static func tuft(b: Brush, x0: float, y0: float, w: float, r: Rng, hue: float, sat: float, flowers := false) -> void:
	var by := y0 + w * 0.99
	for i in 300:
		var bx := x0 + w * (0.1 + r.f() * 0.8)
		var l := w * (0.3 + r.f() * 0.62) * (1.0 - absf(bx - x0 - w * 0.5) / w * 0.9)
		var lean := (r.f() - 0.5) * w * 0.34
		b.curve(Vector2(bx, by), Vector2(bx + lean * 0.3, by - l * 0.6), Vector2(bx + lean, by - l), w * 0.013, w * 0.004, Brush.hsl(hue + r.f() * 24.0, sat, lerpf(14, 44, r.f())), 4)
		if flowers and i % 14 == 0: b.disc(bx + lean, by - l, w * 0.016, w * 0.014, 0, Brush.hsl(46 if r.f() < 0.6 else 330, 60, 62))


static func flora(biome: String, seed_: int, size: int) -> CanvasItem:
	var b := Brush.new()
	var r := Rng.new(seed_)
	var c := 256.0
	var y2 := 512.0
	var y3 := 768.0
	if biome == "forest":
		bough(b, 0, y2, c, c, r, 98)
		cluster(b, c, y2, c, r, 84, 36)
		bough(b, c * 2, y2, c, c, r, 118)
		bark(b, c * 3, y2, c, r, 24, 15)
		bush(b, 0, y3, c, r, 96, 40, false)
		bush(b, c, y3, c, r, 30, 40, true)
		tuft(b, c * 2, y3, c, r, 78, 40)
		tuft(b, c * 3, y3, c, r, 88, 44, true)
	elif biome == "coast":
		cluster(b, 0, y2, c, r, 76, 32)
		cluster(b, c, y2, c, r, 88, 30)
		frond(b, c * 2, y2, c, c, r)
		bark(b, c * 3, y2, c, r, 30, 28)
		bush(b, 0, y3, c, r, 86, 26, false)
		bush(b, c, y3, c, r, 44, 30, true)
		tuft(b, c * 2, y3, c, r, 58, 34)
		tuft(b, c * 3, y3, c, r, 64, 34, true)
	elif biome == "desert":
		cluster(b, 0, y2, c, r, 66, 22)
		bush(b, c, y2, c, r, 66, 22, false)
		frond(b, c * 2, y2, c, c, r)
		bark(b, c * 3, y2, c, r, 30, 24)
		bush(b, 0, y3, c, r, 40, 30, true)
		bush(b, c, y3, c, r, 52, 28, true)
		tuft(b, c * 2, y3, c, r, 44, 34)
		tuft(b, c * 3, y3, c, r, 50, 32, true)
	else:
		cluster(b, 0, y2, c, r, 98, 32)
		cluster(b, c, y2, c, r, 88, 34)
		frond(b, c * 2, y2, c, c, r)
		bark(b, c * 3, y2, c, r, 26, 17)
		bush(b, 0, y3, c, r, 100, 28, false)
		bush(b, c, y3, c, r, 92, 28, false)
		tuft(b, c * 2, y3, c, r, 84, 30)
		tuft(b, c * 3, y3, c, r, 90, 30, true)
	return b.item(size / 1024.0)


# ----------------------------------------------------------- road wear
# 11 m x 30 m of cracks, sealed joints, patches and skid marks, painted twice with the same strokes: once as colour (R = how dark,
# G = how much of the paint is left) and once as relief (grey = level). shaders/bake_wear.gdshader joins the two.
static func road_wear(seed_: int, w: int, h: int, relief := false) -> CanvasItem:
	var b := Brush.new()
	var r := Rng.new(seed_)
	var W := 1100.0            # 1 unit = 1 cm
	var H := 3000.0
	var ink := func(c: Color, up: float) -> Color: return Color(up, up, up, c.a) if relief else c
	b.rect(0, 0, W, H, ink.call(Color(1, 1, 0), 0.5))
	var wrap := func(y0: float, y1: float, f: Callable) -> void:
		for o: float in [-H, 0.0, H]:
			if y1 + o > -40.0 and y0 + o < H + 40.0: f.call(o)
	for i in 5:                # patches: a slab of newer, smoother asphalt with a tar seam round it
		var pw := 90.0 + r.f() * 200.0
		var ph := 120.0 + r.f() * 420.0
		var x := 60.0 + r.f() * (W - pw - 120.0)
		var y := r.f() * H
		var k := 0.62 + r.f() * 0.2
		wrap.call(y, y + ph, func(o: float) -> void:
			b.rect(x, y + o, pw, ph, ink.call(Color(k, 0.25, 0.35, 0.72), 0.5 + (k - 0.72) * 3.0))
			for e: Array in [[x, y, x + pw, y], [x + pw, y, x + pw, y + ph], [x + pw, y + ph, x, y + ph], [x, y + ph, x, y]]:
				b.line(e[0], e[1] + o, e[2], e[3] + o, 4.0, ink.call(Color(0.2, 0.1, 0.8, 0.85), 0.68)))
	for i in 34:               # cracks, every third one sealed with a wide shiny bead
		var sealed := i % 3 == 0
		var p := Vector2(r.f() * W, r.f() * H)
		var a := PI * 0.5 + (r.f() - 0.5) * (1.0 if sealed else 2.6)
		var pts: Array[Vector2] = [p]
		for k in 10 + r.i(38):
			a += (r.f() - 0.5) * 0.85
			p += Vector2(cos(a), sin(a)) * 13.0
			pts.append(p)
		var wd := 4.0 + r.f() * 3.0 if sealed else 1.2 + r.f() * 1.4
		for o: float in [-H, 0.0, H]:
			for k in pts.size() - 1:
				var q := pts[k]
				var e := pts[k + 1]
				if q.y + o < -20.0 or q.y + o > H + 20.0: continue
				if sealed: b.line(q.x, q.y + o, e.x, e.y + o, wd * 2.2, ink.call(Color(0.5, 0.4, 0.35, 0.35), 0.56))
				b.line(q.x, q.y + o, e.x, e.y + o, wd, ink.call(Color(0.13, 0.08, 0.0, 0.9), 0.74 if sealed else 0.0))
				if not sealed and r.f() < 0.12:
					var bb := a + (1.2 if r.f() < 0.5 else -1.2)
					b.line(q.x, q.y + o, q.x + cos(bb) * 26.0, q.y + sin(bb) * 26.0 + o, wd * 0.7, ink.call(Color(0.18, 0.1, 0.0, 0.8), 0.1))
	for i in 12:               # rubber from hard braking
		var lane := 275.0 if r.f() < 0.5 else 825.0
		var x := lane + (r.f() - 0.5) * 240.0
		var y := r.f() * H
		var len := 200.0 + r.f() * 520.0
		var bend := (r.f() - 0.5) * 60.0
		var al := 0.2 + r.f() * 0.22
		if relief: continue
		wrap.call(y, y + len, func(o: float) -> void:
			b.curve(Vector2(x, y + o), Vector2(x + bend, y + len * 0.5 + o), Vector2(x + bend * 1.6, y + len + o), 11.0, 8.0, Color(0.42, 0.55, 0.45, al), 7))
	for y: float in [H * 0.21, H * 0.68]: b.line(0, y, W, y + (r.f() - 0.5) * 10.0, 3.0, ink.call(Color(0.25, 0.2, 0.1, 0.8), 0.15))      # paving joints
	for i in 260:              # oil spots and chewing gum
		var x := r.f() * W
		var near := exp(-pow((absf(x - 550.0) - 275.0) / 60.0, 2.0))
		if r.f() > 0.3 + near: continue
		var at := [r.f() * H, 2.0 + r.f() * 9.0, 2.0 + r.f() * 7.0, r.f() * 3.0, 0.15 + r.f() * 0.35]
		if not relief: b.disc(x, at[0], at[1], at[2], at[3], Color(0.5, 0.7, 0.5, at[4]))
	var it := b.item(1.0)
	(it as Node2D).scale = Vector2(w / W, h / H)
	return it


# --------------------------------------------------------------- prints
const PRINT := 2048.0
const NEON_WORDS := ["HOTEL", "BAR", "ARCADE", "RAMEN", "OPEN 24H", "CLUB", "TAXI", "DINER", "KARAOKE", "MOTEL", "TATTOO", "PAWN"]
const NEON_COLS := ["#ff2d95", "#22e6ff", "#ffb020", "#9b5cff", "#3dff7a", "#ff4b2b"]
const ADS := [
	["NITROX", "ENERGY · NO BRAKES", "#101418", "#ffd400"], ["MOTEL 77", "VACANCY · NEXT EXIT", "#7a1420", "#ffe9c9"],
	["KESTREL", "MOTORCYCLES", "#0d2a52", "#ffffff"], ["BIG AL’S", "DINER · OPEN LATE", "#f2e6cf", "#b8231c"],
	["SUNSET", "SURF COMPANY", "#ff7a3d", "#1b1b3a"], ["GRIT", "TIRE & CHAIN", "#1c1c1c", "#ff5a1f"],
]
const BOARDS := [
	["NITROX", "#101418", "#ffd400"], ["KESTREL", "#0d2a52", "#ffffff"], ["GRIT TYRES", "#1c1c1c", "#ff5a1f"], ["REDLINE", "#c21a12", "#ffffff"],
	["APEX OILS", "#f4c20d", "#111111"], ["VOLT", "#14a37a", "#ffffff"], ["TORQUE", "#ffffff", "#1a2f8f"], ["HALO BRAKES", "#5b2a86", "#ffe9c9"],
]
const SHOPS := [["NOODLES", "#ff4b2b"], ["MUSIC", "#9b5cff"], ["LIQUOR", "#22e6ff"], ["PIZZA", "#ffb020"], ["BARBER", "#3dff7a"], ["MOTO", "#ff2d95"]]


static func _uv(x: float, y: float, w: float, h: float, inset := 2.0) -> Color:
	return Color((x + inset) / PRINT, (y + inset) / PRINT, (w - inset * 2.0) / PRINT, (h - inset * 2.0) / PRINT)


static func uv_person(i: int) -> Color: return _uv(i % 16 * 128.0, 0, 128, 256, 3)
static func uv_sign(i: int) -> Color: return _uv(i * 256.0, 256, 256, 256)        # chevron L, chevron R, limit, bend, no entry, detour, white, checker
static func uv_gantry(finish: bool) -> Color: return _uv(1024.0 if finish else 0.0, 512, 1024, 96)
static func uv_banner(i: int) -> Color: return _uv(i % 4 * 512.0, 608.0 + i / 4 * 128.0, 512, 128)
static func uv_ad(i: int) -> Color: return _uv(i % 4 * 512.0, 864.0 + i / 4 * 224.0, 512, 224)      # 6 = road closed
static func uv_poster(i: int) -> Color: return _uv(1536.0 + i * 170.0, 1088, 170, 224)
static func uv_neon(i: int) -> Color: return _uv(i % 6 * 341.0, 1312.0 + i / 6 * 192.0, 341, 192, 4)
static func uv_fascia(i: int) -> Color: return _uv(i % 6 * 341.0, 1696, 341, 76, 3)
static func uv_goods(x: float, w: float) -> Color: return _uv(682.0 + 341.0 * x, 1772, 341.0 * w, 138, 3)        # bottles, for vending machines
# For shaders/shop.gdshader: where the far walls and the window displays start, and the size of one picture.
const SHOP_BACK := Vector2(0, 1772.0 / PRINT)
const SHOP_SHOW := Vector2(0, 1910.0 / PRINT)
const SHOP_PIC := Vector2(341.0 / PRINT, 138.0 / PRINT)


static func _text(e: CanvasItem, f: Font, s: String, cx: float, cy: float, px: int, col: Color, max_w: float, slant := 0.0, outline := 0) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var k := minf(1.0, max_w / w)
	e.draw_set_transform_matrix(Transform2D(Vector2(k, 0), Vector2(-slant, 1), Vector2(cx, cy)))
	var at := Vector2(-w * 0.5, (f.get_ascent(px) - f.get_descent(px)) * 0.5)
	if outline > 0: e.draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, outline, col)
	else: e.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
	e.draw_set_transform_matrix(Transform2D.IDENTITY)


# Somebody about 1.7 m tall, seen from the front. The last six are out in the rain: coats and umbrellas.
static func person(b: Brush, x0: float, r: Rng, wet: bool) -> void:
	var cx := x0 + 64.0
	var H := (244.0 if not wet else 212.0) * (0.84 + r.f() * 0.14)
	var top := 251.0 - H
	var skin := Color(r.pick(["#f1c9a5", "#dba77c", "#bd7f55", "#8c5c3c", "#6b432a", "#e9b996"]))
	var shirt := Brush.hsl(r.f() * 360.0, 30 + r.f() * 45, 26 + r.f() * 36)
	if wet: shirt = Color(r.pick(["#2c3038", "#4a3a2c", "#7a2420", "#26384a", "#b89a5c", "#3a4434"]))
	var pants := Color(r.pick(["#1f2a44", "#2b2b2e", "#4a4f5a", "#3b4a2f", "#5b4a3a", "#20242c", "#3a4a66"]))
	var coat := wet or r.f() < 0.25
	var step := (r.f() - 0.5) * 0.09
	var shade := Color(0, 0, 0, 0.26)
	for s: float in [-1.0, 1.0]:
		var fx := cx + s * H * 0.045 + s * step * H
		b.line(cx + s * H * 0.04, top + H * 0.52, fx, top + H * 0.93, H * 0.078, pants if s > 0.0 else pants.darkened(0.25))
		b.line(cx + s * H * 0.05, top + H * 0.55, fx + H * 0.018, top + H * 0.92, H * 0.022, shade)
		b.line(fx - H * 0.01, top + H * 0.972, fx + H * 0.03, top + H * 0.975, H * 0.045, Color("#0e0e10"))
	var hem := 0.66 if coat else 0.49
	b.line(cx, top + H * 0.25, cx, top + H * hem, H * 0.2, shirt)
	b.line(cx - H * 0.055, top + H * 0.225, cx + H * 0.055, top + H * 0.225, H * 0.1, shirt)
	if coat: b.line(cx - H * 0.02, top + H * 0.5, cx + H * 0.02, top + H * 0.66, H * 0.22, shirt)
	b.line(cx + H * 0.07, top + H * 0.24, cx + H * 0.08, top + H * hem, H * 0.06, shade)
	b.line(cx, top + H * 0.2, cx, top + H * hem, H * 0.008, Color(0, 0, 0, 0.45))
	b.line(cx - H * 0.05, top + H * 0.24, cx - H * 0.055, top + H * hem, H * 0.02, Color(1, 1, 1, 0.14))
	for k in 3: b.line(cx - H * 0.08, top + H * (0.34 + k * 0.06), cx - H * 0.02, top + H * (0.35 + k * 0.06), H * 0.01, Color(0, 0, 0, 0.18))
	if r.f() < 0.4: b.line(cx - H * 0.09, top + H * 0.2, cx + H * 0.08, top + H * 0.46, H * 0.018, Color("#1a1612"))           # a bag over the shoulder
	var sleeve := shirt if coat or r.f() < 0.55 else skin
	for s: float in [-1.0, 1.0]:
		var hold := wet and s > 0.0
		var up := not wet and r.f() < 0.4
		var hx := cx + s * H * (0.2 if up else 0.09 if hold else 0.15)
		var hy := top + H * (0.03 if up else 0.3 if hold else 0.5)
		var ex := cx + s * H * (0.19 if up else 0.17 if hold else 0.15)
		var ey := top + H * (0.2 if up else 0.38 if hold else 0.36)
		b.line(cx + s * H * 0.1, top + H * 0.22, ex, ey, H * 0.056, sleeve)
		b.line(ex, ey, hx, hy, H * 0.047, sleeve)
		if s > 0.0: b.line(cx + H * 0.115, top + H * 0.24, ex + H * 0.012, ey, H * 0.02, shade)
		b.disc(hx, hy, H * 0.028, H * 0.03, 0, skin)
		if up and r.f() < 0.45:
			b.line(hx, hy, hx + s * H * 0.03, hy + H * 0.16, 2.0, Color("#d8d8d8"))
			b.rect(hx - H * 0.02, hy, s * H * 0.12, H * 0.08, Brush.hsl(r.f() * 360.0, 80, 50))
	b.line(cx, top + H * 0.13, cx, top + H * 0.18, H * 0.05, skin.darkened(0.25))
	b.disc(cx, top + H * 0.085, H * 0.054, H * 0.07, 0, skin)
	b.disc(cx + H * 0.024, top + H * 0.09, H * 0.03, H * 0.055, 0, Color(0, 0, 0, 0.16))
	for s: float in [-1.0, 1.0]: b.disc(cx + s * H * 0.02, top + H * 0.082, H * 0.007, H * 0.006, 0, Color("#1a1210"))
	var hair := Brush.hsl(r.f() * 360.0, 60, 42) if r.f() < 0.35 else Color(r.pick(["#1b1410", "#3a2a1c", "#111111", "#6b5a48", "#c9b79a"]))
	b.disc(cx, top + H * 0.05, H * 0.062, H * 0.045, 0, hair)
	if r.f() < 0.4: for s: float in [-1.0, 1.0]: b.line(cx + s * H * 0.052, top + H * 0.06, cx + s * H * 0.06, top + H * 0.16, H * 0.03, hair)
	if wet:                    # umbrella
		var c := Color(r.pick(["#14161a", "#b81c1c", "#e0c030", "#1c4a8a", "#14161a", "#d84a8a"]))
		var ux := cx + H * 0.09
		var uy := top - H * 0.02
		b.line(ux, top + H * 0.32, ux, uy - H * 0.1, 2.2, Color("#20201f"))
		for k in 15:
			var t := k / 14.0 * 2.0 - 1.0
			b.line(ux, uy - H * 0.14, ux + t * 54.0, uy + H * 0.045 * (1.0 - t * t * 0.1), 9.0, c.darkened(0.16 + 0.2 * absf(t + 0.35)) if k % 2 else c.darkened(0.1 * absf(t + 0.35)))
		for k in 5: b.disc(ux + (k - 2) * 24.0, uy + H * 0.065, 11, 6, 0, Color(0, 0, 0, 0.35))


# The far wall of each shop, 341 x 138 for about 4.6 x 2.5 m.
static func shop_back(b: Brush, i: int, x: float, y: float, r: Rng) -> void:
	var w := 341.0
	var h := 138.0
	var wall := Color(["#7a2a1c", "#3a2450", "#123c46", "#6a3a24", "#2c5a4a", "#2a2c34"][i])
	b.rect(x, y, w, h, wall)
	for k in 5: b.glow(x + 34 + k * 68, y + 8, 60, Color(1, 0.95, 0.85, 0.22))
	var bottles := func(x0: float, x1: float, base: float, hh: float) -> void:
		var q := x0
		while q < x1 - 4.0:
			var bw := 4.0 + r.f() * 3.5
			var bh := hh * (0.6 + r.f() * 0.4)
			var c := Brush.hsl(r.pick([34.0, 40.0, 110.0, 150.0, 190.0, 8.0, 48.0]), 60, 30 + r.f() * 32)
			b.rect(q, base - bh * 0.68, bw, bh * 0.68, c)
			b.rect(q + bw * 0.3, base - bh, bw * 0.4, bh * 0.34, c.darkened(0.2))
			b.rect(q + 0.6, base - bh * 0.46, bw - 1.2, bh * 0.2, Color(1, 0.96, 0.86, 0.75))
			b.line(q + bw * 0.25, base - bh * 0.64, q + bw * 0.25, base - 2, 0.8, Color(1, 1, 1, 0.35))
			q += bw + 1.2 + r.f() * 2.0
	var shelf := func(x0: float, x1: float, at: float) -> void:
		b.rect(x0, at, x1 - x0, 3.0, Color(0.07, 0.05, 0.04))
		b.rect(x0, at + 3.0, x1 - x0, 5.0, Color(0, 0, 0, 0.28))
	match i:
		0:                         # noodles: menu boards, bowls, a steaming counter
			for k in 6:
				b.rect(x + 12 + k * 54, y + 12, 46, 32, Color("#ffe9b8"))
				b.disc(x + 26 + k * 54, y + 28, 10, 9, 0, Brush.hsl(18 + r.f() * 22, 70, 46))
				for q in 3: b.rect(x + 40 + k * 54, y + 18 + q * 8, 14, 3, Color("#7a1c10"))
			for q in 2:
				shelf.call(x + 8, x + 332, y + 72 + q * 20)
				for k in 24: b.disc(x + 16 + k * 13.3, y + 68 + q * 20, 5.0, 3.6, 0, Color(r.pick(["#f4f0e4", "#c83a24", "#2c5a8a", "#e8d8b0"])))
			b.rect(x, y + 106, w, 32, Color("#3a1a10"))
			b.rect(x, y + 104, w, 4, Color("#c89a5a"))
			for k in 4:
				b.disc(x + 50 + k * 80, y + 100, 15, 8, 0, Color("#9aa0a6"))
				b.glow(x + 50 + k * 80, y + 82, 22, Color(1, 1, 1, 0.35))
		1:                         # music: guitars on the wall, amplifiers below
			for k in 9:
				var gx := x + 22 + k * 37.0
				var c := Brush.hsl(r.f() * 360.0, 70, 34 + r.f() * 22)
				b.line(gx, y + 16, gx, y + 56, 3.4, Color("#3a2416"))
				b.rect(gx - 3.4, y + 9, 7, 10, Color("#20140c"))
				b.disc(gx, y + 58, 8, 8, 0, c)
				b.disc(gx, y + 72, 11, 11, 0, c)
				b.disc(gx, y + 65, 3.0, 3.0, 0, Color("#100c0a"))
				b.rect(gx - 3, y + 76, 6, 2.4, Color("#d8d8d8"))
				b.disc(gx - 4, y + 69, 3, 4, 0.5, Color(1, 1, 1, 0.3))
			for k in 7:
				b.rect(x + 8 + k * 47, y + 94, 42, 42, Color("#16161a"))
				b.rect(x + 11 + k * 47, y + 104, 36, 29, Color("#34343c"))
				for q in 2: b.disc(x + 21 + k * 47 + q * 16, y + 118, 7, 7, 0, Color("#101014"))
				b.rect(x + 12 + k * 47, y + 97, 34, 4, Color(r.pick(["#c8a44a", "#d83a2a", "#9aa0aa"])))
		2:                         # liquor: four shelves of bottles, lit from behind
			for q in 4:
				b.glow(x + 90, y + 20 + q * 34, 120, Color(0.5, 0.9, 1.0, 0.16))
				b.glow(x + 260, y + 20 + q * 34, 120, Color(0.5, 0.9, 1.0, 0.16))
				shelf.call(x + 4, x + 337, y + 31 + q * 34)
				bottles.call(x + 6, x + 334, y + 31 + q * 34, 25.0)
		3:                         # pizza: bricks, the oven, a chalk board
			for q in 14: for k in 16: b.rect(x + k * 22 + (11 if q % 2 else 0) - 8, y + q * 10, 20.5, 8.6, Brush.hsl(14 + r.f() * 8, 48, 24 + r.f() * 11))
			b.disc(x + 92, y + 84, 62, 52, 0, Color("#5a5650"))
			b.disc(x + 92, y + 90, 46, 36, 0, Color("#120804"))
			b.glow(x + 92, y + 98, 44, Color(1.0, 0.45, 0.08, 1.0))
			b.disc(x + 92, y + 108, 30, 7, 0, Color("#ffd060"))
			b.rect(x + 40, y + 122, 110, 16, Color("#4a4640"))
			b.rect(x + 184, y + 12, 140, 66, Color("#14201a"))
			for q in 6: b.rect(x + 194, y + 20 + q * 9, 50 + r.f() * 60, 3, Color(1, 1, 0.94, 0.75))
			b.rect(x + 170, y + 104, 171, 34, Color("#7a4a26"))
			b.rect(x + 170, y + 100, 171, 5, Color("#e0c090"))
			for k in 5: b.disc(x + 190 + k * 32, y + 97, 13, 4, 0, Color("#e8a040"))
		4:                         # barber: lit mirrors over a long shelf
			for q in 12: b.rect(x + q * 29, y + 92, 14.5, 46, Color(1, 1, 1, 0.1))
			for k in 4:
				var mx := x + 12 + k * 82.0
				b.rect(mx, y + 14, 70, 62, Color("#e8d8b0"))
				b.rect(mx + 5, y + 19, 60, 52, Color("#a8c8c8"))
				b.line(mx + 14, y + 66, mx + 44, y + 22, 9, Color(1, 1, 1, 0.3))
				for q in 7: b.glow(mx + 2 + q * 11, y + 15, 7, Color(1, 0.95, 0.8, 1.0))
				b.disc(mx + 35, y + 54, 9, 11, 0, Color("#3a2a24"))
			shelf.call(x, x + 341, y + 82)
			bottles.call(x + 6, x + 334, y + 82, 12.0)
		_:                         # motorcycle gear: helmets, tyres, jackets
			for q in 2:
				shelf.call(x + 6, x + 226, y + 38 + q * 34)
				for k in 8:
					var c := Brush.hsl(r.f() * 360.0, 75, 30 + r.f() * 34)
					b.disc(x + 22 + k * 27, y + 27 + q * 34, 11, 10.5, 0, c)
					b.disc(x + 26 + k * 27, y + 28 + q * 34, 7.4, 4.2, 0, Color("#0c0e12"))
					b.disc(x + 18 + k * 27, y + 21 + q * 34, 3.6, 2, -0.5, Color(1, 1, 1, 0.5))
			for k in 3:
				var tx := x + 252 + k * 34.0
				b.disc(tx, y + 34, 17, 24, 0, Brush.hsl(r.f() * 360.0, 60, 30))
				for z: float in [-1.0, 1.0]: b.line(tx + z * 13, y + 22, tx + z * 18, y + 56, 8, Brush.hsl(0, 0, 14))
				b.line(tx, y + 14, tx, y + 58, 2, Color(1, 1, 1, 0.4))
			for k in 11:
				b.disc(x + 18 + k * 31, y + 112, 15, 23, 0, Color("#0e0e10"))
				b.disc(x + 18 + k * 31, y + 112, 9, 14, 0, Color("#3a3c42"))
				b.disc(x + 18 + k * 31, y + 112, 6, 10, 0, Color("#141418"))


# What stands right behind the glass, on nothing.
static func shop_show(b: Brush, i: int, x: float, y: float, r: Rng) -> void:
	var h := 138.0
	var fig := func(cx: float, size: float, c: Color) -> void:        # somebody inside, seen against the light
		b.line(cx, y + h - size * 0.52, cx, y + h - size * 0.8, size * 0.24, c)
		b.disc(cx, y + h - size * 0.95, size * 0.075, size * 0.1, 0, Color("#2a1a14"))
		for s: float in [-1.0, 1.0]: b.line(cx + s * size * 0.06, y + h, cx + s * size * 0.05, y + h - size * 0.5, size * 0.1, Color("#14141a"))
	match i:
		0:
			for k in 5:
				var lx := x + 36 + k * 67.0
				b.line(lx, y + 4, lx, y + 16, 1.2, Color("#1a1010"))
				b.glow(lx, y + 27, 26, Color(1.0, 0.25, 0.1, 0.7))
				b.disc(lx, y + 27, 13, 12, 0, Color("#e8341c"))
				b.disc(lx, y + 27, 6, 11, 0, Color("#ff8a4a"))
			for k in 3: fig.call(x + 60 + k * 90.0 + r.f() * 20.0, 96, Brush.hsl(r.f() * 360.0, 40, 26))
			b.rect(x + 8, y + 112, 325, 7, Color("#5a2c18"))
			for k in 6: b.line(x + 30 + k * 56, y + 119, x + 30 + k * 56, y + 138, 4, Color("#2a1a12"))
		1:
			for k in 3:
				var gx := x + 60 + k * 74.0
				var c: Color = [Color("#d8201c"), Color("#e8c030"), Color("#2a7ad8")][k]
				b.line(gx, y + 30, gx - 2, y + 92, 5, Color("#5a3a20"))
				b.disc(gx - 2, y + 94, 15, 14, 0, c)
				b.disc(gx - 3, y + 114, 20, 18, 0, c)
				b.disc(gx - 3, y + 104, 6, 6, 0, Color("#0c0a0a"))
			b.disc(x + 290, y + 104, 30, 30, 0, Color("#c8ccd0"))
			b.disc(x + 290, y + 104, 26, 26, 0, Color("#f0ece0"))
			for s: float in [-1.0, 1.0]: b.disc(x + 290 + s * 24, y + 62, 17, 4, s * 0.2, Color("#e0b040"))
		2:
			for q in 4: for k in 8 - q * 2:
				var bx := x + 30 + q * 12 + k * 12.0
				b.rect(bx, y + 112 - q * 26, 8, 24, Brush.hsl(r.pick([36.0, 130.0, 12.0]), 70, 40))
				b.rect(bx + 2.5, y + 104 - q * 26, 3, 9, Color("#1a2a14"))
				b.rect(bx + 1, y + 120 - q * 26, 6, 7, Color("#f4ead0"))
			b.rect(x + 150, y + 40, 84, 56, Color("#e8d020"))
			b.rect(x + 158, y + 50, 68, 18, Color("#c81c14"))
			b.rect(x + 164, y + 76, 56, 10, Color("#1a1a1a"))
			for k in 4: b.rect(x + 244 + k * 22, y + 106, 20, 32, Brush.hsl(28, 46, 26 + k * 3))
		3:
			for k in 3:
				var tx := x + 64 + k * 100.0
				b.disc(tx, y + 98, 34, 5, 0, Color("#d8302a"))
				b.line(tx, y + 100, tx, y + 138, 5, Color("#1a1412"))
				b.disc(tx, y + 94, 15, 3.5, 0, Color("#f0b050"))
				if k != 1: fig.call(tx + 38, 92, Brush.hsl(r.f() * 360.0, 40, 30))
			b.rect(x + 130, y + 14, 80, 22, Color("#123a1c"))
			b.rect(x + 136, y + 20, 68, 10, Color("#f4ece0"))
		4:
			for k in 2:
				var cx := x + 86 + k * 130.0
				b.rect(cx - 18, y + 84, 38, 24, Color("#a01c18"))
				b.rect(cx + 12, y + 50, 11, 46, Color("#b8241e"))
				b.rect(cx - 20, y + 78, 30, 5, Color("#d8d8d8"))
				b.line(cx, y + 108, cx, y + 130, 8, Color("#c8ccd0"))
				b.disc(cx, y + 133, 20, 4, 0, Color("#9aa0a6"))
			fig.call(x + 150, 112, Color("#e8e8e8"))
			for k in 9: b.line(x + 302, y + 30 + k * 9, x + 318, y + 22 + k * 9, 4.4, Color(["#e02018", "#f4f4f4", "#1c3cb0"][k % 3]))
			b.rect(x + 300, y + 14, 20, 7, Color("#c8ccd0"))
			b.rect(x + 300, y + 104, 20, 7, Color("#c8ccd0"))
		_:
			for wx: float in [72.0, 196.0]:
				b.disc(x + wx, y + 108, 27, 27, 0, Color("#0c0c0e"))
				b.disc(x + wx, y + 108, 18, 18, 0, Color("#7a7e86"))
				b.disc(x + wx, y + 108, 14, 14, 0, Color("#121216"))
			b.line(x + 72, y + 108, x + 104, y + 62, 6, Color("#c89a3a"))
			b.line(x + 196, y + 108, x + 146, y + 96, 8, Color("#9aa0a8"))
			b.rect(x + 112, y + 78, 44, 32, Color("#2a2c32"))
			b.line(x + 96, y + 66, x + 150, y + 62, 24, Color("#d81c18"))
			b.line(x + 150, y + 66, x + 212, y + 52, 11, Color("#1a1a1e"))
			b.line(x + 206, y + 52, x + 226, y + 46, 8, Color("#d81c18"))
			b.disc(x + 88, y + 62, 11, 13, 0, Color("#d81c18"))
			b.glow(x + 80, y + 62, 12, Color(1, 1, 0.9, 0.8))
			for k in 3: b.disc(x + 262 + k * 28, y + 118 - k * 4, 13, 13, 0, Brush.hsl(k * 120.0, 70, 46))


static func prints(size: int) -> CanvasItem:
	var e := Easel.new()
	var f := _font()
	var crowd := Brush.new()
	var r := Rng.new(4109)
	for i in 16: person(crowd, i * 128.0, r, i >= 10)
	var shop := Brush.new()
	for i in 6:
		shop_back(shop, i, i * 341.0, 1772.0, r)
		shop_show(shop, i, i * 341.0, 1910.0, r)
	e.fn = func(c: CanvasItem) -> void:
		var W := Color("#f4f4f0")
		var K := Color("#111111")
		for i in 2:            # chevrons
			var x := i * 256.0
			c.draw_rect(Rect2(x, 256, 256, 256), Color("#f4c20d"))
			c.draw_rect(Rect2(x + 10, 266, 236, 236), K, false, 12)
			var d := 1.0 if i else -1.0
			var m := x + 128.0
			var pt := func(px: float, py: float) -> Vector2: return Vector2(m + d * px, 256 + py)
			c.draw_colored_polygon(PackedVector2Array([pt.call(-68, 44), pt.call(-8, 44), pt.call(68, 128), pt.call(8, 128)]), K)
			c.draw_colored_polygon(PackedVector2Array([pt.call(8, 128), pt.call(68, 128), pt.call(-8, 212), pt.call(-68, 212)]), K)
		c.draw_circle(Vector2(640, 384), 122, Color("#c8141c"), true, -1, true)
		c.draw_circle(Vector2(640, 384), 94, W, true, -1, true)
		_text(c, f, "80", 640, 392, 150, K, 200)
		c.draw_colored_polygon(PackedVector2Array([Vector2(896, 266), Vector2(1018, 500), Vector2(774, 500)]), Color("#c8141c"))
		c.draw_colored_polygon(PackedVector2Array([Vector2(896, 306), Vector2(984, 480), Vector2(808, 480)]), W)
		c.draw_polyline(PackedVector2Array([Vector2(866, 468), Vector2(868, 436), Vector2(890, 416), Vector2(914, 398), Vector2(918, 360)]), K, 16, true)
		c.draw_circle(Vector2(1152, 384), 120, Color("#c8141c"), true, -1, true)
		c.draw_rect(Rect2(1072, 362, 160, 44), W)
		c.draw_rect(Rect2(1280, 256, 256, 256), Color("#e8641a"))
		c.draw_rect(Rect2(1290, 266, 236, 236), K, false, 10)
		_text(c, f, "DETOUR", 1408, 332, 92, K, 210)
		c.draw_rect(Rect2(1318, 420, 130, 26), K)
		c.draw_colored_polygon(PackedVector2Array([Vector2(1440, 392), Vector2(1500, 433), Vector2(1440, 474)]), K)
		c.draw_rect(Rect2(1536, 256, 256, 256), Color.WHITE)
		for y in 4: for x in 8: c.draw_rect(Rect2(1792 + x * 32, 256 + y * 64, 32, 64), W if (x + y) % 2 else Color("#0c0c0c"))
		for k in 2:            # start and finish boards
			var x := k * 1024.0
			for i in 32: for j in 3: c.draw_rect(Rect2(x + i * 32, 512 + j * 32, 32, 32), W if (i + j) % 2 else Color("#0c0c0c"))
			c.draw_rect(Rect2(x + 312, 518, 400, 84), Color("#b3161b") if k else Color("#0f6b2c"))
			_text(c, f, "FINISH" if k else "START", x + 512, 566, 104, Color.WHITE, 380, 0.2)
		for i in 8:            # trackside boards
			var x := i % 4 * 512.0
			var y := 608.0 + i / 4 * 128.0
			c.draw_rect(Rect2(x, y, 512, 128), Color(BOARDS[i][1]))
			c.draw_rect(Rect2(x, y + 104, 512, 24), Color(0, 0, 0, 0.14))
			_text(c, f, BOARDS[i][0], x + 256, y + 60, 118, Color(BOARDS[i][2]), 440, 0.2)
			c.draw_rect(Rect2(x + 18, y + 108, 476, 6), Color(BOARDS[i][2]))
		for i in 6:            # billboards
			var x := i % 4 * 512.0
			var y := 864.0 + i / 4 * 224.0
			c.draw_rect(Rect2(x, y, 512, 224), Color(ADS[i][2]))
			c.draw_colored_polygon(PackedVector2Array([Vector2(x + 300, y), Vector2(x + 512, y), Vector2(x + 512, y + 224), Vector2(x + 200, y + 224)]), Color(ADS[i][3], 0.12))
			_text(c, f, ADS[i][0], x + 256, y + 92, 168, Color(ADS[i][3]), 460, 0.2)
			_text(c, f, ADS[i][1], x + 256, y + 178, 48, Color(ADS[i][3]), 460)
			c.draw_rect(Rect2(x + 12, y + 12, 488, 200), Color(ADS[i][3]), false, 5)
		c.draw_rect(Rect2(1024, 1088, 512, 224), W)
		for k in 9: c.draw_colored_polygon(PackedVector2Array([Vector2(1024 + k * 57, 1312), Vector2(1024 + k * 57 + 28, 1312), Vector2(1024 + minf(512, k * 57 + 92), 1248), Vector2(1024 + minf(512, k * 57 + 64), 1248)]), Color("#d8321e"))
		_text(c, f, "ROAD CLOSED", 1280, 1172, 140, K, 470)
		for i in 3:            # posters for the bus shelters
			var x := 1536.0 + i * 170.0
			var y := 1088.0
			c.draw_rect(Rect2(x, y, 170, 224), Color(["#0b0f1e", "#2a0d3a", "#ff8a4a"][i]))
			match i:
				0:
					for g in 6: c.draw_circle(Vector2(x + 85, y + 96), 70.0 - g * 10.0, Color(0.2, 0.9, 1.0, 0.09))
					c.draw_rect(Rect2(x + 62, y + 36, 46, 118), Color("#14d8c8"))
					c.draw_rect(Rect2(x + 62, y + 36, 12, 118), Color(1, 1, 1, 0.35))
					c.draw_rect(Rect2(x + 66, y + 28, 38, 9), Color("#c8d0d8"))
					_text(c, f, "VOLT", x + 85, y + 98, 46, Color("#07141a"), 42)
					_text(c, f, "WIDE AWAKE", x + 85, y + 190, 44, Color.WHITE, 150)
				1:
					c.draw_circle(Vector2(x + 85, y + 78), 48, Color("#ff3d7a"))
					for k in 9: c.draw_rect(Rect2(x + k * 19, y + 100 - (k * 37 % 50), 17, 90 + (k * 37 % 50)), Color("#0c0614"))
					for k in 30: c.draw_rect(Rect2(x + 4 + (k * 53 % 160), y + 90 + (k * 31 % 60), 3, 3), Color("#ffd060"))
					c.draw_colored_polygon(PackedVector2Array([Vector2(x + 60, y + 224), Vector2(x + 82, y + 130), Vector2(x + 88, y + 130), Vector2(x + 110, y + 224)]), Color("#3a2450"))
					_text(c, f, "MIDNIGHT", x + 85, y + 24, 40, Color.WHITE, 150)
					_text(c, f, "RUN", x + 85, y + 200, 62, Color("#ffd060"), 150, 0.2)
				_:
					for k in 7: c.draw_rect(Rect2(x, y + k * 20, 170, 21), Color("#ff6a4a").lerp(Color("#ffd27a"), k / 6.0))
					c.draw_circle(Vector2(x + 85, y + 128), 34, Color("#fff0c0"))
					c.draw_rect(Rect2(x, y + 132, 170, 92), Color("#0e5a74"))
					for k in 8: c.draw_rect(Rect2(x + 60 - k * 3, y + 138 + k * 8, 50 + k * 6, 3), Color(1, 0.9, 0.7, 0.6))
					_text(c, f, "CORAL", x + 85, y + 34, 66, Color("#7a1c30"), 150)
					_text(c, f, "COAST · 2 H", x + 85, y + 204, 36, Color.WHITE, 150)
		for i in 12:           # neon: bent tube, so letters are outlines with a white-hot core and a wide coloured halo
			var x := i % 6 * 341.0
			var y := 1312.0 + i / 6 * 192.0
			var col := Color(NEON_COLS[i % 6])
			c.draw_rect(Rect2(x, y, 341, 192), Color("#060609"))
			for g in 6: c.draw_rect(Rect2(x + 18, y + 18, 305, 156), Color(col, 0.07 + g * 0.02), false, 34.0 - g * 6.0)
			c.draw_rect(Rect2(x + 18, y + 18, 305, 156), col, false, 6)
			c.draw_rect(Rect2(x + 18, y + 18, 305, 156), col.lerp(Color.WHITE, 0.7), false, 2)
			for g: Array in [[30, 0.07], [20, 0.1], [12, 0.18]]: _text(c, f, NEON_WORDS[i], x + 170, y + 100, 128, Color(col, g[1]), 262, 0.2, g[0])
			_text(c, f, NEON_WORDS[i], x + 170, y + 100, 128, col.darkened(0.55), 262, 0.2)
			_text(c, f, NEON_WORDS[i], x + 170, y + 100, 128, col, 262, 0.2, 6)
			_text(c, f, NEON_WORDS[i], x + 170, y + 100, 128, Color("#0a0a0e"), 262, 0.2)
			_text(c, f, NEON_WORDS[i], x + 170, y + 100, 128, Color(col, 0.35), 262, 0.2)
			_text(c, f, NEON_WORDS[i], x + 170, y + 100, 128, col.lerp(Color.WHITE, 0.75), 262, 0.2, 2)
			_text(c, f, NEON_WORDS[i], x + 170, y + 100, 128, Color(col.darkened(0.3), 0.6), 262, 0.2)
		for i in 6:            # shop fascias
			var x := i * 341.0
			c.draw_rect(Rect2(x, 1696, 341, 76), Color("#08080b"))
			var col := Color(SHOPS[i][1])
			for g: Array in [[18, 0.1], [9, 0.2]]: _text(c, f, SHOPS[i][0], x + 170, 1739, 84, Color(col, g[1]), 292, 0.0, g[0])
			_text(c, f, SHOPS[i][0], x + 170, 1739, 84, col.lerp(Color.WHITE, 0.12), 292)
			for z: float in [1703.0, 1765.0]: c.draw_rect(Rect2(x + 8, z, 325, 3), Color(col, 0.8))
	var root := Node2D.new()
	root.add_child(crowd.item(1.0))
	root.add_child(shop.item(1.0))
	root.add_child(e)
	root.scale = Vector2(size / PRINT, size / PRINT)
	return root


# Names and numbers for the riders' backs: a strip of 16 cells, made for each race.
static func patches(list: Array) -> CanvasItem:
	var e := Easel.new()
	var f := _font()
	e.fn = func(c: CanvasItem) -> void:
		for i in list.size():
			var p: Dictionary = list[i]
			var x := i % 8 * 128.0
			var y := i / 8 * 128.0
			if p.get("cop"): _text(c, f, "POLICE", x + 64, y + 62, 56, Color.WHITE, 116)
			else:
				_text(c, f, p.name, x + 64, y + 22, 40, p.ink, 116)
				_text(c, f, str(p.number), x + 62, y + 84, 122, p.ink, 118, 0.18)
	return e
