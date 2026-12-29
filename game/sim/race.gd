# The race itself: grid, rules, collisions, police, scoring and money. No nodes and no rendering in here.
class_name Race
extends RefCounted

enum Ph { MENU, COUNTDOWN, RACE, ENDING, RESULTS }

# leathers for the people in a multiplayer race, by seat
const SEATS := [
	{"jacket": "#e6e6e8", "helmet": "#f2f2f2", "number": 7}, {"jacket": "#ffd23a", "helmet": "#1a1a1c", "number": 21},
	{"jacket": "#39c6ff", "helmet": "#f2f2f2", "number": 44}, {"jacket": "#ff5fa2", "helmet": "#1a1a1c", "number": 99},
]

var def: Dictionary
var track: Track
var save: SaveGame
var perks: Dictionary
var sel_bike := 0
var ev: RaceEvents
var rnd: Rng
var net: Object = null            # Session, in multiplayer
var mp := {}                      # {roster, myId, host, live, t0, level}; empty in single player

var bikers: Array[Biker] = []
var player: Biker
var rivals: Array[Biker] = []
var cops: Array[Biker] = []
var humans: Array[Biker] = []
var by_id := {}
var traffic: Traffic
var wall_l := 1e9
var wall_r := 1e9
var obstacles := {}               # 30 m bucket -> [(s, x, radius)]
var zones: Array[Vector2] = []    # stretches lined with barriers and spectators

var phase := Ph.MENU
var paused := false
var time := 0.0
var cd := 0.0
var cd_shown := -1
var finish_order: Array[Biker] = []
var cop_dist := -1.0
var race_clock := 0.0
var race_t := 0.0
var sector := 0
var sector_t0 := 0.0
var splits: Array[float] = []
var race_cash := 0.0
var bonus_cash := 0.0
var air_bonus := 0.0
var cop_idx := 0
var bust_t := 0.0
var end_kind := ""
var end_t := 0.0
var killer: Biker = null
var stats := {"takedowns": 0, "cops": 0, "near": 0, "crashes": 0}
var slowmo := 0.0
var hit_stop := 0.0


func _init(d: Dictionary, save_: SaveGame, bike: int, events: RaceEvents, rnd_: Rng, mp_ := {}, track_: Track = null) -> void:
	def = d
	save = save_
	sel_bike = bike
	ev = events
	rnd = rnd_
	mp = mp_
	perks = Cfg.perks_for(save.cleared)
	track = track_ if track_ != null else Track.new(d)
	if def.city:
		wall_l = Track.RH
		wall_r = Track.RH
	if def.guard == "L": wall_l = Track.RH + 1.35
	if def.guard == "R": wall_r = Track.RH + 1.35
	var fin := track.finish
	zones = [Vector2(Track.START_S - 40.0, Track.START_S + 250.0), Vector2(fin - 260.0, fin + 80.0), Vector2(fin * 0.38 - 90.0, fin * 0.38 + 90.0), Vector2(fin * 0.69 - 90.0, fin * 0.69 + 90.0)]
	_riders()
	traffic = Traffic.new(self)
	grid_reset()


func _ai(r: Dictionary, k: int, id: int, remote: bool) -> Biker:
	var w = Cfg.rival_weapon(def, k)
	return Biker.new(self, {"name": r.name, "number": r.number, "color": r.color, "jacket": r.color, "helmet": r.helmet, "build": r.build, "skin": r.skin, "id": id, "remote": remote,
		"aggr": minf(1.25, r.aggr * def.rivalAggr), "weapon": w if w != null else "", "health": def.rivalHealth,
		"vmax": lerpf(def.rivals[0], def.rivals[1], (r.skill - 0.88) / 0.12), "accel": 10.5 + (r.skill - 0.88) * 30.0 + def.rivalAccel})


