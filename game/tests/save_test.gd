# The save of a test build: everything open, starting from the career, and never writing to it.
extends SceneTree
var bad := 0


func ok(c: bool, what: String) -> void:
	print("ok   " if c else "FAIL ", what)
	if not c: bad += 1


func _init() -> void:
	var at := "user://save_test_career.json"
	var open := "user://save_test_open.json"
	var wipe := func() -> void: for f: String in [at, at + ".bak", open, open + ".bak"]: if FileAccess.file_exists(f): DirAccess.remove_absolute(f)
	wipe.call()
	var c := SaveGame.new(at)
	c.cash = 700
	c.cleared = 2
	c.track = 1
	c.weapons = {"chain": true}
	c.weapon = "chain"
	c.quality = "low"
	c.best = {"coast": 3}
	c.store()
	var was := FileAccess.get_file_as_string(at)
	var t := SaveGame.all_open(SaveGame.load_from(at), open)
	ok(t.cleared == Cfg.TRACKS.size() and not t.bikes.has(false) and t.bikes.size() == Cfg.BIKES.size() and t.weapons.size() == Cfg.SHOP_WEAPONS.size(), "every level, bike and weapon is open")
	ok(t.cash == 700 and t.track == 1 and t.weapon == "chain" and t.quality == "low" and int(t.best.coast) == 3, "the rest is as in the career")
	t.cash = 900
	t.track = Cfg.TRACKS.size() - 1
	t.bike = 4
	t.weapon = "katana"
	t.store()
	ok(FileAccess.get_file_as_string(at) == was and not FileAccess.file_exists(at + ".bak"), "the career file is not touched")
	t = SaveGame.all_open(SaveGame.load_from(at), open)
	ok(t.cash == 900 and t.track == Cfg.TRACKS.size() - 1 and t.bike == 4 and t.weapon == "katana" and t.cleared == Cfg.TRACKS.size(), "the next start carries on from the test save")
	var back := SaveGame.load_from(at)
	ok(back.cleared == 2 and back.bikes.count(true) == 1 and back.weapons.size() == 1 and back.cash == 700, "a release finds the career as it was")
	wipe.call()
	quit(1 if bad else 0)
