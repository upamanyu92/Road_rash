# Turns what happens in the race into sound, sparks, camera shake, haptics and messages.
class_name RaceFx
extends RaceEvents

var m: Main


func _init(main: Main) -> void: m = main


func _pos(b: Biker) -> Vector3:
	var g := m.rig(b)
	return g.root.origin if g != null else Vector3.ZERO


func _run(b: Biker) -> Vector3:                       # velocity in the world
	m.race.track.sample(b.s, _t)
	return _t.fwd() * b.v


var _t := TrackSample.new()


func message(text: String, kind := "info") -> void: m.hud.message(text, kind)


func lights(n: int) -> void:
	m.hud.lights(n)
	m.start_lights(maxi(0, n))
	if n > 0:
		m.sound.shot("beep0")
		m.pad.buzz(20, 0.35)


func go() -> void:
	m.hud.countdown("GO!")
	m.sound.shot("beep1")
	m.pad.buzz(60, 0.8)


func weapon_changed(b: Biker) -> void:
	if b.is_player and m.touch != null: m.touch.set_weapon(b.weapon != "")


func swing(b: Biker) -> void:
	if not m.race.near(b): return
	m.sound.shot("whoosh", 0.7, 0.9 + randf() * 0.2)
	if b.weapon == "chain" and b.atk != null and not b.atk.kick: m.sound.shot("chain", 0.5)


func hit(by: Biker, victim: Biker, dmg: float, h: Hit) -> void:
	var p := (_pos(by) + _pos(victim)) * 0.5 + Vector3(0, 1.15, 0)
	var blade := h.weapon == "machete" or h.weapon == "katana"
	m.puffs.flash(p, 2.0 if h.weapon else 1.1)
	m.puffs.sparks(p, _run(victim) * 0.7 + Vector3(0, 1, 0), 12 if h.weapon else 3, 8.0 if blade else 5.0)
	if m.race.near(victim):
		if blade: m.sound.shot("slash")
		elif h.weapon == "chain": m.sound.shot("chain")
		m.sound.shot("punch1" if dmg > 12.0 else "punch0", 0.5 if blade else 1.0)
	if victim.is_player:
		m.hurt = minf(1.6, 0.35 + dmg / 40.0)
		m.shake(0.3 + dmg / 60.0)
		m.pad.buzz(int(clampf(40.0 + dmg * 2.0, 40, 160)), clampf(0.45 + dmg / 60.0, 0.4, 1.0))
	if by.is_player:
		m.shake(0.35 if h.weapon else 0.18)
		m.pad.buzz(35 if h.weapon else 22, 0.7 if h.weapon else 0.45)


func crash(b: Biker, _cause: String) -> void:
	if m.race.near(b):
		var p := _pos(b)
		m.sound.shot("crash", 1.0 if b.is_player else 0.6, 0.92 + randf() * 0.16)
		m.puffs.sparks(p + Vector3(0, 0.5, 0), _run(b) * 0.5 + Vector3(0, 3, 0), 26, 9.0)
		m.puffs.debris(p)
	if b.is_player:
		m.shake(1.3)
		m.pad.buzz(260, 1.0)


func land(b: Biker, impact: float, air_t: float) -> void:
	m.shake(clampf(impact * 0.05, 0.1, 0.9))
	if air_t > 0.2:
		m.sound.shot("thud", 0.8)
		m.pad.buzz(int(clampf(20.0 + impact * 6.0, 20, 90)), clampf(impact * 0.08, 0.3, 0.9))
		for i in 5: m.puffs.dust_puff(_pos(b), _run(b) * 0.2, 0.6)


func scraping(b: Biker, side: int, _dt: float) -> void:
	if m.race.near(b) and randf() < 0.6:
		m.race.track.sample(b.s, _t)
		m.puffs.sparks(_pos(b) + _t.right() * (side * 0.4) + Vector3(0, 0.6, 0), _t.fwd() * b.v * 0.5 + Vector3(0, 1, 0), 3, 4.0)
	if b.is_player:
		m.shake(0.3)
		if randf() < 0.3: m.pad.buzz(15, 0.4)


func slide(b: Biker, _dt: float) -> void:
	if not m.race.near(b) or randf() > 0.7: return
	m.puffs.sparks(_pos(b) + Vector3(0, 0.15, 0), _run(b) * 0.6 + Vector3(0, 1.5, 0), 2, 3.0)


func body_hit(b: Biker) -> void:
	if not m.race.near(b): return
	m.sound.shot("thud", 0.7)
	var g := m.rig(b)
	if g != null: m.puffs.dust_puff(g.rider * Vector3(0, 0.9, 0), Vector3.ZERO, 0.5)


func car_scrape(b: Biker, c: Traffic.Car) -> void:
	if m.race.near(b):
		var q := m.cast.car_xf(c).origin
		m.puffs.sparks((q + _pos(b)) * 0.5 + Vector3(0, 0.7, 0), _run(b) * 0.6 + Vector3(0, 1, 0), 3, 5.0)
	if b.is_player: m.shake(0.3)


func rear_end(_b: Biker) -> void:
	m.shake(0.6)
	m.sound.shot("thud")
	m.pad.buzz(70, 0.8)


func horn() -> void: m.sound.shot("horn", 0.7)


func near_miss(_c: Traffic.Car) -> void:
	m.sound.shot("pass", 0.8)
	m.shake(0.25)
	m.pad.buzz(18, 0.3)


func nitro_started(b: Biker) -> void:
	if b.is_player:
		m.sound.shot("nitro", 0.7)
		m.pad.buzz(90, 0.5)


func cash() -> void: m.sound.shot("cash", 0.6)


func ending(kind: String, pos: int) -> void:
	m.sound.shot("win" if kind == "finish" and pos <= 3 else "lose")
	m.orbit = 0.5


func results(r: Dictionary) -> void: m.show_results(r)
func shake(a: float) -> void: m.shake(a)
