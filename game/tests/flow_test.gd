# Plays the real app through its input events: garage, countdown, touch, tilt, gamepad, pause, focus loss, back button, a full
# race to the results sheet, saving, the next level and the performance test. Needs a renderer (see tools/test.sh).
extends SceneTree

var g: Main
var bad := 0
var t0 := Time.get_ticks_msec()


func ok(yes: bool, what: String) -> void:
	print("%s %6.1fs  %s" % ["ok  " if yes else "FAIL", (Time.get_ticks_msec() - t0) / 1000.0, what])
	if not yes: bad += 1


func _init() -> void: _go.call_deferred()


func frames(n: int) -> void: for i in n: await process_frame


func until(f: Callable, sec := 90.0) -> bool:
	var end := Time.get_ticks_msec() + sec * 1000.0
	while not f.call():
		if Time.get_ticks_msec() > end: return false
		await process_frame
	return true


func finger(i: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = at
	e.pressed = down
	Input.parse_input_event(e)


# A press the way Android sends it: a touch, from which the engine also makes a mouse click for the menus.
func tap(at: Vector2) -> void:
	finger(0, at, true)
	await frames(2)
	finger(0, at, false)
	await frames(2)


func mid(c: Control) -> Vector2: return c.get_global_transform_with_canvas() * (c.size * 0.5)


func find_button(n: Node, text: String) -> Button:
	if n.is_queued_for_deletion(): return null
	if n is Button and n.text == text and n.is_visible_in_tree(): return n
	for c in n.get_children():
		var b := find_button(c, text)
		if b != null: return b
	return null


func press(text: String) -> bool:
	await frames(2)                       # let a sheet that has just opened find its place
	var b := find_button(g.ui, text)
	if b == null:
		print("     no button \"%s\"" % text)
		return false
	await tap(mid(b))
	return true


func ride(sec: float) -> void:
	for i in int(sec * 60.0):
		if g.race.phase not in [Race.Ph.RACE, Race.Ph.COUNTDOWN]: return
		g.race.real_step(1.0 / 60.0, Bench.ride(g.race, g.race.player, Controls.new()))
		g.race.player.health = g.race.player.max_health
		g.race.player.dmg = 0.0
		for c in g.race.cops: c.out = true


func _go() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	ok(await until(func() -> bool: return g.ready_ and g.menus.garage_open()), "boots into the garage")
	var path := "user://flow_test.json"
	DirAccess.remove_absolute(path)
	g.save.path = path
	await until(func() -> bool: return g.sound.ready_, 30.0)
	ok(g.sound._loop.values().all(func(p: AudioStreamPlayer) -> bool: return p.stream.data.size() >= (p.stream.loop_end + Sound.PAD) * 2), "every sound loop has room behind it for the mixer to read past its end")
	# garage
	g.save.cash = 6500
	g.select_bike(1)
	ok(find_button(g.ui, "START RACE") == null, "a bike you do not own cannot be raced")
	g.press_start()
	await frames(2)
	ok(g.save.bikes[1] and g.save.cash == 500 and g.save.bike == 1, "buying the Viper 900 takes $6,000")
	# start with a real tap on the real button
	ok(await press("START RACE"), "START RACE is there")
	ok(await until(func() -> bool: return g.race.phase == Race.Ph.COUNTDOWN and g.touch.visible, 40.0), "tapping it starts the countdown, touch buttons showing")
	ride(4.5)
	ok(g.race.phase == Race.Ph.RACE, "green light")
	# touch
	var p := g.pad
	var L := mid(g.touch.keys.tLeft)
	var R := mid(g.touch.keys.tRight)
	finger(0, L, true)
	await frames(8)
	ok(p.ctl.steer < -0.5, "left arrow steers left (%.2f)" % p.ctl.steer)
	var d := InputEventScreenDrag.new()
	d.index = 0
	d.position = R
	Input.parse_input_event(d)
	await frames(10)
	ok(p.ctl.steer > 0.5, "sliding the thumb to the right arrow steers right (%.2f)" % p.ctl.steer)
	var swing := g.race.player.atk == null
	finger(1, mid(g.touch.keys.tKick), true)
	await frames(3)
	ok(p.touch.right > 0.0 and swing and g.race.player.atk != null, "a second finger kicks while the first keeps steering")
	finger(0, R, false)
	finger(1, mid(g.touch.keys.tKick), false)
	finger(2, mid(g.touch.keys.tBrake), true)
	await frames(12)
	ok(absf(p.ctl.steer) < 0.2 and p.ctl.brake == 1.0 and p.ctl.throttle == 0.0, "letting go centres the bars; brake cuts auto-gas")
	finger(2, mid(g.touch.keys.tBrake), false)
	finger(2, mid(g.touch.keys.tNitro), true)
	await frames(2)
	ok(p.ctl.nitro, "nitro button")
	finger(2, mid(g.touch.keys.tNitro), false)
	await frames(2)
	# tilt: gravity in screen axes, phone held upright in landscape
	g.set_tilt(true)
	ok(not g.touch.keys.tLeft.visible, "tilt hides the arrows")
	Input.set_gravity(Vector3(3.2, -9.2, 0))
	await frames(14)
	ok(p.ctl.steer > 0.4, "right side down steers right (%.2f)" % p.ctl.steer)
	Input.set_gravity(Vector3(-3.2, -6.0, -7.0))
	await frames(16)
	ok(p.ctl.steer < -0.4, "left side down steers left, also leaning back (%.2f)" % p.ctl.steer)
	Input.set_gravity(Vector3(0.1, -9.8, 0))
	await frames(16)
	ok(absf(p.ctl.steer) < 0.02, "level is straight ahead (%.3f)" % p.ctl.steer)
	Input.set_gravity(Vector3.ZERO)
	g.set_tilt(false)
	# gamepad
	p.joypads = func() -> Array: return [0]
	var ax := func(a: JoyAxis, v: float) -> void:
		var e := InputEventJoypadMotion.new()
		e.axis = a
		e.axis_value = v
		Input.parse_input_event(e)
	var jb := func(b: JoyButton, on: bool) -> void:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = on
		Input.parse_input_event(e)
	ax.call(JOY_AXIS_LEFT_X, -0.8)
	ax.call(JOY_AXIS_TRIGGER_LEFT, 0.6)
	await frames(3)
	ok(absf(p.ctl.steer + 0.7727) < 0.01 and absf(p.ctl.brake - 0.6) < 0.01, "stick and trigger are analogue (%.2f, %.2f)" % [p.ctl.steer, p.ctl.brake])
	ok(p.active_pad, "gamepad takes over from touch")
	ax.call(JOY_AXIS_LEFT_X, 0.0)
	ax.call(JOY_AXIS_TRIGGER_LEFT, 0.0)
	var cam0 := g.cam_mode
	jb.call(JOY_BUTTON_Y, true)
	await frames(3)
	jb.call(JOY_BUTTON_Y, false)
	ok(g.cam_mode != cam0, "Y changes the camera")
	await frames(2)
	jb.call(JOY_BUTTON_START, true)
	await frames(3)
	jb.call(JOY_BUTTON_START, false)
	ok(g.race.paused and g.menus.sheet() == "pause", "START pauses")
	p.joypads = Input.get_connected_joypads
	await frames(2)
	var s0 := g.race.player.s
	await frames(6)
	ok(g.race.player.s == s0, "nothing moves while paused")
	ok(await press("RESUME") and not g.race.paused, "RESUME carries on")
	g.cam_mode = 0
	# focus and back
	finger(0, L, true)
	await frames(3)
	g.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok(g.race.paused and p.touch.left == 0.0 and AudioServer.is_bus_mute(0), "losing focus pauses, lets go of the buttons and mutes")
	ok(FileAccess.file_exists(path), "and saves")
	finger(0, L, false)
	g.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	ok(g.race.paused and not AudioServer.is_bus_mute(0), "coming back stays paused, with sound")
	g.toggle_pause()
	g.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(g.race.paused, "back pauses a race")
	g.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(await until(func() -> bool: return g.menus.garage_open() and g.race.phase == Race.Ph.MENU, 40.0), "back again leaves for the garage")
	g.menus.settings()
	g.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(g.menus.sheet() == "" and g.menus.garage_open(), "back closes the settings")
	g.edit_controls()
	await frames(2)
	var was: Vector2 = Vector2(g.save.ctl.b.tGas.x, g.save.ctl.b.tGas.y)
	var from := mid(g.touch.keys.tGas)
	finger(0, from, true)
	await frames(1)
	d = InputEventScreenDrag.new()
	d.position = from + Vector2(-90, -30)
	Input.parse_input_event(d)
	await frames(2)
	finger(0, d.position, false)
	await frames(2)
	ok(g.save.ctl.on and g.save.ctl.b.tGas.x < was.x - 0.05 and g.save.ctl.b.tGas.y < was.y - 0.02, "the GAS button can be dragged somewhere else")
	g.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(2)
	ok(not g.touch.editing and g.menus.garage_open(), "back closes the control editor")
	# a whole race, on the fastest bike so that the autopilot wins it
	g.save.bikes = [true, true, true, true, true]
	g.select_bike(4)
	g.start_race()
	await until(func() -> bool: return g.ready_ and g.race.phase == Race.Ph.COUNTDOWN, 40.0)
	var cash := g.save.cash
	ride(300.0)
	if g.race.end_kind != "finish": print("     ended early: ", g.race.end_kind, " at ", g.race.player.s, " of ", g.race.track.finish, ", t ", g.race.race_t)
	ok(g.race.phase == Race.Ph.ENDING and g.race.end_kind == "finish", "the autopilot finishes in %s, %d%s" % [U.clock(g.race.race_t), g.race.player.finish_pos, U.ordinal(g.race.player.finish_pos)])
	g.world.update(g.race.player.s, g.cam.position)
	ok(await until(func() -> bool: return g.menus.sheet() == "results", 60.0), "results sheet")
	ok(g.save.cash > cash, "paid $%d" % (g.save.cash - cash))
	var won: bool = g.race.player.finish_pos <= g.race.def.qualify
	ok((g.save.cleared == 1) == won, "level 1 cleared: %s" % won)
	var again := SaveGame.load_from(path)
	var flat := func(s: SaveGame) -> String: return JSON.stringify(JSON.parse_string(JSON.stringify([s.cash, s.cleared, s.bikes, s.bike, s.weapons, s.weapon, s.best, s.sectors, s.ctl, s.quality, s.tilt, s.name])))
	if flat.call(again) != flat.call(g.save): print("     ", flat.call(again), "\n     ", flat.call(g.save))
	ok(flat.call(again) == flat.call(g.save), "the save file reads back the same")
	if won:
		ok(await press("NEXT LEVEL"), "NEXT LEVEL is offered")
		ok(await until(func() -> bool: return g.ready_ and g.sel_track == 1 and g.race.phase == Race.Ph.COUNTDOWN and g.hud.visible, 90.0), "level 2 loads and starts")
		g.toggle_pause()
		ok(await press("QUIT"), "QUIT is on the pause sheet")
		var back := await until(func() -> bool: return g.menus.garage_open(), 25.0)
		ok(back, "and goes back to the garage")
		if not back: print("     sheet '%s', paused %s, phase %d, ready %s, loading %s, touch editing %s, focus %s" % [g.menus.sheet(), g.race.paused, g.race.phase, g.ready_, g._loading, g.touch.editing, g.get_viewport().gui_get_focus_owner()])
	else:
		ok(await press("GARAGE") and await until(func() -> bool: return g.menus.garage_open(), 40.0), "GARAGE leaves the results")
	g.set_quality("medium")
	ok(await until(func() -> bool: return g.ready_ and not g._loading and g.menus.garage_open(), 90.0) and g.tier_name == "medium", "graphics can be changed in the garage")
	g.bench(3.0)
	ok(await until(func() -> bool: return g.menus.sheet() == "bench", 90.0), "the performance test runs and reports")
	ok(await press("DONE") and g.menus.garage_open(), "and returns to the garage")
	g._slow = 30.0                                            # as if that race had run late throughout
	g.leave_results()
	ok(g.tier_name == "medium" and g.save.cap == "", "a tier chosen by hand stays, however slow")
	g._slow = 30.0
	g.save.quality = "auto"
	g.leave_results()
	ok(await until(func() -> bool: return g.ready_ and not g._loading and g.menus.garage_open(), 90.0) and g.tier_name == "low" and g.save.cap == "low", "AUTO takes a tier off after a race that ran late")
	DirAccess.remove_absolute(path)
	print("%d problems" % bad)
	if bad: g.leave(1)
	else:
		g.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)     # back in the garage leaves the game
		await frames(120)
		print("FAIL back did not quit")
		quit(1)
