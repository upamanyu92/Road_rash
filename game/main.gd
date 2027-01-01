# The game: loads a level, runs the race, moves the camera and wires everything together.
class_name Main
extends Node3D

const VERSION_FILE := "res://version.txt"      # written by the release build: "name code"

var save: SaveGame
var perks: Dictionary
var pad: Pad
var sound: Sound
var lab: TexLab
var hud: Hud
var touch: TouchPad
var menus: Menus
var ui := CanvasLayer.new()

var sel_track := 0
var sel_bike := 0
var sel_weapon := ""
var tier_name := "medium"
var tier: Dictionary

var race: Race
var ev: RaceFx
var stage: Node3D                  # everything that belongs to the current level
var sky: SkyRig
var world: World
var cast: Cast
var puffs: Puffs
var rain: Rain
var cam: Camera3D
var headlight: SpotLight3D
var chain: ChainRig
var mirror: Mirror
var beams: Beams
var glare: Glare
var post: Post
var ready_ := false                # a level is up and running

var net: Session = null
var bench_run: Bench = null
var orbit := 2.4
var hurt := 0.0
var cam_mode := 0

var _cam_pos := Vector3.ZERO
var _cam_look := Vector3.ZERO
var _cam_x := 0.0
var _snap := true
var _shake := 0.0
var _fov := 62.0
var _tower_t := 0.0
var _loading := false
var _A := TrackSample.new()
var _B := TrackSample.new()
var _ft := 1.0 / 60.0
var _dyn_t := 0.0
var _dyn_hold := 0
var _slow := 0.0                   # seconds of racing that ran late even at the lowest resolution
var _scale := 1.0
var _ui_scale := 1.0
var _focus := true
var _guard := false                # edge swipes are being kept off the steering buttons
var _start_lights: Array[MeshInstance3D] = []
var _lights_n := 0
var _autoplay := {}                # command line: see _args()


func _ready() -> void:
	get_tree().quit_on_go_back = false
	get_tree().auto_accept_quit = false
	RenderingServer.set_default_clear_color(Color.BLACK)
	save = SaveGame.load_from()
	if not SaveGame.exists(): Migrate.run(save)
	if test_build():
		save = SaveGame.all_open(save)
		_note("test build: %d levels, %d bikes, %d weapons open" % [mini(save.cleared + 1, Cfg.TRACKS.size()), save.bikes.count(true), save.weapons.size()])
	_args()
	perks = Cfg.perks_for(save.cleared)
	sel_track = clampi(save.track, 0, mini(save.cleared, Cfg.TRACKS.size() - 1))
	sel_bike = save.bike
	sel_weapon = save.weapon
	lab = TexLab.new()
	add_child(lab)
	lab.open()
	pad = Pad.new()
	pad.auto_gas = save.auto_gas
	pad.tilt = save.tilt
	pad.tilt_sens = save.tilt_sens
	pad.haptics = save.haptics
	add_child(pad)
	sound = Sound.new()
	sound.music_on = save.music
	add_child(sound)
	sound.set_muted(save.muted)
	cam = Camera3D.new()
	cam.cull_mask &= ~Mirror.ONLY
	cam.near = 0.25
	cam.far = 3200.0
	add_child(cam)
	add_child(ui)
	hud = Hud.new()
	hud.visible = false
	hud.pause_pressed.connect(func() -> void: pad.press("pause"))
	hud.cam_pressed.connect(func() -> void: pad.press("cam"))
	ui.add_child(hud)
	touch = TouchPad.new(pad, save)
	touch.visible = false
	ui.add_child(touch)
	menus = Menus.new(self)
	ui.add_child(menus)
	get_viewport().size_changed.connect(_resized)
	_resized()
	DisplayServer.screen_set_keep_on(true)
	_apply_quality()
	load_level(sel_track, _boot_done)


# One line in the log for each change of screen: tools/android/smoke.sh follows the app by them.
func _note(what: String) -> void: print("RIOT ", what)


var boot_s := 0.0                  # from launch to garage


func _boot_done() -> void:
	boot_s = Time.get_ticks_msec() / 1000.0
	if _autoplay.get("hud") == "0": ui.visible = false
	_note("ready after %.1f s: %s on %s, %s tier, version %s (%s)" % [boot_s, RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name(), tier_name, version_name(), version_code()])
	if _autoplay.has("race") or _autoplay.has("bench"):
		if _autoplay.has("bench"): bench(float(_autoplay.bench))
		else:
			await start_race()
			if _autoplay.get("open") == "pause": toggle_pause()
			if _autoplay.get("open") == "results":
				race.on_finish(race.player)
				race.end_t = 0.1
	else:
		to_menu()
		match _autoplay.get("open"):
			"settings": menus.settings()
			"lobby": menus.lobby_open()
			"licences": menus.licences()
			"party":                       # a lobby with company, for the store pictures
				net = Session.new(self, Link.Loop.new(), "host")
				net.players[0].name = "UPAMANYU"
				for q: Array in [["ROHAN", 1], ["MEERA", 2]]: net.players.append({"id": q[1], "peer": -2, "name": q[0], "bike": q[1], "skin": Session.SKINS[q[1]], "ready": true})
				menus.lobby(net)
			"editor": edit_controls()
			"bench": menus.bench_report("Pixel · Android 16\n\nmin 1.0: 60.0 fps")


