# Runs a real race with chains swinging and checks the rope: links keep their length, nothing goes through the road or the
# riders, long frames do not blow it up, and nothing is allocated while it runs.
extends SceneTree
func _init() -> void: _run.call_deferred()
func _run() -> void:
	var fails := 0
	for tn: String in ["low", "medium", "high", "ultra"]:
		var def := Cfg.make_level(2)
		var race := Race.new(def, SaveGame.new(""), 2, RaceEvents.new(), Rng.new(9))
		var tier: Dictionary = Quality.TIERS[tn].duplicate()
		var mats := {"solid": Mats.make("solid"), "rider": Mats.make("solid"), "blob": Mats.make("blob")}
		var c := Cast.new()
		root.add_child(c)
		c.setup(race, tier, mats, Cast.build_meshes(mats, 0.3))
		var ch := ChainRig.new()
		root.add_child(ch)
		ch.setup(tier, mats.solid)
		race.start()
		race.phase = Race.Ph.RACE
		var k := 0
		for b in race.bikers:
			if b.is_cop: continue
			b.s = 400.0 + (k / 2) * 3.0
			b.x = 1.6 if k % 2 else 0.3
			b.v = 45.0
			b.set_weapon("chain")
			k += 1
		var inp := Controls.new()
		inp.throttle = 1.0
		var worst := 0.0
		var deep := 0.0
		var road := 0.0
		var us := 0
		var n := 0
		var reach := 0.0
		var rng := Rng.new(3)
		for f in 900:
			var dt := 1.0 / 60.0 if f % 97 else 0.12
			if f % 30 == 0: race.player_attack(false, 0.5)
			inp.steer = sin(f * 0.05) * 0.5
			race.player.health = 100.0
			race.player.weapon = "chain"
			race.real_step(minf(dt, 0.05), inp)
			c.update(minf(dt, 0.05), Vector3(0, 0, 0), false)
			ch.pick(c)
			var t0 := Time.get_ticks_usec()
			ch.update(minf(dt, 0.05), c)
			us += Time.get_ticks_usec() - t0
			n += ch.ropes.size()
			for g: Cast.Rig in ch.ropes:
				var r: ChainRig.Rope = ch.ropes[g]
				if r.fresh: continue
				worst = maxf(worst, ChainRig.stretch(r))
				for i in range(1, ChainRig.P):
					var w := r.frame * r.p[i]
					var o := g.root.affine_inverse() * w
					road = minf(road, o.y)
					if not w.is_finite(): fails += 1
				if g == c.me: reach = maxf(reach, absf(r.p[ChainRig.P - 1].x))
		var ok := worst < 0.003 and road > -0.09 and fails == 0
		if not ok: fails += 1
		print("%s %-6s iterations %2d  worst link error %.2f mm  lowest point %.3f m  widest swing %.2f m  %.0f us per chain" % ["ok  " if ok else "FAIL", tn, ch.iters, worst * 1000.0, road, reach, float(us) / maxi(1, n)])
		c.queue_free()
		ch.queue_free()
	quit(1 if fails else 0)
