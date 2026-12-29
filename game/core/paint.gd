# The painted textures: leaves and branches, signs, shop fronts, spectators, road wear. All drawn here, nothing is a file.
class_name Paint


# A canvas item that calls a function to draw itself (text and flat shapes).
class Easel:
	extends Node2D
	var fn: Callable
	func _draw() -> void: fn.call(self)


static func _font() -> Font: return load("res://assets/fonts/teko-700.woff2")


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
# 11 m x 30 m of cracks, sealed joints, patches and skid marks. R = how dark, G = how much of the paint is left, B = polish.
static func road_wear(seed_: int, w: int, h: int) -> CanvasItem:
	var b := Brush.new()
	var r := Rng.new(seed_)
	var W := 1100.0            # 1 unit = 1 cm
	var H := 3000.0
	b.rect(0, 0, W, H, Color(1, 1, 0))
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
			b.rect(x, y + o, pw, ph, Color(k, 0.25, 0.35, 0.72))
			for e: Array in [[x, y, x + pw, y], [x + pw, y, x + pw, y + ph], [x + pw, y + ph, x, y + ph], [x, y + ph, x, y]]:
				b.line(e[0], e[1] + o, e[2], e[3] + o, 4.0, Color(0.2, 0.1, 0.8, 0.85)))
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
				if sealed: b.line(q.x, q.y + o, e.x, e.y + o, wd * 2.2, Color(0.5, 0.4, 0.35, 0.35))
				b.line(q.x, q.y + o, e.x, e.y + o, wd, Color(0.13, 0.08, 0.85 if sealed else 0.0, 0.9))
				if not sealed and r.f() < 0.12:
					var bb := a + (1.2 if r.f() < 0.5 else -1.2)
					b.line(q.x, q.y + o, q.x + cos(bb) * 26.0, q.y + sin(bb) * 26.0 + o, wd * 0.7, Color(0.18, 0.1, 0.0, 0.8))
	for i in 12:               # rubber from hard braking
		var lane := 275.0 if r.f() < 0.5 else 825.0
		var x := lane + (r.f() - 0.5) * 240.0
		var y := r.f() * H
		var len := 200.0 + r.f() * 520.0
		var bend := (r.f() - 0.5) * 60.0
		var al := 0.2 + r.f() * 0.22
		wrap.call(y, y + len, func(o: float) -> void:
			b.curve(Vector2(x, y + o), Vector2(x + bend, y + len * 0.5 + o), Vector2(x + bend * 1.6, y + len + o), 11.0, 8.0, Color(0.3, 0.55, 0.45, al), 7))
	for y: float in [H * 0.21, H * 0.68]: b.line(0, y, W, y + (r.f() - 0.5) * 10.0, 3.0, Color(0.25, 0.2, 0.1, 0.8))      # paving joints
	for i in 260:              # oil spots and chewing gum
		var x := r.f() * W
		var near := exp(-pow((absf(x - 550.0) - 275.0) / 60.0, 2.0))
		if r.f() > 0.3 + near: continue
		b.disc(x, r.f() * H, 2.0 + r.f() * 9.0, 2.0 + r.f() * 7.0, r.f() * 3.0, Color(0.4, 0.7, 0.5, 0.15 + r.f() * 0.35))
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
static func uv_ad(i: int) -> Color: return _uv(i % 4 * 512.0, 864.0 + i / 4 * 224.0, 512, 224)      # 6 = road closed, 7 = police line
static func uv_neon(i: int) -> Color: return _uv(i % 6 * 341.0, 1312.0 + i / 6 * 192.0, 341, 192, 4)
static func uv_shop(i: int) -> Color: return _uv(i % 6 * 341.0, 1696, 341, 352, 3)