# For testing from a shell: -- level=4 quality=high race=1 / bench=60 / shot=/tmp/a.png@6.5
func _args() -> void:
	for a in OS.get_cmdline_user_args(): _autoplay[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if _autoplay.has("fresh"): save = SaveGame.new("")
	if _autoplay.has("rich"):
		save.cash = 21500
		save.cleared = 12
		save.best = {"coast": 1, "desert": 2}
		save.weapons = {"chain": true, "bat": true}
	if _autoplay.has("level"):
		save.cleared = maxi(save.cleared, int(_autoplay.level) - 1)
		save.track = int(_autoplay.level) - 1
	if _autoplay.has("quality"): save.quality = _autoplay.quality
	if _autoplay.has("cam"): cam_mode = int(_autoplay.cam)
	if _autoplay.has("bike"):
		save.bike = int(_autoplay.bike)
		save.bikes[save.bike] = true
	if not _autoplay.is_empty(): save.path = ""


func version_code() -> String:
	return FileAccess.get_file_as_string(VERSION_FILE).strip_edges().get_slice(" ", 1) if FileAccess.file_exists(VERSION_FILE) else "dev"


func version_name() -> String:
	return FileAccess.get_file_as_string(VERSION_FILE).strip_edges().get_slice(" ", 0) if FileAccess.file_exists(VERSION_FILE) else ProjectSettings.get_setting("application/config/version")


# Built from a pull request (2.0.14-test15), not a release.
func test_build() -> bool: return "-test" in version_name()


# ----------------------------------------------------- screen and tiers
# One canvas unit is one dp, whatever the phone's pixel density; the insets keep the HUD off notches and rounded corners.
func _resized() -> void:
	var w := get_window()
	var px := Vector2(DisplayServer.window_get_size())
	_ui_scale = 1.0
	if OS.has_feature("mobile"): _ui_scale = clampf(DisplayServer.screen_get_dpi() / 160.0, 1.0, 5.0)
	if _autoplay.has("dpi"): _ui_scale = float(_autoplay.dpi)
	var short := minf(px.x, px.y) / _ui_scale
	if short < 330.0: _ui_scale *= short / 330.0            # very small or zoomed-in displays: keep the menus usable
	elif short > 620.0: _ui_scale *= short / 620.0          # tablets: do not leave everything tiny
	w.content_scale_factor = _ui_scale
	var s := Rect2(DisplayServer.get_display_safe_area())
	var in_ := Vector4.ZERO
	if s.size.x > 0.0 and OS.has_feature("mobile"):
		in_ = Vector4(maxf(0, s.position.x), maxf(0, s.position.y), maxf(0, px.x - s.end.x), maxf(0, px.y - s.end.y)) / _ui_scale
		if in_.x > 0.0: in_.x += 6.0
		if in_.z > 0.0: in_.z += 6.0
	if _autoplay.has("notch"): in_ = Vector4(34, 0, 0, 14)
	hud.safe = in_
	touch.safe = in_
	menus.safe = in_
	if not tier.is_empty():
		_top_scale()
		_set_scale(clampf(_scale, tier.min_scale, tier.scale))
	(func() -> void:
		hud.layout()
		touch.layout()).call_deferred()


func _apply_quality() -> void:
	tier_name = Quality.resolve(save.quality, save.cap if save.cap_for == version_code() else "")
	tier = Quality.tier(tier_name)
	Mats.base = ["FOG_FLAT"] if not tier.normals else []
	var vp := get_viewport()
	vp.msaa_3d = {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X}[tier.msaa]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if tier.fxaa else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.positional_shadow_atlas_size = 0
	RenderingServer.directional_shadow_atlas_set_size(maxi(256, tier.shadow), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(tier.shadow_soft)
	_top_scale()
	_set_scale(tier.scale)
	Engine.max_fps = tier.fps


# Hold the tier's resolution range to its limit in lines on this screen.
func _top_scale() -> void:
	var px := DisplayServer.window_get_size()
	var base: Dictionary = Quality.TIERS[tier_name]
	tier.scale = minf(base.scale, base.max_px / maxf(1.0, minf(px.x, px.y)))
	tier.min_scale = minf(base.min_scale, tier.scale * 0.75)


func _set_scale(s: float) -> void:
	_scale = s
	get_viewport().scaling_3d_scale = s


# Steer the 3D resolution towards the tier's frame rate: drop quickly when frames run long, climb back only with room to spare.
func _adapt(dt: float) -> void:
	_ft = lerpf(_ft, dt, 0.05)
	_dyn_t += dt
	if _dyn_t < 1.2 or not ready_ or race.paused or race.phase != Race.Ph.RACE: return
	_dyn_t = 0.0
	var goal: float = 1.0 / tier.fps
	_slow = _slow + 1.2 if _scale <= tier.min_scale + 0.01 and _ft > goal * 1.2 and bench_run == null else maxf(0.0, _slow - 0.6)
	if _ft > goal * 1.13 and _scale > tier.min_scale:
		_set_scale(maxf(tier.min_scale, _scale - (0.15 if _ft > goal * 1.6 else 0.07)))
		_dyn_hold = 8
	elif _ft < goal * 1.03 and _scale < tier.scale:
		_dyn_hold -= 1
		if _dyn_hold <= 0:
			_set_scale(minf(tier.scale, _scale + 0.05))
			_dyn_hold = 4


# Called on the way out of a race. If that race ran late for long although the resolution was as low as it goes, AUTO takes the next
# tier down and stays there until the game is updated or the setting is changed by hand. A tier chosen by hand is left alone, with a
# word of advice. True if the level has to be built again.
func _ease() -> bool:
	if _slow < 20.0 or net != null or tier_name == "low": return false
	_slow = 0.0
	var down: String = Quality.ORDER[Quality.ORDER.find(tier_name) - 1]
	if save.quality != "auto":
		menus.notice("%s runs late on this phone. %s or AUTO will be smoother." % [tier_name.to_upper(), down.to_upper()])
		return false
	save.cap = down
	save.cap_for = version_code()
	save.store()
	_apply_quality()
	menus.notice("Graphics lowered to %s for a steady frame rate." % down.to_upper())
	return true


# -------------------------------------------------------------- loading
var _lap_t := 0


# Pipelines compiled so far, by the reason they were needed. "draw" ones happen in the middle of a frame: each is a hitch.
static func _pipelines() -> Dictionary:
	var r := RenderingServer
	return {"canvas": r.get_rendering_info(r.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS), "mesh": r.get_rendering_info(r.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH), "surface": r.get_rendering_info(r.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),
		"draw": r.get_rendering_info(r.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW), "special": r.get_rendering_info(r.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)}


func _lap(what: String) -> void:       # -- times=1 prints where loading time goes
	if _autoplay.has("times"): print("%6d ms  +%5d  %s" % [Time.get_ticks_msec(), Time.get_ticks_msec() - _lap_t, what])
	_lap_t = Time.get_ticks_msec()


func load_level(i: int, then: Callable) -> void:
	if _loading: return
	_loading = true
	ready_ = false
	var def := Cfg.make_level(i)
	menus.loading(true, "PAINTING TEXTURES" if not TexLab.has_cache() else "BUILDING " + def.name.to_upper(), 0.05)
	hud.visible = false
	touch.visible = false
	await get_tree().process_frame
	await get_tree().process_frame
	_tear_down()
	_lap("start")
	await World.textures(lab, def, tier)
	lab.close()
	_lap("textures: %d baked, %d from the cache" % [lab.baked, lab.loaded])
	menus.loading(true, "BUILDING " + def.name.to_upper(), 0.3)
	await get_tree().process_frame
	ev = RaceFx.new(self)
	var mp := net.g_mp if net != null and net.stage != "lobby" else {}
	race = Race.new(def, save, sel_bike, ev, Rng.new(int(_autoplay.seed) if _autoplay.has("seed") else randi()), mp)
	race.net = net if not mp.is_empty() else null
	stage = Node3D.new()
	stage.visible = false
	add_child(stage)
	sky = SkyRig.new()
	stage.add_child(sky)
	sky.setup(def, tier)
	sky.on_thunder = func() -> void: sound.shot("thunder", 0.9)
	await get_tree().process_frame
	_lap("race and sky")
	world = World.new()
	stage.add_child(world)
	world.setup(race.track, tier, lab, race)
	menus.loading(true, "", 0.45)
	await get_tree().process_frame
	_lap("world models")
	cast = Cast.new()
	stage.add_child(cast)
	cast.setup(race, tier, world.mats, Cast.build_meshes(world.mats, tier.detail))
	_lap("bikes, riders, cars")
	puffs = Puffs.new()
	stage.add_child(puffs)
	puffs.setup(def, tier)
	rain = null
	if def.rain:
		rain = Rain.new()
		stage.add_child(rain)
		rain.setup(tier, def, sky.gain)
	headlight = null
	if def.night:
		headlight = SpotLight3D.new()
		headlight.light_color = Color("#fff0d8")
		headlight.light_energy = 14.0 * sky.gain
		headlight.spot_range = 110.0
		headlight.spot_angle = 27.0
		headlight.spot_attenuation = 0.72                # a lens throws it far: hay by the roadside must not burn out
		headlight.spot_angle_attenuation = 0.7
		headlight.light_specular = 0.7
		stage.add_child(headlight)
	_stage_extras(def)
	_make_start_lights()
	if sel_weapon != "" and mp.is_empty(): race.player.set_weapon(sel_weapon)
	_lap("effects")
	await _stand_up(race.player.s)
	_lap("scenery")
	menus.loading(true, "WARMING UP THE GRAPHICS", 1.0)
	await get_tree().process_frame
	# draw a few frames behind the curtain so the pipelines are compiled before anyone is looking
	stage.visible = true
	_snap = true
	ready_ = true
	for k in 4: await get_tree().process_frame
	_lap("first frames, pipelines %s" % _pipelines())
	_loading = false
	menus.loading(false)
	then.call()


func _stage_extras(def: Dictionary) -> void:
	chain = ChainRig.new()
	stage.add_child(chain)
	chain.setup(tier, world.mats.solid)
	Grade.apply(sky.env, def, tier, save.grade)
	mirror = null
	if tier.mirror > 0.0 and def.wet:
		mirror = Mirror.new()
		stage.add_child(mirror)
		mirror.setup(tier, sky, world.mats.road)
	beams = null
	if (def.night or def.rain) and tier.beams > 0:
		beams = Beams.new()
		stage.add_child(beams)
		beams.setup(def, tier, lab, sky.gain)
	glare = null
	if def.night or def.rain:
		glare = Glare.new()
		stage.add_child(glare)
		glare.setup(def, tier, sky.gain, world.mats)
	if Mist.wanted(sky.look, tier):
		var mist := Mist.new()
		stage.add_child(mist)
		mist.setup(sky.look, tier, lab)
	post = Post.new()
	stage.add_child(post)
	post.setup(tier, save.grade, sky)


# Bring the scenery round `s` up completely before showing it.
func _stand_up(s: float) -> void:
	world.start(s)
	var t0 := Time.get_ticks_msec()
	while world.progress() < 1.0 and Time.get_ticks_msec() - t0 < 30000:
		world.update(s, cam.position)
		menus.loading(true, "", 0.45 + 0.5 * world.progress()) if _loading else null
		await get_tree().process_frame
	world.loading = false


func _tear_down() -> void:
	_start_lights.clear()
	if stage != null:
		world.clear()
		stage.queue_free()
	stage = null
	race = null


# Five red lamps under the start gantry.
func _make_start_lights() -> void:
	race.track.sample(Track.START_S + 45.0, _A)
	var f := Vector3(_A.tx, 0, _A.tz).normalized()
	var r := Vector3(-f.z, 0, f.x)
	var c := _A.pos() - f * 0.66 + Vector3(0, 5.55, 0)
	for k in 5:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.5, 0.5)
		q.material = Mats.make("lamp", [], {"col": Vector3(0.09, 0.012, 0.012)})
		mi.mesh = q
		stage.add_child(mi)
		mi.look_at_from_position(c + r * ((k - 2) * 0.64), c + r * ((k - 2) * 0.64) + f, Vector3.UP)
		_start_lights.append(mi)


func start_lights(n: int) -> void:
	for k in _start_lights.size(): ((_start_lights[k].mesh as QuadMesh).material as ShaderMaterial).set_shader_parameter("col", Vector3(2.0, 0.16, 0.07) if k < n else Vector3(0.09, 0.012, 0.012))


func rig(b: Biker) -> Cast.Rig:
	for g in cast.rigs: if g.b == b: return g
	return null


func mirror_draws() -> int: return mirror.draws() if mirror != null else 0


# ---------------------------------------------------------------- garage
func to_menu() -> void:
	race.phase = Race.Ph.MENU
	race.paused = false
	race.grid_reset()
	race.player.set_weapon(sel_weapon)
	race.apply_bike(sel_bike)
	cast.recolour()
	hud.visible = false
	hud.lights(-1)
	start_lights(0)
	touch.visible = false
	menus.close()
	menus.garage()
	_note("garage")
	sound.idle()
	sound.set_music(0.5)
	pad.release_all()
	_snap = true
	world.update(race.player.s, cam.position)


func select_track(i: int) -> void:
	if i == sel_track or _loading or race.phase != Race.Ph.MENU or net != null: return
	if i > save.cleared:
		sound.shot("deny")
		return
	sel_track = i
	save.track = i
	save.store()
	load_level(i, to_menu)


func select_bike(i: int) -> void:
	sel_bike = i
	if save.bikes[i]:
		save.bike = i
		save.store()
	race.apply_bike(i)
	cast.recolour()
	menus.garage()


func select_weapon(id: String) -> void:
	sel_weapon = id
	if id == "" or save.weapons.get(id, false):
		save.weapon = id
		save.store()
	race.player.set_weapon(id)            # show it in the rider's hand
	menus.garage()


# What the big button does right now: buy the selected bike or weapon, or (empty) race.
func offer() -> Dictionary:
	var b: Dictionary = Cfg.BIKES[sel_bike]
	if not save.bikes[sel_bike]: return {"kind": "bike", "name": b.name, "price": b.price, "locked": Menus._perk_level("bike", b.id) if b.get("perk", false) and not perks.bikes.has(b.id) else 0}
	if sel_weapon != "" and not save.weapons.get(sel_weapon, false):
		var w: Dictionary = Cfg.WEAPONS[sel_weapon]
		return {"kind": "weapon", "name": w.name, "price": w.price, "locked": 0 if perks.weapons.has(sel_weapon) else w.unlock}
	return {}


func press_start() -> void:
	if not ready_ or race.phase != Race.Ph.MENU: return
	var o := offer()
	if not o.is_empty():
		if o.locked or save.cash < o.price:
			sound.shot("deny")
			return
		save.cash -= int(o.price)
		if o.kind == "bike":
			save.bikes[sel_bike] = true
			save.bike = sel_bike
		else:
			save.weapons[sel_weapon] = true
			save.weapon = sel_weapon
		save.store()
		sound.shot("cash")
		menus.garage()
		return
	if net != null: return
	start_race()


func set_quality(q: String) -> void:
	if _loading or race.phase != Race.Ph.MENU: return
	save.quality = q
	save.cap = ""
	save.store()
	_apply_quality()
	load_level(sel_track, to_menu)


func cycle_quality() -> void: set_quality(Quality.ORDER[(Quality.ORDER.find(save.quality) + 1) % Quality.ORDER.size()])


func toggle_sound() -> void:
	save.muted = not save.muted
	sound.set_muted(save.muted)
	save.store()


func toggle_music() -> void:
	save.music = not save.music
	sound.music_on = save.music
	sound.set_music(0.5)
	save.store()


func toggle_auto_gas() -> void:
	save.auto_gas = not save.auto_gas
	pad.auto_gas = save.auto_gas
	save.store()
	touch.layout()


func set_tilt(on: bool) -> void:
	save.tilt = on
	pad.tilt = on
	save.store()
	touch.layout()


func set_tilt_sens(x: float) -> void:
	save.tilt_sens = x
	pad.tilt_sens = x
	save.store()


func set_haptics(on: bool) -> void:
	save.haptics = on
	pad.haptics = on
	save.store()
	pad.buzz(40, 0.7)


func set_reduced(on: bool) -> void:
	save.reduced = on
	save.store()


func set_grade(on: bool) -> void:
	save.grade = on
	save.store()
	Grade.apply(sky.env, race.def, tier, on)
	post.set_grade(on)


func edit_controls() -> void:
	var was := menus.sheet()
	var g := menus.garage_open()
	menus.close()
	menus.garage_hide()
	hud.visible = false
	touch.visible = true
	touch.layout()
	var ed := touch.editor(func() -> void:
		touch.visible = was == "pause" and _touch_on()
		hud.visible = was == "pause"
		if was == "pause": menus.pause(_pause_text(), not race.mp.is_empty())
		elif g or was == "settings": menus.garage())
	ui.add_child(ed)


# ------------------------------------------------------------------ race
func _touch_on() -> bool: return (pad.has_touch or _autoplay.has("touch")) and not pad.active_pad and bench_run == null


func start_race() -> void:
	menus.garage_hide()
	menus.close()
	perks = Cfg.perks_for(save.cleared)
	race.perks = perks
	var far := absf(world._s - Track.START_S) > 400.0
	race.sel_bike = sel_bike
	race.start()
	cast.recolour()
	puffs.clear()
	if far:
		menus.loading(true, "BACK TO THE GRID", 0.4)
		stage.visible = false
		ready_ = false
		await _stand_up(race.player.s)
		ready_ = true
		stage.visible = true
		menus.loading(false)
	if _autoplay.has("ff"): await _fast_forward(float(_autoplay.ff))
	hud.visible = true
	hud.begin(race.rivals.size() + 1)
	_note("race")
	touch.let_go()
	touch.visible = _touch_on()
	touch.layout()
	sound.set_music(0.2)
	pad.release_all()
	_snap = true
	_slow = 0.0
	if _autoplay.has("survey"): _survey(int(_autoplay.survey))


func retry() -> void:
	if net != null:
		if net.host: net.start()
		return
	race.paused = false
	start_race()


func next_level() -> void:
	if net != null or sel_track >= Cfg.TRACKS.size() - 1 or sel_track + 1 > save.cleared:
		leave_results()
		return
	menus.close()
	sel_track += 1
	save.track = sel_track
	save.store()
	_ease()
	load_level(sel_track, start_race)


func leave_results() -> void:
	if net != null:
		mp_close()
		return
	if _ease():
		menus.close()
		load_level(sel_track, to_menu)
		return
	var far := absf(world._s - Track.START_S) > 400.0
	if far:
		menus.close()
		menus.loading(true, "BACK TO THE GARAGE", 0.4)
		stage.visible = false
		ready_ = false
		race.grid_reset()
		await _stand_up(Track.START_S)
		ready_ = true
		stage.visible = true
		menus.loading(false)
	to_menu()


func quit_race() -> void:
	if net != null: mp_close()
	else:
		race.paused = false
		leave_results()


func _pause_text() -> String:
	return "The race carries on for everyone else." if not race.mp.is_empty() else "%s · %.1f km in" % [race.def.name, race.player.s / 1000.0]


func toggle_pause() -> void:
	if race == null or race.phase not in [Race.Ph.RACE, Race.Ph.COUNTDOWN]: return
	if bench_run != null:
		_bench_stop()
		return
	touch.let_go()
	if not race.mp.is_empty():                # a shared race cannot stop: the sheet only offers a way out
		if menus.sheet() == "pause": menus.close()
		else: menus.pause(_pause_text(), true)
		return
	race.paused = not race.paused
	if race.paused:
		_note("paused")
		menus.pause(_pause_text(), false)
		sound.idle()
		touch.visible = false
	else:
		menus.close()
		touch.visible = _touch_on()


func show_results(r: Dictionary) -> void:
	perks = race.perks
	hud.visible = false
	touch.visible = false
	touch.let_go()
	sound.idle()
	sound.set_music(0.45)
	if bench_run != null: return               # the test just goes round again
	_note("results: %s, %s" % [r.title, U.clock(race.race_t)])
	menus.results(r)


# ------------------------------------------------------ performance test
func bench(seconds: float) -> void:
	menus.close()
	bench_run = Bench.new(self, seconds)
	save.path = "" if save.path == "" else save.path
	start_race()


func _bench_stop() -> void:
	var b := bench_run
	bench_run = null
	race.phase = Race.Ph.MENU
	hud.visible = false
	sound.idle()
	menus.bench_report(b.finish())
	if _autoplay.has("bench"): leave()


# ----------------------------------------------------------- multiplayer
func can_multiplayer() -> bool: return Engine.has_singleton("RiotLink") and Engine.get_singleton("RiotLink").btAvailable()


func mp_open(role: String) -> void:
	mp_close(true)
	net = Session.new(self, Link.Bt.new(), role)
	menus.lobby(net)


func mp_lobby() -> void: if menus.sheet() == "lobby" or (race != null and race.phase == Race.Ph.MENU): menus.lobby(net)
func say(text: String, kind: String) -> void: hud.message(text, kind)


func mp_close(quiet := false) -> void:
	if net != null: net.close()
	var was := race != null and not race.mp.is_empty()
	net = null
	if quiet: return
	menus.close()
	if was: load_level(sel_track, to_menu)
	else: menus.garage()


# Host's order to load a level with a given roster; every phone builds the same world from it.
func mp_load(cfg: Dictionary, done: Callable) -> void:
	net.g_mp = {"roster": cfg.roster, "myId": cfg.myId, "host": cfg.host, "live": false, "t0": 0.0, "level": cfg.level}
	sel_track = cfg.level
	menus.close()
	menus.garage_hide()
	load_level(cfg.level, func() -> void:
		race.phase = Race.Ph.MENU
		menus.loading(true, "WAITING FOR THE OTHER RIDERS", 1.0)
		done.call())


# Everyone is loaded: the lights start at t0 on the shared clock.
func mp_go(t0: float) -> void:
	if race == null or race.mp.is_empty(): return
	race.mp.t0 = t0
	race.mp.live = true
	menus.loading(false)
	start_race()


# The session is over: the host left or the link dropped.
func mp_ended(text: String) -> void:
	var was := race != null and not race.mp.is_empty()
	net = null
	menus.close()
	menus.loading(false)
	if was:
		sel_track = mini(sel_track, save.cleared)
		load_level(sel_track, func() -> void:
			to_menu()
			menus.notice(text))
	else:
		menus.garage()
		menus.notice(text)


# ----------------------------------------------------------------- frame
func shake(a: float) -> void: _shake = maxf(_shake, a)


func _process(dt: float) -> void:
	var rdt := clampf(dt, 0.001, 0.05)
	if net != null: net.update()
	pad.update(rdt)
	if not ready_ or race == null: return
	_actions()
	if race == null or not ready_: return
	var ctl := pad.ctl
	if bench_run != null: ctl = bench_run.drive()
	elif _autoplay.has("race"): ctl = Bench.ride(race, race.player, pad.ctl)
	var sdt := race.real_step(rdt, ctl)
	if bench_run != null:
		if race.phase == Race.Ph.RESULTS: start_race()
		if bench_run.frame():
			_bench_stop()
			return
	if not ready_: return
	var p := race.player
	var menu := race.phase == Race.Ph.MENU
	cast.first_person = cam_mode == 1 and race.phase in [Race.Ph.RACE, Race.Ph.COUNTDOWN]
	cast.update(sdt, cam.position, menu)
	_camera(rdt)
	_emit(sdt)
	race.track.sample(p.s, _A)
	sky.weather(p.s, _A.y, sdt)
	sky.eye(cam.position.y)
	sky.update(sdt)
	var wetness := sky.rain(p.s)
	if rain != null: rain.update(sdt, cam.position, wetness, world, p.s, headlight)
	if race.def.wet:
		world.mats.road.set_shader_parameter("wet", minf(1.0, 0.55 + 0.5 * maxf(wetness, 0.4)))
		world.mats.road.set_shader_parameter("raining", wetness)
		if world.mats.has("glint"): world.mats.glint.set_shader_parameter("wet", minf(1.0, 0.55 + 0.5 * wetness))
		for m: String in ["solid", "rider", "prop", "welded"]: if world.mats.has(m): world.mats[m].set_shader_parameter("u_wet", minf(1.0, 0.45 + 0.6 * wetness))
	world.update(p.s, cam.position)
	puffs.update(sdt)
	_extras(rdt, sdt)
	if race.phase in [Race.Ph.RACE, Race.Ph.COUNTDOWN, Race.Ph.ENDING]: _race_ui(rdt)
	elif race.phase == Race.Ph.RESULTS and not race.mp.is_empty():
		_tower_t -= rdt
		if _tower_t <= 0.0:
			_tower_t = 0.5
			menus.results_class(race.classification())
	if touch.visible != _guard:
		_guard = touch.visible
		Thermal.guard_edges(_guard)
	_adapt(dt)
	_test_hooks(rdt)


func _extras(_rdt: float, sdt: float) -> void:
	var p := race.player
	chain.pick(cast)
	chain.update(sdt, cast)
	if mirror != null: mirror.update(cam, race.track, p.s, _scale, sky)
	if glare != null: glare.update(cam.position, cast)
	if beams != null: beams.update(cam.position, -cam.global_basis.z, world, cast, cast.first_person)
	var riding := race.phase in [Race.Ph.RACE, Race.Ph.COUNTDOWN] and p.state == Biker.St.RIDE and not save.reduced
	var sf := clampf(p.v / 80.0, 0.0, 1.0)
	post.update(cam, race.track, p, cast.me, clampf(sf * sf * 0.55 + (0.3 if p.nitro_on else 0.0), 0.0, 0.9) * 0.066 if riding else 0.0, hurt, 0.0 if save.reduced else sky.rain(p.s))


func _actions() -> void:
	for a in pad.take():
		if a == "pause":
			if race.phase in [Race.Ph.RACE, Race.Ph.COUNTDOWN]: toggle_pause()
		elif a == "cam": cam_mode = (cam_mode + 1) % 2
		elif race.phase == Race.Ph.RACE and not race.paused: race.player_attack(a == "kick", pad.ctl.steer)


func _race_ui(dt: float) -> void:
	hud.update(_hud_state())
	_tower_t -= dt
	if _tower_t <= 0.0:
		_tower_t = 0.2
		hud.tower(race.intervals())
	if race.paused or race.phase == Race.Ph.ENDING: return
	var p := race.player
	var on := p.state == Biker.St.RIDE
	var sk := 1.0 if on and ((p.braking and p.v > 12.0) or p.sliding) else clampf(p.v / 30.0, 0.0, 0.5) if on and absf(p.x) > Track.RH + 0.3 else 0.0
	sound.drive(_rpm, (1.0 if pad.ctl.throttle > 0.0 else 0.15) if on else 0.0, clampf(p.v / 80.0, 0.0, 1.0), sk, p.scrape, race.cop_dist, 1.0 if race.def.rain else 0.0, 1.0 if race.in_zone(p.s if on else p.rs) else 0.0)


var _rpm := 0.3


func _hud_state() -> Dictionary:
	var p := race.player
	var fin := race.track.finish
	var dots: Array[Vector2] = []
	for r in race.rivals: dots.append(Vector2(clampf(r.s / fin, 0, 1), 0))
	for c in race.cops: dots.append(Vector2(-1.0 if c.out else clampf(c.s / fin, 0, 1), 1))
	var target: Variant = null
	var bd := 9.0
	for q in race.bikers:
		if q == p or q.out or q.state != Biker.St.RIDE: continue
		var d := absf(q.s - p.s) + absf(q.x - p.x)
		if d < bd:
			bd = d
			target = {"name": (q.name + (" · " + Cfg.WEAPONS[q.weapon].name if q.weapon != "" else "")).to_upper(), "hp": q.health / q.max_health}
	var tops := [0.2, 0.36, 0.53, 0.7, 0.86, 1.3]
	var f := p.v / p.vmax
	var gear := 0
	while gear < 5 and f > tops[gear]: gear += 1
	var lo: float = tops[gear - 1] if gear else 0.0
	_rpm = clampf(0.28 + 0.72 * (f - lo) / (tops[gear] - lo), 0.0, 1.0)
	return {"pos": race.rank(), "progress": clampf(p.s / fin, 0, 1), "dots": dots, "dist": minf(p.s, fin), "total_km": "%.1f" % (fin / 1000.0), "time": race.race_t, "cash": race.race_cash, "hp": p.health / p.max_health,
		"bike": 1.0 - p.dmg / 100.0, "weapon": Cfg.WEAPONS[p.weapon].name.to_upper() if p.weapon != "" else "FISTS", "target": target, "speed": p.v * 3.6, "rpm": _rpm, "gear": gear + 1, "nitro": p.nitro,
		"cop": race.cop_dist >= 0.0 and race.cop_dist < 260.0, "draft": p.draft > 0.3 and p.state == Biker.St.RIDE}


# Dust off the verge, spray off wet tarmac, tyre smoke and nitro flames.
func _emit(dt: float) -> void:
	if dt <= 0.0 or race.phase == Race.Ph.MENU: return
	var p := race.player
	var city: bool = race.def.city
	var wet: bool = race.def.wet
	for g in cast.rigs:
		var b := g.b
		if b.out or b.state != Biker.St.RIDE or b.v < 6.0 or absf(b.s - p.s) > 170.0: continue
		var f := g.root.basis.z
		var tail := g.root.origin - f * 0.8
		var v := f * b.v
		var n := b.v * dt
		if absf(b.x) > Track.RH + 0.3 and not city:
			if randf() < n * 0.5: puffs.dust_puff(tail, v)
		elif wet and randf() < n * 0.42: puffs.spray(tail, v)
		if b.is_player and ((b.braking and b.v > 22.0) or b.sliding) and randf() < 0.4: puffs.smoke(tail, v, 0.8, 0.2)
		if b.nitro_on: puffs.flame(g.tilt * Vector3(-0.2, 0.42, -1.05), v - f * 9.0)
	if wet:
		for c in race.traffic.cars:
			if not c.active or absf(c.s - p.s) > 200.0 or randf() > absf(c.v) * dt * 0.5: continue
			var t := cast.car_xf(c)
			puffs.spray(t * Vector3(0.8 if randf() < 0.5 else -0.8, 0, -c.half_l), t.basis.z * absf(c.v))


# ---------------------------------------------------------------- camera
# How far to aim below the bike in the garage, so that it shows above the shelves.
func _menu_drop() -> float:
	var v := get_viewport().get_visible_rect().size
	return 0.95 if v.y > v.x else 0.55 if v.y <= 520.0 else 0.0


func _camera(dt: float) -> void:
	var p := race.player
	var tr := race.track
	var me := cast.me
	var P := me.root.origin
	var sf := clampf(p.v / 80.0, 0.0, 1.0)
	var calm := save.reduced
	var k := 30.0
	var roll := 0.0
	var fov_t := 60.0
	var tp: Vector3
	var tl: Vector3
	var ph := race.phase
	var on := p.state == Biker.St.RIDE
	if ph in [Race.Ph.MENU, Race.Ph.ENDING, Race.Ph.RESULTS]:
		var menu := ph == Race.Ph.MENU
		orbit += dt * (0.16 if menu else 0.3)
		var rad := 5.4 if menu else 6.6
		tl = P + Vector3(0, 0.85, 0) if on or menu else me.rider * Vector3(0, 0.9, 0)
		tp = tl + Vector3(sin(orbit) * rad, 0.75 + sin(orbit * 0.7) * 0.35, cos(orbit) * rad)
		if menu: tl.y -= _menu_drop()
		k = 8.0 if menu else 3.0
		fov_t = 50.0
	elif not on:
		var R := me.rider * Vector3(0, 0.9, 0)
		tr.sample(p.rs - 7.5, _A)
		tp = _A.pos(0) + _A.right() * (p.rx + 2.2)
		tp.y = maxf(R.y + 1.8, _A.y + 2.0)
		tl = R + Vector3(0, 0.2, 0)
		k = 4.5
		fov_t = 55.0
	elif cam_mode == 1:
		tr.sample(p.s, _A)
		var eye := lerpf(1.52, 1.38, me.tuck)
		var side := sin(p.lean) * eye
		tp = P + _A.right() * side + _A.fwd() * 0.2 + Vector3(0, eye * cos(p.lean), 0)
		tr.sample(p.s + 30.0, _B)
		tl = _B.pos(0) + _B.right() * p.x + Vector3(0, 0.9, 0)
		roll = -p.lean * (0.55 if not calm else 0.2)
		k = 60.0
		fov_t = 72.0 + (sf * 12.0 + (8.0 if p.nitro_on else 0.0)) * (0.35 if calm else 1.0)
	else:
		var back := lerpf(3.9, 4.7, sf)
		var up := lerpf(1.95, 1.75, sf)
		_cam_x = U.damp(_cam_x, p.x, 6.0, dt)
		tr.sample(p.s - back, _A)
		tp = Vector3(_A.x + _A.rx * _cam_x * 0.94, _A.y + up + p.air * 0.6, _A.z + _A.rz * _cam_x * 0.94)
		tr.sample(p.s + 13.0, _B)
		tl = Vector3(_B.x + _B.rx * p.x * 0.88, _B.y + 1.05 + p.air * 0.3, _B.z + _B.rz * p.x * 0.88)
		roll = -p.lean * (0.2 if not calm else 0.06)
		fov_t = 58.0 + (sf * 14.0 + (9.0 if p.nitro_on else 0.0)) * (0.35 if calm else 1.0)
		if ph == Race.Ph.COUNTDOWN: k = 3.0
	if _snap:
		_cam_pos = tp
		_cam_look = tl
		_cam_x = p.x
		_snap = false
	else:
		_cam_pos = _cam_pos.lerp(tp, 1.0 - exp(-k * dt))
		_cam_look = _cam_look.lerp(tl, 1.0 - exp(-k * 1.3 * dt))
	# rumble and impact shake
	_shake = U.damp(_shake, 0.0, 5.0, dt)
	hurt = U.damp(hurt, 0.0, 3.5, dt)
	var off := 0.3 if on and absf(p.x) > Track.RH + 0.3 and p.v > 8.0 else 0.0
	var sh := (_shake + off + (sf * sf * 0.1 if ph == Race.Ph.RACE else 0.0)) * (0.15 if calm else 1.0)
	if race.paused: sh = 0.0
	cam.position = _cam_pos + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * (sh * 0.22)
	if cam.position.distance_squared_to(_cam_look) > 0.01: cam.look_at(_cam_look)
	cam.rotate_object_local(Vector3.BACK, roll + (randf() - 0.5) * sh * 0.012)
	_fov = U.damp(_fov, fov_t, 4.0, dt)
	var vs := get_viewport().get_visible_rect().size
	var asp := vs.x / maxf(vs.y, 1.0)
	cam.fov = _fov if asp >= 1.25 else clampf(rad_to_deg(2.0 * atan(tan(deg_to_rad((_fov + 2.0) * 0.5)) / maxf(asp, 0.4) * 0.72)), _fov, 104.0)
	if headlight != null:
		tr.sample(p.s, _A)
		var o := P + _A.fwd() * 0.9 + Vector3(0, 0.95, 0)
		tr.sample(p.s + 34.0, _B)
		headlight.look_at_from_position(o, _B.pos(0) + _B.right() * p.x - Vector3(0, 0.4, 0))
		headlight.visible = on


# ------------------------------------------------------------- lifecycle
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST: _back()
		NOTIFICATION_WM_CLOSE_REQUEST: leave()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT: _lose_focus()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			_focus = true
			if sound != null: AudioServer.set_bus_mute(0, sound.muted)


func _lose_focus() -> void:
	if not _focus or bench_run != null: return
	_focus = false
	if pad != null: pad.release_all()
	if touch != null: touch.let_go()
	AudioServer.set_bus_mute(0, true)
	if ready_ and race != null and race.mp.is_empty() and not race.paused and race.phase in [Race.Ph.RACE, Race.Ph.COUNTDOWN]: toggle_pause()
	if save != null: save.store()


# Android's back button: closes what is open, pauses a race, leaves a paused one, and only then leaves the game.
func _back() -> void:
	if touch != null and touch.editing:
		touch.finish.call()
		return
	if _loading or race == null: return
	match menus.sheet():
		"lobby":
			if net != null: mp_close()
			else: menus.close()
			return
		"licences":
			menus.settings()
			return
		"settings", "bench":
			menus.close()
			menus.garage()
			return
		"pause":
			quit_race()
			return
		"results":
			leave_results()
			return
	if race.phase in [Race.Ph.RACE, Race.Ph.COUNTDOWN]: toggle_pause()
	elif race.phase in [Race.Ph.ENDING, Race.Ph.RESULTS]: quit_race()
	else: leave()


# On a phone the game goes to the background, as launcher apps do. Elsewhere it quits, but not before the engine's queue of
# low-priority jobs (shaders being compiled, mostly) is empty: Godot 4.8 never gets out of its shutdown while that has entries.
func leave(code := 0) -> void:
	if save != null: save.store()
	if Engine.has_singleton("RiotLink"):
		Engine.get_singleton("RiotLink").toBackground()
		return
	if stage != null: stage.visible = false
	for i in 2: await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(WorkerThreadPool.add_task(func() -> void: pass, false, "drain"))
	get_tree().quit(code)


# ------------------------------------------------- automatic screenshots
var _shot_t := 0.0


# Ride `sec` seconds without drawing them, then bring the scenery up at the new place.
func _fast_forward(sec: float) -> void:
	ready_ = false
	if _autoplay.has("weapon"): race.player.set_weapon(_autoplay.weapon)
	for i in int(sec * 60.0):
		if race.phase not in [Race.Ph.RACE, Race.Ph.COUNTDOWN]: break
		race.real_step(1.0 / 60.0, Bench.ride(race, race.player, pad.ctl))
		race.player.health = race.player.max_health
	if _autoplay.has("attack"): race.player_attack(_autoplay.attack == "kick")
	hurt = 0.0
	_shake = 0.0
	cast.update(0.016, cam.position, false)
	world.loading = true
	await _stand_up(race.player.s)
	ready_ = true


# What a frame costs at `n` places along the level. Draw calls and triangles are the same on every machine.
func _survey(n: int) -> void:
	var vp := get_viewport().get_viewport_rid()
	var d: Array = []
	var p: Array = []
	for i in n:
		await _fast_forward(5.0)
		if race.phase != Race.Ph.RACE: break
		for k in 2: await RenderingServer.frame_post_draw
		var mv: RID = mirror.get_viewport_rid() if mirror_draws() > 0 else RID()
		var sum := func(what: int) -> int: return RenderingServer.viewport_get_render_info(vp, 0, what) + RenderingServer.viewport_get_render_info(vp, 1, what) + (RenderingServer.viewport_get_render_info(mv, 0, what) if mv.is_valid() else 0)
		d.append(sum.call(2))
		p.append(sum.call(1))
	var mean := func(a: Array) -> int: return a.reduce(func(x: int, y: int) -> int: return x + y, 0) / maxi(1, a.size())
	print("SURVEY %s level %d: %d places, draws %d..%d (mean %d), triangles %dk..%dk (mean %dk), video %d MB" % [tier_name, race.track.def.level, d.size(), d.min(), d.max(), mean.call(d), p.min() / 1000, p.max() / 1000, mean.call(p) / 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
	leave()


func _test_hooks(dt: float) -> void:
	if not _autoplay.has("shot"): return
	if race.phase == Race.Ph.RACE or not _autoplay.has("race") or _autoplay.has("open"): _shot_t += dt
	var list: PackedStringArray = _autoplay.shot.split(",")
	for q in list:
		var at := float(q.get_slice("@", 1))
		if _shot_t >= at and not _autoplay.has("done" + q):
			_autoplay["done" + q] = true
			_grab(q.get_slice("@", 0), q == list[-1])


func _grab(path: String, last: bool) -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	if path.ends_with(".jpg"): im.save_jpg(path, 0.93)
	else: im.save_png(path)
	var vp := get_viewport().get_viewport_rid()
	print("%s draws %d + shadow %d, prims %d, s %.0f v %.0f" % [path, RenderingServer.viewport_get_render_info(vp, 0, 2), RenderingServer.viewport_get_render_info(vp, 1, 2), RenderingServer.viewport_get_render_info(vp, 0, 1), race.player.s, race.player.v])
	if _autoplay.has("times"): print("pipelines compiled: ", _pipelines())
	if last: leave()