func _riders() -> void:
	var b: Dictionary = Cfg.BIKES[sel_bike]
	var me := {"isPlayer": true, "name": "YOU", "number": 7, "color": b.color, "jacket": "#e6e6e8", "helmet": "#f2f2f2", "skin": "#c99672", "vmax": b.vmax, "accel": b.accel,
		"handling": b.handling, "health": 100.0 + perks.hp, "armor": perks.armor, "nitroCap": perks.nitro, "id": 0}
	if not mp.is_empty():
		# same roster on every phone: people first, then AI to fill the grid
		for r: Dictionary in mp.roster:
			var q: Biker
			var rid := int(r.id)
			if rid == int(mp.myId):
				me.merge(SEATS[rid], true)
				me.merge({"id": rid, "name": r.name}, true)
				q = Biker.new(self, me)
				player = q
			elif r.human:
				var k: Dictionary = Cfg.BIKES[clampi(int(r.bike), 0, Cfg.BIKES.size() - 1)]
				var desc := {"human": true, "remote": true, "id": rid, "name": r.name, "color": k.color, "vmax": k.vmax, "accel": 1.0, "skin": r.skin}
				desc.merge(SEATS[rid], true)
				q = Biker.new(self, desc)
			else: q = _ai(Cfg.RIVALS[int(r.rival)], int(r.rival), rid, not mp.host)
			if q != player: rivals.append(q)
			by_id[rid] = q
	else:
		player = Biker.new(self, me)
		for k in Cfg.RIVALS.size(): rivals.append(_ai(Cfg.RIVALS[k], k, k + 1, false))
		for k in int(def.cops):
			cops.append(Biker.new(self, {"isCop": true, "name": "Officer", "color": "#f4f4f4", "jacket": "#16244c", "helmet": "#f4f4f4", "skin": "#c99672", "vmax": 70.0, "accel": 20.0,
				"aggr": 1.0, "weapon": "baton", "health": 130.0, "id": 20 + k}))
	bikers = [player]
	bikers.append_array(rivals)
	bikers.append_array(cops)
	humans = bikers.filter(func(q: Biker) -> bool: return q.human)


func grid_reset() -> void:
	# fastest AI at the front, people at the back; every phone sorts the same way
	var order: Array[Biker] = [player]
	order.append_array(rivals)
	order.sort_custom(func(a: Biker, b: Biker) -> bool:
		if a.human != b.human: return b.human
		if a.human: return a.id < b.id
		return a.vmax > b.vmax if a.vmax != b.vmax else a.id < b.id)
	var first := 10 - order.size()
	for k in order.size():
		var idx := first + k
		var r := order[k]
		r.reset(Track.START_S + (9 - idx) * 4.6, 1.9 if idx % 2 else -1.9)
		if r != player: r.set_weapon(r.o.get("weapon", ""))
	player.set_weapon(save.weapon if save.weapon != "" and save.weapons.get(save.weapon, false) else "")
	apply_bike(sel_bike)
	for c in cops:
		c.reset(0.0, 0.0)
		c.out = true
	traffic.reset()
	finish_order.clear()
	cop_dist = -1.0
	race_clock = 0.0
	sector = 0
	sector_t0 = 0.0
	splits.clear()
	race_t = 0.0
	race_cash = 0.0
	cop_idx = 0
	bust_t = 0.0
	end_kind = ""
	air_bonus = 0.0
	stats = {"takedowns": 0, "cops": 0, "near": 0, "crashes": 0}
	slowmo = 0.0
	hit_stop = 0.0
	killer = null


func apply_bike(i: int) -> void:
	sel_bike = i
	var b: Dictionary = Cfg.BIKES[i]
	player.vmax = b.vmax
	player.accel = b.accel
	player.handling = b.handling * (1.0 + perks.grip)
	player.o.color = b.color
	player.max_health = 100.0 + perks.hp
	player.health = player.max_health
	player.armor = perks.armor
	player.nitro_cap = 1.0 + perks.nitro


# ------------------------------------------------------------- questions
# Synchronised clock in seconds: the host's clock in multiplayer, the local one otherwise.
func clock() -> float:
	return net.time() if net != null else Time.get_ticks_usec() / 1e6


