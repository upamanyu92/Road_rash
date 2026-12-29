extends SceneTree
func _init() -> void:
	for lv in [1, 2, 3, 4]:
		var def := Cfg.make_level(lv - 1)
		var race := Race.new(def, SaveGame.new(""), 0, RaceEvents.new(), Rng.new(5))
		for tn: String in ["low", "high"]:
			var t0 := Time.get_ticks_usec()
			var worst := 0
			var inst := 0
			var kinds := {}
			for c in range(4, 24):
				var a := Time.get_ticks_usec()
				var j := ChunkBuild.new(race.track, c, Quality.TIERS[tn], race.zones).run()
				worst = maxi(worst, Time.get_ticks_usec() - a)
				for k: String in j.lots:
					inst += j.lots[k].n
					kinds[k] = kinds.get(k, 0) + j.lots[k].n / 20.0
			print("level %d %s: %.1f ms per chunk, worst %.1f, %d instances, kinds %d" % [lv, tn, (Time.get_ticks_usec() - t0) / 20000.0, worst / 1000.0, inst / 20, kinds.size()])
			if tn == "high": print("   ", kinds)
		var t1 := Time.get_ticks_usec()
		for k in 4: World.TileBuild.new(race.track, 4 + k, 8).run()
		print("   tile %.1f ms" % ((Time.get_ticks_usec() - t1) / 4000.0))
	quit()
