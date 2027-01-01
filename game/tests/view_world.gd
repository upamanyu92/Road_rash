# Look at any level from any place: -- level=3 s=400 tier=high x=0 h=2.4 back=6 out=/tmp/x.png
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
	Mats.base = ["FOG_FLAT"] if not tier.normals else []
	root.msaa_3d = {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X}[int(num("msaa", tier.msaa))]
	var t0 := Time.get_ticks_msec()
	for lv: String in arg.get("level", "1").split(","):
		var def := Cfg.make_level(int(lv) - 1)
		await World.textures(lab, def, tier)
		lab.close()
		print("textures %d ms (baked %d)" % [Time.get_ticks_msec() - t0, lab.baked])
		t0 = Time.get_ticks_msec()
		var sv := SaveGame.new("")
		var race := Race.new(def, sv, 0, RaceEvents.new(), Rng.new(5))
		var sky := SkyRig.new()
		root.add_child(sky)
		sky.setup(def, tier)
		var w := World.new()
		root.add_child(w)
		w.setup(race.track, tier, lab, race)
		print("setup %d ms" % (Time.get_ticks_msec() - t0))
		t0 = Time.get_ticks_msec()
		var ss: PackedStringArray = arg.get("s", "300").split(",")
		var cam := Camera3D.new()
		cam.cull_mask &= ~Mirror.ONLY
		cam.fov = num("fov", 62)
		cam.far = 3000
		cam.near = 0.2
		root.add_child(cam)
		for st in ss:
			var s := float(st)
			w.start(s)
			while w.progress() < 1.0:
				w.update(s, cam.position)
				await process_frame
			print("world %d ms" % (Time.get_ticks_msec() - t0))
			var o := TrackSample.new()
			race.track.sample(s - num("back", 5), o)
			cam.position = o.pos(num("x", 0)) + Vector3(0, num("h", 2.2), 0)
			race.track.sample(s + num("ahead", 14), o)
			cam.look_at(o.pos(num("lx", num("x", 0))) + Vector3(0, num("lh", 1.2), 0))
			if arg.has("yaw"): cam.rotate_y(deg_to_rad(num("yaw", 0)))
			race.track.sample(s, o)
			for k in 30: sky.weather(s, o.y, 0.1)
			sky.eye(cam.position.y)
			Grade.apply(sky.env, def, tier, true)
			for k in 4: await process_frame
			w.update(s, cam.position)
			await process_frame
			await RenderingServer.frame_post_draw
			var f: String = arg.get("out", "/tmp/shots/world") + "_l%s_s%s.png" % [lv, st]
			var im := root.get_texture().get_image()
			im.save_png(f)
			var vp := root.get_viewport_rid()
			print(f, "  draws %d  prims %d  objects %d  shadow draws %d" % [RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
				RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME), RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
				RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])
			t0 = Time.get_ticks_msec()
		w.queue_free()
		sky.queue_free()
		cam.queue_free()
		await process_frame
	WorkerThreadPool.wait_for_task_completion(WorkerThreadPool.add_task(func() -> void: pass, false, "drain"))      # see Main.leave()
	quit()
