# Three "phones" in one process: a host and two clients race over a slow in-memory link. Checks that they agree on the roster,
# the start, each other's positions, blows and credits, and that leaving and closing are handled.
extends SceneTree


class Phone:
	extends RefCounted
	var race: Race
	var save := SaveGame.new("")
	var sel_bike := 0
	var sel_track := 0
	var s: Session
	var said: Array[String] = []
	var ended := ""
	var go_at := -1.0
	var inp := Controls.new()
	var ev := Ev.new()

	func mp_lobby() -> void: pass
	func say(t: String, _k: String) -> void: said.append(t)
	func mp_ended(t: String) -> void: ended = t

	func mp_load(cfg: Dictionary, done: Callable) -> void:
		var mp := {"roster": cfg.roster, "myId": cfg.myId, "host": cfg.host, "live": false, "t0": 0.0, "level": cfg.level}
		race = Race.new(Cfg.make_level(cfg.level), save, sel_bike, ev, Rng.new(1), mp)
		race.net = s
		done.call()

	func mp_go(t0: float) -> void:
		race.mp.t0 = t0
		race.mp.live = true
		race.start()

	func frame(dt: float) -> void:
		s.update()
		if race != null and race.mp.live:
			race.real_step(dt, Bench.ride(race, race.player, inp))


class Ev:
	extends RaceEvents
	var hits := 0
	var msgs: Array[String] = []
	func hit(_a: Biker, _b: Biker, _d: float, _h: Hit) -> void: hits += 1
	func message(t: String, _k := "info") -> void: msgs.append(t)


func _init() -> void: _run.call_deferred()


func _run() -> void:
	var bad := []
	var check := func(ok: bool, what: String) -> void:
		print("ok   " if ok else "FAIL ", what)
		if not ok: bad.append(what)
	var ph: Array[Phone] = []
	for i in 3:
		var p := Phone.new()
		p.save.name = ["HOST", "ANA", "BO"][i]
		p.sel_bike = i
		p.sel_track = 2 if i == 0 else 0
		ph.append(p)
		p.s = Session.new(p, Link.Loop.new(), "host" if i == 0 else "client")
		(p.s.link as Link.Loop).delay = 0.03
	var spin := func(sec: float) -> void:
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < sec * 1000.0:
			for p in ph: if not p.s.closed: p.frame(1.0 / 60.0)
			OS.delay_msec(14)
	spin.call(1.2)
	check.call(ph[0].s.players.size() == 3 and ph[1].s.players.size() == 3 and ph[1].s.my_id == 1 and ph[2].s.my_id == 2, "lobby: everyone sees three riders, ids handed out")
	check.call(ph[1].s.level == 2, "lobby: clients follow the host's level")
	var err := absf(ph[1].s.time() - ph[0].s.time())
	check.call(err < 0.02, "clock: client within 20 ms of the host over a 60 ms round trip (%.1f ms)" % (err * 1000.0))
	ph[0].s.start()
	spin.call(1.5)
	check.call(ph.all(func(p: Phone) -> bool: return p.race != null and p.race.mp.live), "start: all three are racing")
	check.call(ph[0].race.bikers.size() == 10 and str(ph[0].race.bikers.map(func(b: Biker) -> int: return b.id).filter(func(i: int) -> bool: return i > 3)) == str(ph[2].race.bikers.map(func(b: Biker) -> int: return b.id).filter(func(i: int) -> bool: return i > 3)), "roster: same ten riders everywhere")
	spin.call(8.0)
	check.call(ph.all(func(p: Phone) -> bool: return p.race.phase == Race.Ph.RACE), "lights: everybody got a green")
	var worst := 0.0
	for p in ph:
		for q in ph:
			if p == q: continue
			var b: Biker = p.race.by_id[q.s.my_id]
			worst = maxf(worst, absf(b.s - q.race.player.s))
	check.call(worst < 6.0, "positions: remote riders shown within 6 m of where they are at %.0f km/h (%.1f m)" % [ph[0].race.player.v * 3.6, worst])
	var aiw := 0.0
	for id in range(4, 11): if ph[0].race.by_id.has(id): aiw = maxf(aiw, absf(ph[0].race.by_id[id].s - ph[1].race.by_id[id].s))
	check.call(aiw < 6.0, "AI riders: host and client within 6 m (%.1f m)" % aiw)
	var cars := 0.0
	for i in ph[0].race.traffic.cars.size():
		var a := ph[0].race.traffic.cars[i]
		var b := ph[2].race.traffic.cars[i]
		if a.active and b.active and a.slot == b.slot: cars = maxf(cars, absf(a.s - b.s))
	check.call(cars < 1.5, "traffic: same cars in the same places without sending them (%.2f m)" % cars)
	# client 1 knocks client 2 off: the blow has to travel through the host
	var v := ph[2].race.player
	v.health = 5.0
	v.inv = 0.0
	var h := Hit.new()
	h.dmg = 40.0
	h.weapon = "bat"
	h.push = 3.0
	var before: int = ph[1].race.stats.takedowns
	ph[1].race.strike(ph[1].race.player, ph[1].race.by_id[2], h)
	spin.call(0.6)
	check.call(v.state != Biker.St.RIDE, "blow: client 1's bat unseats client 2, by way of the host")
	check.call(ph[1].race.stats.takedowns == before + 1, "credit: client 1 is paid for it")
	ph[2].s.close()
	spin.call(0.6)
	check.call(ph[0].race.by_id[2].out and ph[0].said.size() == 1, "leaving: the others are told and race on")
	ph[0].s.close()
	spin.call(0.5)
	check.call(ph[1].ended != "", "host gone: client goes back to the garage (\"%s\")" % ph[1].ended)
	print("%d problems" % bad.size())
	quit(1 if bad.size() else 0)