# True while riders are being simulated (in multiplayer the world keeps running after you finish).
func racing() -> bool:
	return phase == Ph.RACE or mp.get("live", false)


# Who an AI rider should measure itself against: the nearest person still racing.
func target_for(b: Biker) -> Biker:
	if mp.is_empty(): return player
	var best := player
	var bd := 1e9
	for h in humans:
		if h.out or h.dead or h.finished: continue
		var d := absf(h.s - b.s)
		if d < bd:
			bd = d
			best = h
	return best


func in_zone(s: float) -> bool:
	for z in zones:
		if s >= z.x and s < z.y: return true
	return false


# Running order: finishers by time, then everyone still riding by distance, then riders who are out.
func standings() -> Array[Biker]:
	var list: Array[Biker] = [player]
	list.append_array(rivals)
	var idx := {}
	for i in list.size(): idx[list[i]] = i
	list.sort_custom(func(a: Biker, b: Biker) -> bool:
		var ka := 0 if a.finished else 2 if a.dead or a.out else 1
		var kb := 0 if b.finished else 2 if b.dead or b.out else 1
		if ka != kb: return ka < kb
		var d := a.finish_t - b.finish_t if a.finished else b.s - a.s
		return d < 0.0 if d != 0.0 else idx[a] < idx[b])
	return list


# The player's place, without sorting: called every frame for the HUD.
func rank() -> int:
	var p := player
	var kp := 0 if p.finished else 2 if p.dead or p.out else 1
	var r := 1
	for b in rivals:
		var kb := 0 if b.finished else 2 if b.dead or b.out else 1
		if kb < kp or (kb == kp and ((b.finish_t < p.finish_t) if p.finished else (b.s > p.s))): r += 1
	return r


func near(b: Biker) -> bool:
	return absf(b.s - player.s) < 130.0


# Who is directly ahead and behind, and by how many seconds.
func intervals() -> Array:
	var list := standings()
	var i := list.find(player)
	var v := maxf(player.v, 28.0)
	var row := func(k: int) -> Dictionary:
		if k < 0 or k >= list.size(): return {}
		var b := list[k]
		return {"pos": k + 1, "name": b.name.to_upper(), "gap": NAN if b.finished or player.finished or b.dead or b.out else (b.s - player.s) / v}
	return [row.call(i - 1), i + 1, row.call(i + 1)]


# ------------------------------------------------------------------ race
func start() -> void:
	grid_reset()
	phase = Ph.COUNTDOWN
	cd = 4.0
	cd_shown = -1
	paused = false


func bonus(n: float, text: String, kind := "good") -> void:
	race_cash += n
	bonus_cash += n
	ev.message("%s +$%d" % [text, U.jround(n)], kind)
	ev.cash()


# Attacks pick their own side: whoever is closest beside you gets it.
func player_attack(kick: bool, steer := 0.0) -> void:
	var p := player
	if phase != Ph.RACE or paused or p.state != Biker.St.RIDE or p.finished: return
	var side := 0
	var bd := 1e9
	for q in bikers:
		if q == p or q.out or q.state != Biker.St.RIDE: continue
		var ds := absf(q.s - p.s)
		var dx := q.x - p.x
		if ds < 3.0 and absf(dx) < 3.2 and ds + absf(dx) < bd:
			bd = ds + absf(dx)
			side = 1 if dx >= 0.0 else -1
	if side == 0: side = -1 if steer < -0.2 else 1
	p.attack(kick, side)


# One rider lands a blow on another. A bare-handed punch on an armed rider can take the weapon.
func strike(by: Biker, victim: Biker, h: Hit) -> void:
	var snatch := ""
	if not h.kick and h.weapon == "" and by.weapon == "" and victim.weapon != "" and rnd.f() < (0.42 if by.is_player else 0.14): snatch = victim.weapon
	if victim.remote:                       # their own phone decides what the blow does to them
		if net != null: net.send_hit(by.id, victim.id, h, snatch)
		on_hit(by, victim, h.dmg, h)
	else: victim.take_hit(h, by)
	if snatch: _snatched(by, victim, snatch)


