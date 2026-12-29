# Classic 2D gradient noise with a seeded permutation table.
class_name Noise2
extends RefCounted

var p := PackedByteArray()


func _init(seed_: int) -> void:
	var r := Rng.new(seed_)
	var perm := PackedByteArray()
	perm.resize(256)
	for i in 256:
		perm[i] = i
	for i in range(255, 0, -1):
		var j := int(r.f() * (i + 1))
		var t := perm[i]
		perm[i] = perm[j]
		perm[j] = t
	p.resize(512)
	for i in 512:
		p[i] = perm[i & 255]


func n2(x: float, y: float) -> float:
	var fx := floorf(x)
	var fy := floorf(y)
	var xi := int(fx) & 255
	var yi := int(fy) & 255
	x -= fx
	y -= fy
	var u := x * x * x * (x * (x * 6.0 - 15.0) + 10.0)
	var v := y * y * y * (y * (y * 6.0 - 15.0) + 10.0)
	var a := p[xi] + yi
	var b := p[xi + 1] + yi
	var x1 := x - 1.0
	var y1 := y - 1.0
	var g0 := _g(p[a], x, y)
	var g1 := _g(p[b], x1, y)
	var g2 := _g(p[a + 1], x, y1)
	var g3 := _g(p[b + 1], x1, y1)
	var l0 := g0 + (g1 - g0) * u
	return l0 + ((g2 + (g3 - g2) * u) - l0) * v


static func _g(h: int, x: float, y: float) -> float:
	match h & 7:
		0: return x + y
		1: return x - y
		2: return -x + y
		3: return -x - y
		4: return x
		5: return -x
		6: return y
	return -y


func fbm(x: float, y: float, oct := 4, lac := 2.0, gain := 0.5) -> float:
	var a := 1.0
	var f := 1.0
	var s := 0.0
	var n := 0.0
	for i in oct:
		s += a * n2(x * f, y * f)
		n += a
		a *= gain
		f *= lac
	return s / n
