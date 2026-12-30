# Civilian traffic: same-direction cars in the right lane, oncoming in the left.
# Every car sits in a numbered slot on a conveyor, so its position is a pure function of the route seed and the race
# clock. Two phones that agree on the clock therefore see the same cars without sending any of them over the link.
class_name Traffic
extends RefCounted

const AHEAD := 1500.0
const BEHIND := 150.0
# half length, half width
const KINDS := ["sedan", "hatch", "suv", "pickup", "van", "truck"]
const SIZE := {"sedan": [2.3, 0.92], "hatch": [2.0, 0.9], "suv": [2.35, 0.99], "pickup": [2.55, 0.98], "van": [2.35, 0.98], "truck": [4.2, 1.25]}


class Car:
	var kind := 0
	var color := 0
	var active := false
	var s := 0.0
	var x := 0.0
	var v := 0.0
	var dir := 1
	var half_l := 2.0
	var half_w := 0.9
	var missed := false
	var virtual := false
	var slot := -999999
	var wob := 0.0
	var seen := 0


class Lane:
	var dir := 1
	var pool: Array[Car] = []
	var n := 0
	var gap := 0.0
	var v := 0.0
	var amp := 0.0


var race: Race
var cars: Array[Car] = []
var lanes: Array[Lane] = []
var t := 0.0
var sd := 0
var frame := 0
var _virt: Array[Car] = []
var _out := Car.new()


func _init(r: Race) -> void:
	race = r
	sd = int(r.def.seed) % 997
	var d: Dictionary = r.def.traffic
	var rnd := Rng.new(int(r.def.seed) + 77)
	for dir: int in [1, -1]:
		var l := Lane.new()
		l.dir = dir
		l.n = int(d.same if dir > 0 else d.onc) + 1
		for i in l.n:
			var c := Car.new()
			c.kind = 5 if rnd.f() < 0.13 else rnd.i(5)
			c.color = rnd.i(10)
			c.half_l = SIZE[KINDS[c.kind]][0]
			c.half_w = SIZE[KINDS[c.kind]][1]
			c.dir = dir
			c.wob = rnd.f() * 9.0
			l.pool.append(c)
			cars.append(c)
		l.gap = (AHEAD + BEHIND) / (l.n - 1)
		l.v = (d.speed[0] + d.speed[1]) / 2.0
		l.amp = minf(14.0, (d.speed[1] - d.speed[0]) * 1.6)
		lanes.append(l)


func reset() -> void:
	t = 0.0
	for c in cars:
		c.active = false
		c.slot = -999999
		c.missed = false


static func _hash(k: int, q: int) -> float:
	var h := sin(k * 127.1 + q * 311.7) * 43758.5453
	return h - floorf(h)


# Position and speed of slot k in a lane at the current clock. False if that car is not on the road.
func _slot(l: Lane, k: int, o: Car) -> bool:
	var q := sd + (0 if l.dir > 0 else 50)
	var j := _hash(k, q) * l.gap * 0.5
	var w := 0.14 + _hash(k, q + 7) * 0.16
	var ph := _hash(k, q + 13) * 6.283
	var s0 := k * l.gap + j
	if l.dir > 0 and s0 < 230.0: return false             # nobody pulls out behind the grid
	var s := s0 + l.dir * l.v * t + l.amp * sin(t * w + ph)
	if s < 30.0 or s > race.track.length - 70.0: return false
	o.s = s
	o.v = l.dir * l.v + l.amp * w * cos(t * w + ph)
	return true


# Cars a rider has to worry about. Near the player these are the visible pool cars; elsewhere (AI running far from
# the local player) they are worked out from the slots.
func near(b: Biker) -> Array[Car]:
	if absf(b.s - race.player.s) < 110.0: return cars
	var n := 0
	for l in lanes:
		var base := b.s - l.dir * l.v * t
		var k0 := int(floorf((base - 120.0) / l.gap)) - 1
		var k1 := int(ceilf((base + 120.0) / l.gap))
		for k in range(k0, k1 + 1):
			if n >= _virt.size():
				var nc := Car.new()
				nc.missed = true
				nc.virtual = true
				_virt.append(nc)
			var c := _virt[n]
			if not _slot(l, k, c) or absf(c.s - b.s) > 110.0: continue
			var p := l.pool[posmod(k, l.n)]
			c.dir = l.dir
			c.x = l.dir * 2.75
			c.half_l = p.half_l
			c.half_w = p.half_w
			c.active = true
			n += 1
	for i in range(n, _virt.size()): _virt[i].active = false
	return _virt


func update(dt: float, clock := -1.0) -> void:
	var ps := race.player.s
	t = t + dt if clock < 0.0 else clock
	frame += 1
	for l in lanes:
		var base := ps - l.dir * l.v * t
		var k0 := int(floorf((base - BEHIND - l.amp) / l.gap)) - 1
		var k1 := int(ceilf((base + AHEAD + l.amp) / l.gap))
		for k in range(k0, k1 + 1):
			var c := l.pool[posmod(k, l.n)]
			if c.seen == frame: continue
			if not _slot(l, k, _out) or _out.s < ps - BEHIND or _out.s > ps + AHEAD: continue
			if c.slot != k:
				c.slot = k
				c.missed = false
			c.seen = frame
			c.s = _out.s
			c.v = _out.v
			c.x = l.dir * 2.75
			c.active = true
	for c in cars:
		if c.seen != frame: c.active = false