func _snatched(by: Biker, victim: Biker, w: String) -> void:
	if victim.weapon == w: victim.set_weapon("")
	by.set_weapon(w)
	var nm: String = Cfg.WEAPONS[w].name.to_upper()
	if by.is_player: ev.message("GRABBED THE " + nm, "info")
	elif victim.is_player: ev.message(by.name.to_upper() + " TOOK YOUR " + nm, "bad")


# A blow from another phone aimed at a rider this phone owns.
func mp_hit(from_id: int, to_id: int, h: Hit, snatch: String) -> void:
	var by: Biker = by_id.get(from_id)
	var v: Biker = by_id.get(to_id)
	if by == null or v == null or v.remote or v.state != Biker.St.RIDE or v.inv > 0.0 or v.out: return
	v.take_hit(h, by)
	if snatch and v.weapon == snatch:
		v.set_weapon("")
		if v.is_player: ev.message(by.name.to_upper() + " TOOK YOUR " + Cfg.WEAPONS[snatch].name.to_upper(), "bad")


func mp_credit(victim_id: int, was_killed: bool) -> void:
	var v: Biker = by_id.get(victim_id)
	if v == null or phase != Ph.RACE: return
	stats.takedowns += 1
	bonus(500.0 if was_killed else 150.0, v.name.to_upper() + (" IS OUT!" if was_killed else " DOWN!"))


func on_hit(by: Biker, victim: Biker, dmg: float, h: Hit) -> void:
	victim.last_hit_by = by
	victim.last_hit_t = time
	if by.is_player and mp.is_empty(): hit_stop = 0.07 if h.weapon else 0.04
	ev.hit(by, victim, dmg, h)


func on_crash(b: Biker, cause: String, by: Biker) -> void:
	var killed := cause == "dead"
	ev.crash(b, cause)
	if b.remote: return                       # the phone that owns this rider hands out the credit
	var who := by if by != null else b.last_hit_by if b.last_hit_by != null and time - b.last_hit_t < 3.0 else null
	if who != null and who.remote and who.human and net != null: net.send_credit(who.id, b.id, killed)
	if b.is_player:
		if mp.is_empty(): slowmo = 0.7
		stats.crashes += 1
		b.dmg = minf(100.0, b.dmg + (6.0 if cause == "ko" or killed else 20.0 if cause == "car" else 13.0))
		if killed:
			killer = who
			end_race("wasted")
		elif cause != "wreck": ev.message("KNOCKED OFF!" if cause == "ko" else "WIPEOUT!", "bad")
		return
	if who != null and who.is_player and phase == Ph.RACE:
		if b.is_cop:
			stats.cops += 1
			bonus(400.0, "COP DOWN!")
		else:
			stats.takedowns += 1
			bonus(500.0 if killed else 150.0, b.name.to_upper() + (" IS OUT!" if killed else " DOWN!"))


func on_land(b: Biker, impact: float, air_t: float) -> void:
	if not b.is_player: return
	ev.land(b, impact, air_t)
	if air_t > 0.55 and phase == Ph.RACE:
		var n := U.jround(air_t * 10.0) * 10.0
		air_bonus += n
		bonus(n, "AIR TIME")


func on_scrape(b: Biker, side: int, dt: float) -> void:
	ev.scraping(b, side, dt)
	if b.is_player: b.dmg = minf(100.0, b.dmg + dt * 5.0)


func on_finish(b: Biker) -> void:
	if b.is_cop: return
	finish_order.append(b)
	b.finish_pos = finish_order.size()
	if not b.remote: b.finish_t = race_clock
	if b.is_player: end_race("finish")


