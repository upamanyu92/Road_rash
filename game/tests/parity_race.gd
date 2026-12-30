# Rides the same seeded races as the original game (tools/parity/trace.mjs) and compares every rider, every 20 frames:
# position, speed, height, lean, health, state and weapon, plus damage, nitro, cash, messages and the final result.
#   godot --headless --path game -s res://tests/parity_race.gd
extends SceneTree


class Log extends RaceEvents:
	var race: Race
	var lines: Array = []
	func message(t: String, _k := "info") -> void: lines.append([race.race_t, t])


const FIELDS := ["s", "x", "v", "y", "lean", "health", "state", "weapon", "rs", "ry"]


func _init() -> void:
	var fails := 0
	for file in DirAccess.get_files_at("res://tests/ref/race"):
		if file.ends_with(".json.gz"): fails += 0 if _case("res://tests/ref/race/" + file) else 1
	print("PARITY races: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails else 0)


func _read(path: String) -> Dictionary:
	var gz := FileAccess.get_file_as_bytes(path)
	return JSON.parse_string(gz.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8())


func _case(path: String) -> bool:
	var ref := _read(path)
	var c: Dictionary = ref.c
	var sv := SaveGame.new("")
	sv.apply({"cash": 5000.0, "bikes": [true, true, true, true, true], "bike": c.bike, "track": c.track, "cleared": maxf(c.track, c.cleared), "weapons": {"chain": true, "bat": true, "machete": true, "katana": true}, "weapon": c.weapon, "best": {}})
	var ev := Log.new()
	var race := Race.new(Cfg.TRACKS[int(c.track)], sv, int(c.bike), ev, Rng.new(1))
	ev.race = race
	var g := race
	var ob := Rng.new(int(c.seed) + 1)
	if not g.def.city:
		var s := 300.0
		while s < g.track.finish:
			var x := (-1.0 if ob.f() < 0.5 else 1.0) * (8.0 + ob.f() * 9.0)
			var r := 0.25 + ob.f() * 0.6
			if not (x < 0.0 and g.wall_l < 90.0): (g.obstacles.get_or_add(int(s / 30.0), []) as Array).append(Vector3(s, x, r))
			s += 26.0
	var dr := Rng.new(int(c.seed) + 2)
	var inp := Controls.new()
	race.rnd = Rng.new(int(c.seed))
	race.start()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("sabotage="): race.player.handling *= a.get_slice("=", 1).to_float()
	race.player.set_weapon(c.weapon if c.weapon != null else "")
	var worst := 0.0
	var worst_at := ""
	var ri := 0
	var ok := true
	var f := 0
	var t0 := Time.get_ticks_usec()
	var rows: Array = ref.rows
	while f < 60 * 260 and race.phase != Race.Ph.RESULTS:
		var p := race.player
		var u := dr.f()
		var rdt := 0.05 if u < 0.02 else 1.0 / 30.0 if u < 0.12 else 1.0 / 45.0 if u < 0.3 else 1.0 / 60.0
		var sec := f / 60.0
		var tx := 0.4
		for k in race.traffic.cars:
			if not k.active: continue
			var ds := k.s - p.s
			var rel := p.v - k.v
			if ds > -3.0 and ds < 20.0 + rel * 2.2 and absf(k.x - tx) < k.half_w + 1.5: tx = k.x - k.half_w - 1.7 if k.dir > 0 else k.x + k.half_w + 1.9
		if c.style == "wild" and fmod(sec, 14.0) > 11.0: tx = 12.0 if int(sec) % 28 > 14 else -12.0
		var st := (1.0 if p.x < tx - 0.35 else 0.0) - (1.0 if p.x > tx + 0.35 else 0.0)
		inp.steer = U.damp(inp.steer, st, 9.0 if st == 0.0 else 6.5, rdt)
		inp.brake = 1.0 if (c.style == "brake" and p.s > g.track.finish * 0.24) or (c.style == "wild" and fmod(sec, 9.0) > 8.4) else 0.0
		inp.throttle = 0.0 if inp.brake else 1.0
		inp.nitro = p.nitro > 0.9 or (inp.nitro and p.nitro > 0.3)
		if c.style != "clean" and f % 25 == 0: race.player_attack(f % 75 == 0, inp.steer)
		race.real_step(rdt, inp)
		if f % 20 == 0:
			if ri >= rows.size(): ok = false; break
			var d := _compare(race, rows[ri], f)
			if d[0] > worst: worst = d[0]; worst_at = d[1]
			if worst > 1e-4: ok = false; break
			ri += 1
		f += 1
	var us := (Time.get_ticks_usec() - t0) / float(maxi(f, 1))
	var e: Dictionary = ref.end
	if ok:
		for i in mini(ev.lines.size(), ref.log.size()):
			if ev.lines[i][1] != ref.log[i][1]: ok = false; printerr("  message %d: '%s' vs '%s'" % [i, ev.lines[i][1], ref.log[i][1]]); break
		if ev.lines.size() != ref.log.size() or f != int(ref.frames) or race.end_kind != e.kind or race.rank() != int(e.rank) or sv.cash != int(e.cash) or sv.cleared != int(e.cleared): ok = false
		var order := race.standings()
		for i in order.size():
			if order[i].name != e.finish[i][0] or absf((order[i].finish_t if order[i].finished else 0.0) - e.finish[i][1]) > 1e-4: ok = false
	print("%-13s %s  %5d frames, largest difference %s %s | %s, place %d (ref %d), wallet $%d (ref $%d), %d messages (ref %d) | %.0f us per frame" % [c.id, "OK  " if ok else "FAIL", f, String.num_scientific(snappedf(worst, 1e-16)), worst_at, race.end_kind, race.rank(), e.rank, sv.cash, e.cash, ev.lines.size(), ref.log.size(), us])
	return ok


func _compare(race: Race, row: Array, f: int) -> Array:
	var worst := 0.0
	var at := ""
	var vals := [f, race.race_t, race.phase, race.race_cash, race.player.dmg, race.player.nitro, race.player.draft, race.cops.filter(func(b: Biker) -> bool: return not b.out).size()]
	var names := ["frame", "raceT", "phase", "cash", "dmg", "nitro", "draft", "cops"]
	for b in race.bikers:
		vals.append_array([b.s, b.x, b.v, b.y, b.lean, b.health, b.state, Biker.WCODE.find(b.weapon), b.rs, b.ry])
		for q: String in FIELDS: names.append(b.name + "." + q)
	for i in vals.size():
		var d := absf(float(vals[i]) - float(row[i]))
		if d > worst: worst = d; at = "(%s, frame %d: %s vs %s)" % [names[i], f, vals[i], row[i]]
	return [worst, at]
