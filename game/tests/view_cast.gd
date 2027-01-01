# The field on the road: -- level=1 s=400 tier=high state=ride|start cam=side|chase
extends SceneTree
var arg := {}
func num(k: String, d: float) -> float: return float(arg.get(k, d))
func _init() -> void:
	for a in OS.get_cmdline_user_args(): arg[a.get_slice("=", 0)] = a.get_slice("=", 1)
	_run.call_deferred()
func _run() -> void:
	root.size = Vector2i(int(num("w", 1280)), int(num("hh", 640)))
	var lab := TexLab.new()
	root.add_child(lab)
	lab.open()
	var tier: Dictionary = Quality.TIERS[arg.get("tier", "high")].duplicate()
	root.msaa_3d = {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X}[int(num("msaa", tier.msaa))]
	var def := Cfg.make_level(int(num("level", 1)) - 1)
	await World.textures(lab, def, tier)
	lab.close()
	var race := Race.new(def, SaveGame.new(""), 0, RaceEvents.new(), Rng.new(5))
	var sky := SkyRig.new()
	root.add_child(sky)
	sky.setup(def, tier)
	var w := World.new()
	root.add_child(w)
	w.setup(race.track, tier, lab, race)
	var t0 := Time.get_ticks_msec()
	var meshes := Cast.build_meshes(w.mats, num("detail", 1.0))
	print("meshes %d ms" % (Time.get_ticks_msec() - t0))
	for k: String in ["body", "torso", "wheel_f", "helmet"]: print("  ", k, " ", (meshes[k] as ArrayMesh).surface_get_array_index_len(0) / 3)
	var c := Cast.new()
	root.add_child(c)
	c.setup(race, tier, w.mats, meshes)
	var inp := Controls.new()
	race.start()
	var s := num("s", 0)
	if s > 0.0:
		race.phase = Race.Ph.RACE
		var i := 0
		for b in race.bikers:
			if b.is_cop: continue
			b.s = s + i * 3.2
			b.x = 2.2 if i % 2 else -0.6
			b.v = num("v", 50)
			b.y = 0
			if i % 3 == 1: b.set_weapon(["bat", "katana", "machete"][i / 3 % 3])
			i += 1
		inp.throttle = 1.0
		inp.steer = num("steer", 0)
		for k in int(num("frames", 40)): race.real_step(1.0 / 60.0, inp)
		if arg.has("hit"): race.player_attack(false)
		for k in int(num("hitf", 10)): race.real_step(1.0 / 60.0, inp)
	var p := race.player
	w.start(p.s)
	var cam := Camera3D.new()
	cam.cull_mask &= ~Mirror.ONLY
	cam.fov = num("fov", 58)
	cam.near = 0.2
	cam.far = 3000
	root.add_child(cam)
	while w.progress() < 1.0:
		w.update(p.s, cam.position)
		await process_frame
	c.update(0.3, Vector3(1e5, 0, 0), false)
	var o := TrackSample.new()
	race.track.sample(p.s - num("back", 4.4), o)
	cam.position = o.pos(p.x + num("x", 0)) + Vector3(0, num("h", 1.8), 0)
	var tgt := c.me.root.origin + Vector3(0, num("lh", 1.0), 0)
	if arg.get("cam", "chase") == "chase":
		race.track.sample(p.s + 13, o)
		tgt = o.pos(p.x * 0.88) + Vector3(0, 1.05, 0)
	cam.look_at(tgt)
	for k in 3:
		c.update(0.016, cam.position, false)
		w.update(p.s, cam.position)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(arg.get("out", "/tmp/shots/cast.png"))
	var vp := root.get_viewport_rid()
	print("near %d far %d  draws %d prims %d" % [c.near.size(), c.far.size(), RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
	t0 = Time.get_ticks_usec()
	for k in 60: c.update(0.016, cam.position, false)
	print("cast %d us" % ((Time.get_ticks_usec() - t0) / 60))
	quit()
