# The ported levels, random numbers, noise, road and terrain against values dumped from the original game.
#   godot --headless --path game -s res://tests/parity_world.gd
extends SceneTree

var worst := {}
var bad := 0


func near(what: String, a: float, b: float, tol: float) -> void:
	var d := absf(a - b)
	worst[what] = maxf(worst.get(what, 0.0), d)
	if d > tol:
		bad += 1
		if bad < 12: printerr("  %s: %s vs %s" % [what, a, b])


func same(path: String, a: Variant, b: Variant) -> void:
	if b is Dictionary:
		for k: String in b: same(path + "." + k, a.get(k) if a is Dictionary else null, b[k])
	elif b is Array:
		if not (a is Array) or a.size() != b.size(): bad += 1; printerr("  size ", path); return
		for i in b.size(): same("%s[%d]" % [path, i], a[i], b[i])
	elif b is float or b is int:
		if a == null or absf(float(a) - float(b)) > 1e-9: bad += 1; printerr("  %s: %s vs %s" % [path, a, b])
	elif b is bool:
		if bool(a) != b: bad += 1; printerr("  %s: %s vs %s" % [path, a, b])
	elif a != b: bad += 1; printerr("  %s: %s vs %s" % [path, a, b])


func _init() -> void:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/ref/world.json"))
	for i in Cfg.TRACKS.size(): same("level%d" % (i + 1), Cfg.TRACKS[i], ref.tracks[i])
	for i in Cfg.TRACKS.size():
		for j in 9: same("weapon", Cfg.rival_weapon(Cfg.TRACKS[i], j), ref.weapons[i][j])
	for i in 4: same("perks", Cfg.perks_for([0, 5, 13, 24][i]), ref.perks[i])
	var r := Rng.new(12345)
	for v: float in ref.rng: near("rng", r.f(), v, 1e-15)
	var nz := Noise2.new(77)
	for i in 40:
		near("noise", nz.n2(i * 0.37 - 5.0, i * 1.13 + 0.2), ref.noise[i][0], 1e-12)
		near("fbm", nz.fbm(i * 0.71, -i * 0.29, 4), ref.noise[i][1], 1e-12)
	var o := TrackSample.new()
	for q: Dictionary in ref.road:
		var t0 := Time.get_ticks_msec()
		var t := Track.new(Cfg.TRACKS[int(q.k)])
		var ms := Time.get_ticks_msec() - t0
		if t.n != int(q.n) or t.gw != int(q.gw) or t.gh != int(q.gh): bad += 1; printerr("  size of track ", q.k)
		for i in 60:
			t.sample(i * t.length / 60.0 + 1.7, o)
			var v := [o.x, o.y, o.z, o.tx, o.ty, o.tz, o.rx, o.ry, o.rz, o.ux, o.uy, o.uz, o.curv]
			for j in 13: near("road", v[j], q.pts[i][j], 1e-5)
		t0 = Time.get_ticks_usec()
		for e: Array in q.ter:
			near("terrain", t.height_at(e[0], e[1]), e[2], 2e-3)
			near("road distance", t.road_dist(e[0], e[1]), e[3], 1e-3)
		print("track %2d: %d samples built in %d ms, 60 terrain lookups %.1f ms" % [q.k, t.n, ms, (Time.get_ticks_usec() - t0) / 1000.0])
	print("largest difference: ", worst)
	print("PARITY world: ", "OK" if bad == 0 else "%d MISMATCHES" % bad)
	quit(1 if bad else 0)
