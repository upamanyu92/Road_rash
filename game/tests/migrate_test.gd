# Reads localStorage databases written by a real Chromium (-- dir=... cash=... for each) and checks the career came through.
extends SceneTree
func _init() -> void:
	var bad := 0
	for a in OS.get_cmdline_user_args():
		var s := SaveGame.new("")
		var ok := Migrate.take(a.get_slice("=", 0), s)
		ok = ok and s.cash == int(a.get_slice("=", 1)) and s.cleared == 7 and s.bikes == [true, true, false, false, false] and s.bike == 1 and s.weapon == "bat" and s.name == "UPAM" and not s.auto_gas and s.quality == "medium" and int(s.best.coast) == 1 and s.sectors.coast.size() == 3
		print("ok   " if ok else "FAIL ", a, " -> cash ", s.cash, " cleared ", s.cleared, " weapon ", s.weapon, " name ", s.name)
		if not ok: bad += 1
	var none := SaveGame.new("")
	if Migrate.take("/tmp/does-not-exist", none): bad += 1
	quit(1 if bad else 0)
