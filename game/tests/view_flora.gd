extends SceneTree
func _init() -> void: _run.call_deferred()
func _run() -> void:
	root.size = Vector2i(1600, 900)
	var lab := TexLab.new()
	root.add_child(lab)
	var biomes := ["forest", "coast", "desert", "city"]
	var w := Node3D.new()
	root.add_child(w)
	var solid := Mats.make("solid")
	var t0 := Time.get_ticks_msec()
	var bi := 0
	var at := Image.create(2048, 1024, false, Image.FORMAT_RGBA8)
	at.fill(Color(0.35, 0.4, 0.45))
	for b: String in biomes:
		var im: Image = await Flora.bake(lab, b, 77 + bi, 1024)
		print(b, " baked by ", Time.get_ticks_msec() - t0, " ms")
		var c := im.duplicate()
		c.clear_mipmaps()
		c.resize(1024, 1024)
		if bi < 2: at.blend_rect(c, Rect2i(0, 0, 1024, 1024), Vector2i(bi * 1024, 0))
		var mat := Mats.make("flora", [], {"t_atlas": ImageTexture.create_from_image(im)})
		var x := 0
		for s: Array in Flora.SPECIES[b]:
			for far in 2:
				var m := Flora.cards(mat, true) if far else Flora.tree(s[0], mat, solid)
				if not far: print("  ", s[0], " tris ", m.surface_get_array_index_len(0) / 3)
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_colors = true
				mm.use_custom_data = true
				mm.mesh = m
				mm.instance_count = 1
				mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3(s[2], s[3], s[2])) if far else Basis(), Vector3((bi % 2) * 60 - 52 + x * 16 + far * 7.5, 0, -(bi / 2) * 30)))
				mm.set_instance_color(0, Color.WHITE)
				mm.set_instance_custom_data(0, Color(s[1] * 0.25 if far else 0.0, 0, 0, 0))
				var mi := MultiMeshInstance3D.new()
				mi.multimesh = mm
				w.add_child(mi)
			x += 1
		bi += 1
	at.convert(Image.FORMAT_RGB8)
	at.save_png("/tmp/shots/flora_atlas.png")
	var fl := MeshInstance3D.new()
	fl.mesh = PlaneMesh.new()
	(fl.mesh as PlaneMesh).size = Vector2(400, 400)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.3, 0.33, 0.22)
	fl.mesh.material = fm
	w.add_child(fl)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.9, 0)
	sun.light_energy = 2.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 150
	w.add_child(sun)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	e.sky.sky_material = ProceduralSkyMaterial.new()
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	w.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 42
	w.add_child(cam)
	cam.position = Vector3(0, 9, 62)
	cam.look_at(Vector3(0, 7, 0))
	for k in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/shots/flora.png")
	quit()