static func _text(e: CanvasItem, f: Font, s: String, cx: float, cy: float, px: int, col: Color, max_w: float, slant := 0.0) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var k := minf(1.0, max_w / w)
	e.draw_set_transform_matrix(Transform2D(Vector2(k, 0), Vector2(-slant, 1), Vector2(cx, cy)))
	e.draw_string(f, Vector2(-w * 0.5, (f.get_ascent(px) - f.get_descent(px)) * 0.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
	e.draw_set_transform_matrix(Transform2D.IDENTITY)


static func person(b: Brush, x0: float, r: Rng) -> void:
	var cx := x0 + 64.0
	var H := 244.0 * (0.8 + r.f() * 0.16)
	var top := 250.0 - H
	var skin := Color(r.pick(["#f1c9a5", "#dba77c", "#bd7f55", "#8c5c3c", "#6b432a", "#e9b996"]))
	var shirt := Brush.hsl(r.f() * 360.0, 35 + r.f() * 50, 28 + r.f() * 45)
	var pants := Color(r.pick(["#1f2a44", "#2b2b2e", "#4a4f5a", "#3b4a2f", "#5b4a3a", "#20242c", "#6a6f7a"]))
	for s: float in [-1.0, 1.0]:
		b.line(cx + s * H * 0.045, top + H * 0.54, cx + s * H * 0.05, top + H * 0.94, H * 0.075, pants)
		b.line(cx + s * H * 0.04, top + H * 0.975, cx + s * H * 0.075, top + H * 0.975, H * 0.04, Color("#121214"))
	b.line(cx, top + H * 0.25, cx, top + H * 0.48, H * 0.2, shirt)
	b.line(cx - H * 0.05, top + H * 0.225, cx + H * 0.05, top + H * 0.225, H * 0.1, shirt)
	b.line(cx + H * 0.05, top + H * 0.26, cx + H * 0.06, top + H * 0.5, H * 0.05, Color(0, 0, 0, 0.16))
	var sleeve := shirt if r.f() < 0.55 else skin
	for s: float in [-1.0, 1.0]:
		var up := r.f() < 0.4
		var hx := cx + s * H * (0.2 if up else 0.15)
		var hy := top + H * (0.03 if up else 0.5)
		var ex := cx + s * H * (0.19 if up else 0.15)
		var ey := top + H * (0.2 if up else 0.36)
		b.line(cx + s * H * 0.1, top + H * 0.22, ex, ey, H * 0.052, sleeve)
		b.line(ex, ey, hx, hy, H * 0.045, sleeve)
		b.disc(hx, hy, H * 0.03, H * 0.03, 0, skin)
		if up and r.f() < 0.45:
			b.line(hx, hy, hx + s * H * 0.03, hy + H * 0.16, 2.0, Color("#d8d8d8"))
			b.rect(hx - H * 0.02, hy, s * H * 0.12, H * 0.08, Brush.hsl(r.f() * 360.0, 80, 50))
	b.line(cx, top + H * 0.13, cx, top + H * 0.18, H * 0.05, skin.darkened(0.15))
	b.disc(cx, top + H * 0.085, H * 0.056, H * 0.07, 0, skin)
	var hair := Brush.hsl(r.f() * 360.0, 60, 42) if r.f() < 0.35 else Color(r.pick(["#1b1410", "#3a2a1c", "#111111", "#6b5a48", "#c9b79a"]))
	b.disc(cx, top + H * 0.055, H * 0.062, H * 0.045, 0, hair)


static func prints(size: int) -> CanvasItem:
	var e := Easel.new()
	var f := _font()
	var crowd := Brush.new()
	var r := Rng.new(4109)
	for i in 16: person(crowd, i * 128.0, r)
	var shop := Brush.new()
	for i in 6:                # shop fronts: frame, lit window with stock on the shelves, door
		var x := i * 341.0
		var y := 1696.0
		shop.rect(x, y, 341, 352, Color("#15161a"))
		var warm := i % 2 == 0
		var a := Color("#ffd9a0") if warm else Color("#bfe6ff")
		shop.rect(x + 14, y + 86, 210, 228, a.darkened(0.45))
		shop.glow(x + 120, y + 120, 170, Color(a, 0.75))
		for k in 3:
			var sy := y + 160.0 + k * 52.0
			shop.rect(x + 14, sy + 30, 210, 4, Color(0, 0, 0, 0.55))
			var px := x + 20.0
			while px < x + 214.0:
				var w := 6.0 + r.f() * 16.0
				var h := 12.0 + r.f() * 26.0
				shop.rect(px, sy + 30 - h, minf(w, x + 220 - px), h, Brush.hsl(r.f() * 360.0, 45, 18 + r.f() * 30, 0.8))
				px += w + 3.0 + r.f() * 6.0
		shop.rect(x + 246, y + 96, 78, 250, a.darkened(0.6))
		shop.rect(x + 254, y + 106, 62, 150, a.darkened(0.2))
		shop.disc(x + 262, y + 280, 5, 5, 0, Color("#d8c890"))
		for z: Array in [[x + 14, 3, 230], [x + 118, 3, 230], [x + 222, 3, 230]]: shop.rect(z[0], y + 84, z[1], z[2], Color("#0a0a0c"))
		shop.rect(x, y + 318, 341, 34, Color("#1d1e22"))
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
		c.draw_rect(Rect2(1536, 1088, 512, 224), Color("#1a3f9c"))
		c.draw_rect(Rect2(1536, 1168, 512, 64), Color("#ffd400"))
		_text(c, f, "POLICE LINE", 1792, 1206, 62, K, 480)
		for i in 12:           # neon
			var x := i % 6 * 341.0
			var y := 1312.0 + i / 6 * 192.0
			var col := Color(NEON_COLS[i % 6])
			c.draw_rect(Rect2(x, y, 341, 192), Color("#08080b"))
			for g in 5: c.draw_rect(Rect2(x + 16, y + 16, 309, 160), Color(col, 0.1), false, 26.0 - g * 5.0)
			c.draw_rect(Rect2(x + 16, y + 16, 309, 160), col, false, 6)
			_text(c, f, NEON_WORDS[i], x + 170, y + 100, 128, col, 276, 0.2)
			_text(c, f, NEON_WORDS[i], x + 169, y + 99, 128, Color(1, 1, 1, 0.55), 276, 0.2)
		for i in 6:            # shop fascias, over the shop fronts below
			var x := i * 341.0
			c.draw_rect(Rect2(x + 6, 1704, 329, 66), Color("#0a0a0c"))
			_text(c, f, SHOPS[i][0], x + 170, 1742, 84, Color(SHOPS[i][1]), 300)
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