func end_race(kind: String) -> void:
	if phase != Ph.RACE: return
	phase = Ph.ENDING
	end_kind = kind
	end_t = 3.0 if kind == "finish" else 2.4
	var pos := rank()
	if kind == "finish": ev.message("WINNER!" if pos == 1 else "%d%s PLACE" % [pos, U.ordinal(pos).to_upper()], "good")
	elif kind == "busted": ev.message("BUSTED!", "warn")
	elif kind == "wasted":
		ev.message("WASTED", "bad")
		end_t = 3.2
	else: ev.message("BIKE WRECKED", "bad")
	ev.ending(kind, pos)


# Pay out, unlock and build the results sheet.
func show_results() -> Dictionary:
	phase = Ph.RESULTS
	var pos := rank()
	var rows: Array = []
	var single := mp.is_empty()
	var total := 0.0
	var title := ""
	var sub := ""
	var good := true
	var perk := ""
	if end_kind == "finish":
		var prize := U.jround(Cfg.PRIZES[pos - 1] * def.prize * (1.0 + perks.prize) / 10.0) * 10.0
		total += prize
		title = "WINNER" if pos == 1 else "%d%s PLACE" % [pos, U.ordinal(pos).to_upper()]
		good = pos <= def.qualify
		sub = "%s · %s" % [def.name, U.clock(race_t)]
		rows.append(["Finishing prize", "$" + U.money(prize)])
		if single:
			var best = save.best.get(def.id)
			if best == null or pos < int(best): save.best[def.id] = pos
			var idx := int(def.level) - 1
			if pos <= def.qualify and idx == save.cleared:
				# first time through: the next level opens and its perk is yours
				save.cleared += 1
				perks = Cfg.perks_for(save.cleared)
				var k: Dictionary = Cfg.PERKS[idx]
				var bn: float = 500.0 * def.level + k.get("cash", 0)
				total += bn
				rows.append(["Level %d cleared" % def.level, "$" + U.money(bn)])
				perk = k.text + (" · Level %d unlocked" % (def.level + 1) if save.cleared < Cfg.TRACKS.size() else "")
			elif pos > def.qualify: sub += " · finish %s to clear" % ("1st" if def.qualify == 1 else "in the top %d" % def.qualify)
	elif end_kind == "busted":
		title = "BUSTED"
		sub = "The officer would like a word."
		good = false
		rows.append(["Fine", "−$500"])
		total -= 500.0
	elif end_kind == "wasted":
		var w := player.last_weapon_hit
		title = "WASTED"
		good = false
		rows.append(["Hospital bill", "−$800"])
		total -= 800.0
		sub = "%s and that %s ended your race." % [killer.name, Cfg.WEAPONS[w].name.to_lower() if w else "blade"] if killer != null else "Your race ends on the tarmac."
	else:
		title = "WRECKED"
		sub = "That bike is not going anywhere."
		good = false
		rows.append(["Repairs", "−$400"])
		total -= 400.0
	var extra := bonus_cash
	bonus_cash = 0.0
	var td: int = stats.takedowns + stats.cops
	var td_cash := extra - air_bonus
	if td and td_cash > 0.0:
		rows.append(["Takedowns × %d" % td, "$" + U.money(td_cash)])
		total += td_cash
	if stats.near:
		rows.append(["Near misses × %d" % stats.near, "$" + U.money(stats.near * 40.0)])
		total += stats.near * 40.0
	if air_bonus:
		rows.append(["Air time", "$" + U.money(air_bonus)])
		total += air_bonus
	save.cash = maxi(0, save.cash + U.jround(total))
	save.store()
	rows.append(["Race total", ("−$" if total < 0.0 else "$") + U.money(absf(total)), true])
	rows.append(["Wallet", "$" + U.money(save.cash)])
	var sec := ""
	for i in splits.size(): sec += ("  ·  " if i else "") + "S%d %.2f" % [i + 1, splits[i]]
	var next: bool = single and end_kind == "finish" and int(def.level) < Cfg.TRACKS.size() and int(def.level) <= save.cleared
	var r := {"title": title, "sub": sub, "rows": rows, "good": good, "cls": classification(), "sec": sec, "next": next, "perk": perk, "mp": not single, "host": mp.get("host", false), "total": total, "pos": pos}
	ev.results(r)
	return r


