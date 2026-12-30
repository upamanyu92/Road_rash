# mulberry32: the small seeded generator every track, texture and prop is built from.
class_name Rng
extends RefCounted

var a: int


func _init(seed_: int) -> void:
	a = seed_ & 0xffffffff


# Next number in [0, 1).
func f() -> float:
	a = (a + 0x6d2b79f5) & 0xffffffff
	var t := ((a ^ (a >> 15)) * (1 | a)) & 0xffffffff
	t = (((t + ((t ^ (t >> 7)) * (61 | t))) & 0xffffffff) ^ t) & 0xffffffff
	return float(t ^ (t >> 14)) / 4294967296.0


func rng(lo: float, hi: float) -> float:
	return lo + (hi - lo) * f()


func i(n: int) -> int:
	return int(f() * n)


func pick(list: Array) -> Variant:
	return list[int(f() * list.size())]
