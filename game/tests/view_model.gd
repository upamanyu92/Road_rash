# Studio shot of a bike and rider: godot --path game -s res://tests/view_model.gd -- out=/tmp/x.png steer=0.3 lean=0.4 tuck=1 ...
extends SceneTree

var arg := {}


func num(k: String, d: float) -> float: return float(arg.get(k, d))


func _init() -> void:
	for a in OS.get_cmdline_user_args(): arg[a.get_slice("=", 0)] = a.get_slice("=", 1)
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1400, 900)
	var w := Node3D.new()
	root.add_child(w)
	var lab := TexLab.new()
	root.add_child(lab)
	lab.open()
	await lab.materials(1024)
	lab.close()
	root.msaa_3d = Viewport.MSAA_4X
	var mat := Mats.make("solid", ["NORMALS", "DROPS"], {"skins": RiderMesh.SKINS.map(func(h: String) -> Vector3: var c := U.lin(h); return Vector3(c.r, c.g, c.b)), "t_leather": lab.tex.leather, "t_paint": lab.tex.paint, "t_mats": lab.tex.mats512, "u_wet": num("wet", 0.0)})
	var t0 := Time.get_ticks_msec()
	var put := func(g: Geo, t: Transform3D, tint: Color, a := 0.0) -> MeshInstance3D:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = g.mesh(mat)
		mm.instance_count = 1
		mm.set_instance_transform(0, t)
		tint.a = a
		mm.set_instance_custom_data(0, tint)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		w.add_child(mi)
		return null
	var paint := U.lin(arg.get("paint", "#d2281e"))
	var jk := U.lin(arg.get("jacket", "#e6e6e8"))
	var hm := U.lin(arg.get("helmet", "#f2f2f2"))
	var steer := num("steer", 0.0)
	var lean := num("lean", 0.0)
	var tilt := Transform3D(Basis(Vector3.BACK, lean), Vector3.ZERO)
	var fx := Pose.front_xf(steer)
	if arg.has("what"):                    # what=car:sedan, street:front, land:barn, props:bench
		var w0: String = arg.what.get_slice(":", 0)
		var k: String = arg.what.get_slice(":", 1)
		var g: Geo = CarMesh.build(k, int(num("lod", 0))) if w0 == "car" else Street.build(k) if w0 == "street" else Land.build(k) if w0 == "land" else Props.build(k)
		print("%s: %d triangles" % [arg.what, g.tris()])
		put.call(g, Transform3D.IDENTITY, paint, 0.0)
	else: put.call(BikeMesh.body(), tilt, paint, 1.0)
	if not arg.has("what"):
		put.call(BikeMesh.front(), tilt * fx, paint)
		put.call(BikeMesh.wheel(false), tilt * fx * Transform3D(Basis(Vector3.RIGHT, 0.3), BikeMesh.HUB_F), paint)
		put.call(BikeMesh.wheel(true), tilt * Transform3D(Basis(Vector3.RIGHT, 0.5), BikeMesh.HUB_R), paint)
		put.call(BikeMesh.screen(), tilt, paint)
		var ps := Pose.new()
		if arg.has("run"): ps.ground(num("run", 1), num("phase", 1.57), num("flat", 0), 1, 1)
		else: ps.ride(steer, lean, 0, 0, num("tuck", 0), num("punch", 0), num("raise", 0), num("kick", 0), num("atk", 0), Vector3(0.12, num("look", 0), -lean * 0.62), arg.get("w", ""), num("bw", 1), num("bh", 1))
		var gs: Array[Geo] = [RiderMesh.torso(), RiderMesh.helmet(), RiderMesh.visor(), RiderMesh.upper_arm(1), RiderMesh.upper_arm(-1), RiderMesh.forearm(1), RiderMesh.forearm(-1), RiderMesh.hand(1), RiderMesh.hand(-1), RiderMesh.thigh(1), RiderMesh.thigh(-1), RiderMesh.shin(1), RiderMesh.shin(-1), RiderMesh.boot(1), RiderMesh.boot(-1)]
		var tris := 0
		for i in gs.size():
			tris += gs[i].tris()
			if arg.has("novisor") and i == 2: continue
			put.call(gs[i], (Transform3D(Basis(), Vector3(num("dx", 0), 0, 0)) if arg.has("run") else tilt) * ps.p[i], hm if i == 1 else jk, 0.0)
		if arg.has("w") and arg.w != "": put.call(RiderMesh.weapon(arg.w), tilt * ps.p[Pose.WEAPON], jk)
		print("parts ", gs.map(func(q: Geo) -> int: return q.tris()))
		print("built in %d ms; bike %d + %d + %d + %d tris, rider %d tris, far %d; hand error %.4f m, foot error %.4f m" % [Time.get_ticks_msec() - t0, BikeMesh.body().tris(), BikeMesh.front().tris(), BikeMesh.wheel(false).tris(), BikeMesh.wheel(true).tris(), tris, BikeMesh.far().tris(), ps.err_hand, ps.err_foot])
	var fl := MeshInstance3D.new()
	fl.mesh = PlaneMesh.new()
	(fl.mesh as PlaneMesh).size = Vector2(12, 12)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.32, 0.33, 0.35)
	fm.roughness = 0.6
	fl.mesh.material = fm
	w.add_child(fl)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.7, 0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	w.add_child(sun)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sk := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.3, 0.4, 0.55)
	sk.sky_material = sm
	e.sky = sk
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	w.add_child(we)
	var cam := Camera3D.new()
	cam.fov = num("fov", 30)
	w.add_child(cam)
	var shots: Array = [[2.6, 1.3, 3.4], [-2.9, 1.2, -3.2], [4.2, 0.9, 0.0], [0.2, 1.9, -3.9]]
	if arg.has("cam"): shots = [Array(arg.cam.split(",")).map(func(q: String) -> float: return q.to_float())]
	var sheet := Image.create(1400 * (1 if shots.size() == 1 else 2), 900 * (1 if shots.size() == 1 else 2), false, Image.FORMAT_RGB8)
	for i in shots.size():
		cam.position = Vector3(shots[i][0], shots[i][1], shots[i][2])
		cam.look_at(Vector3(num("tx", 0), num("ty", 0.8), num("tz", 0.0)))
		for k in 3: await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(0, 0, 1400, 900), Vector2i((i % 2) * 1400, (i / 2) * 900))
	if shots.size() > 1: sheet.resize(1400, 900, Image.INTERPOLATE_LANCZOS)
	sheet.save_png(arg.get("out", "/tmp/shots/model.png"))
	quit()