# Race classification for the results sheet: finishers by time, then everyone still on the road by distance.
func classification() -> Array:
	var order := standings()
	var lead := order[0].finish_t if order[0].finished else 0.0
	var out := []
	for i in order.size():
		var b := order[i]
		if i >= 5 and not b.is_player and (mp.is_empty() or not b.human): continue
		var t := "—"
		if b.finished: t = U.clock(b.finish_t, 2) if i == 0 else "+%.2f" % (b.finish_t - lead)
		elif b.dead or b.out: t = "OUT"
		elif b.is_player and end_kind != "finish": t = "DNF"
		out.append({"pos": i + 1, "name": b.name.to_upper(), "me": b.is_player, "time": t})
	return out


# Three timed sectors per route, compared against the best you have set.
func _sectors() -> void:
	var k := sector
	if k > 2 or player.s < track.finish * (k + 1) / 3.0: return
	var t := race_t - sector_t0
	sector_t0 = race_t
	sector += 1
	splits.append(t)
	var best: Array = save.sectors.get_or_add(def.id, [])
	var prev: float = best[k] if k < best.size() and best[k] != null else 0.0
	if prev == 0.0 or t < prev:
		while best.size() <= k: best.append(null)
		best[k] = snappedf(t, 0.001)
	if k < 2:
		var d := t - prev if prev else 0.0
		ev.message("S%d  %.2f" % [k + 1, t] + ("  %s%.2f" % ["−" if d < 0.0 else "+", absf(d)] if prev else ""), "good" if not prev or d < 0.0 else "info")


func _collide(dt: float) -> void:
	var bs := bikers
	for b in bs:
		if b.out or b.state != Biker.St.RIDE or b.remote: continue
		for c in traffic.near(b):
			if not c.active: continue
			var rel := b.v - c.v
			var ds := c.s - b.s
			if absf(ds) > c.half_l + 1.0 + absf(rel) * dt: continue
			var dx := b.x - c.x
			var ov := c.half_w + 0.36 - absf(dx)
			if ov <= 0.0:
				if b.is_player and not c.missed and absf(dx) < c.half_w + 1.35 and absf(rel) > 20.0 and phase == Ph.RACE:
					c.missed = true
					stats.near += 1
					race_cash += 40.0
					ev.message("NEAR MISS +$40", "info")
					ev.near_miss(c)
				continue
			if c.dir < 0 or absf(rel) > 13.0:
				b.crash("car", (1.0 if dx >= 0.0 else -1.0) * 3.5)
				if b.is_player: ev.horn()
			elif absf(dx) < c.half_w * 0.75 and ds > 0.0:
				var hard := b.v - c.v > 3.0
				b.v = maxf(0.0, c.v - 3.0)
				b.s = minf(b.s, c.s - c.half_l - 1.25)
				if b.is_player and hard:
					b.dmg = minf(100.0, b.dmg + 5.0)
					ev.rear_end(b)
			else:
				var sg := signf(dx) if dx != 0.0 else 1.0
				b.x += sg * ov
				b.push_vx += sg * 1.6
				b.v *= 0.985
				b.scrape = 1.0
				ev.car_scrape(b, c)
				if b.is_player: b.dmg = minf(100.0, b.dmg + 2.0)
	for i in bs.size():
		var a := bs[i]
		if a.out or a.state != Biker.St.RIDE: continue
		for j in range(i + 1, bs.size()):
			var b := bs[j]
			if b.out or b.state != Biker.St.RIDE: continue
			var ds := b.s - a.s
			var dx := b.x - a.x
			if absf(ds) > 1.9 or absf(dx) > 0.78: continue
			if absf(ds) > 1.2:
				var rear := a if ds > 0.0 else b
				var front := b if ds > 0.0 else a
				if rear.remote: continue
				if rear.v > front.v: rear.v = maxf(0.0, front.v - 0.5)
				rear.push_vx += (1.0 if rear.x >= front.x else -1.0) * 0.8
			else:
				# each phone only moves the riders it owns; the other side does the same from its end
				var sg := 1.0 if dx >= 0.0 else -1.0
				var ov := 0.78 - absf(dx)
				var ka := 1.0 if b.remote else 0.5
				var kb := 1.0 if a.remote else 0.5
				if not a.remote:
					a.x -= sg * ov * ka
					a.push_vx -= sg * 0.6
				if not b.remote:
					b.x += sg * ov * kb
					b.push_vx += sg * 0.6


func _police(dt: float) -> void:
	if cops.is_empty():
		cop_dist = -1.0
		return
	var p := player
	var fr := p.s / track.finish
	var th := [0.2, 0.48, 0.74]
	if phase == Ph.RACE and cop_idx < cops.size() and fr > th[cop_idx]:
		var c := cops[cop_idx]
		cop_idx += 1
		c.vmax = p.vmax * 1.05
		c.reset(maxf(20.0, p.s - 120.0), 2.2)
		c.v = maxf(22.0, p.v)
		c.set_weapon("baton")
		ev.message("POLICE ON YOUR TAIL", "warn")
		ev.police("spotted")
	var nearest := -1.0
	var bust := false
	var ps := p.s if p.state == Biker.St.RIDE else p.rs
	for c in cops:
		if c.out: continue
		if p.s - c.s > 460.0 or c.s - p.s > 650.0:
			c.out = true
			if phase == Ph.RACE: ev.message("LOST THE POLICE", "good")
			continue
		if c.state != Biker.St.RIDE: continue
		var d := absf(c.s - ps)
		nearest = d if nearest < 0.0 else minf(nearest, d)
		if d < 16.0 and (p.state != Biker.St.RIDE or p.v < 3.0): bust = true
	cop_dist = nearest
	if bust and phase == Ph.RACE and race_t > 4.0:
		bust_t += dt
		if bust_t > 0.7: end_race("busted")
	else: bust_t = 0.0


# One frame of the race. `dt` is already slowed by hit-stop and crash slow motion (see real_step).
func step(dt: float, inp: Controls) -> void:
	time += dt
	if paused: return
	var now := clock()
	var live: bool = mp.get("live", false)
	if phase == Ph.COUNTDOWN:
		# five red lights come on one by one, then all go out
		if live: cd = 4.0 - (now - mp.t0)
		else: cd -= dt
		var n := clampi(int(floorf((4.2 - cd) / 0.6)), 0, 5)
		if n != cd_shown:
			cd_shown = n
			ev.lights(n)
		if cd <= 0.0:
			ev.lights(-1)
			ev.go()
			phase = Ph.RACE
	if phase == Ph.RACE or phase == Ph.ENDING or (live and phase == Ph.RESULTS):
		# in multiplayer every phone reads race time off the shared clock
		if live: race_clock = maxf(0.0, now - mp.t0 - 4.0)
		else: race_clock += dt
		if phase == Ph.RACE:
			if live: race_t = race_clock
			else: race_t += dt
			_sectors()
		var drive := inp if phase == Ph.RACE else null
		for b in bikers: b.update(dt, drive if phase == Ph.RACE else null, now)
		_collide(dt)
		_police(dt)
		if phase == Ph.RACE and player.dmg >= 100.0:
			if player.state == Biker.St.RIDE: player.crash("wreck", 0.0)
			end_race("wrecked")
	traffic.update(dt, maxf(0.0, now - mp.t0) if live else -1.0)


# Real time in, race time out: slow motion after a crash, a beat of hit-stop when a blow lands.
func real_step(rdt: float, inp: Controls) -> float:
	var dt := rdt
	if slowmo > 0.0:
		slowmo -= rdt
		dt *= 0.32
	if hit_stop > 0.0:
		hit_stop -= rdt
		dt *= 0.06
	if paused: dt = 0.0
	step(dt, inp)
	if phase == Ph.ENDING and not paused:
		end_t -= rdt
		if end_t <= 0.0: show_results()
	return dt
