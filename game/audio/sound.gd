# Plays the synthesised sounds: looping beds whose level and pitch follow the race, and a small pool of voices for one-shots.
class_name Sound
extends Node

const LOOPS := ["engine0", "engine1", "wind", "skid", "scrape", "rain", "crowd", "siren", "music"]
const SHOTS := ["punch0", "punch1", "whoosh", "pass", "horn", "crash", "thud", "nitro", "beep0", "beep1", "click", "deny", "slash", "chain", "cash", "win", "lose", "thunder"]

var muted := false
var music_on := true
var ready_ := false

var _wav := {}
var _loop := {}                       # name -> AudioStreamPlayer
var _lv := {}                         # current and wanted linear level of each loop
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _task := -1
var _raw := {}
var _t := 0.0
var _music := 0.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.6
	AudioServer.add_bus_effect(0, lim)
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_voices.append(p)
	_task = WorkerThreadPool.add_task(_render, false, "sound")


# From the cache if it is there, otherwise synthesised now. Runs off the main thread; the menu is silent until it is done.
func _render() -> void:
	var dir := "%s/s%d" % [U.cache_dir(), Synth.VERSION]
	DirAccess.make_dir_recursive_absolute(dir)
	for n: String in SHOTS + LOOPS:
		var f := "%s/%s.pcm" % [dir, n]
		var b := FileAccess.get_file_as_bytes(f) if FileAccess.file_exists(f) else PackedByteArray()
		if b.is_empty():
			b = Synth.render(n).wav()
			var o := FileAccess.open(f, FileAccess.WRITE)
			if o: o.store_buffer(b)
		_raw[n] = b


func _process(dt: float) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task): return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_build()
	if not ready_: return
	_t += dt
	for n: String in _loop:
		var l: Array = _lv[n]
		if absf(l[0] - l[1]) < 0.0005 and l[1] == 0.0:
			var p0: AudioStreamPlayer = _loop[n]
			if not p0.stream_paused: p0.stream_paused = true
			continue
		l[0] = lerpf(l[0], l[1], 1.0 - exp(-dt / l[2]))
		var p: AudioStreamPlayer = _loop[n]
		if p.stream_paused: p.stream_paused = false
		p.volume_linear = l[0]


# Samples added behind every sound. The mixer reads a little past the last one, and on Android a big buffer can end right
# at a guard page: without this the app dies when the music first comes round to its start.
const PAD := 64


func _build() -> void:
	for n: String in _raw:
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = Synth.RATE
		w.data = _raw[n] + (_raw[n].slice(0, PAD * 2) if n in LOOPS else _silence())
		if n in LOOPS:
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_end = _raw[n].size() / 2
			var p := AudioStreamPlayer.new()
			p.stream = w
			p.volume_linear = 0.0
			add_child(p)
			p.play()
			p.stream_paused = true
			_loop[n] = p
			_lv[n] = [0.0, 0.0, 0.08]
		_wav[n] = w
	_raw.clear()
	ready_ = true
	set_music(_music)


static func _silence() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(PAD * 2)
	return b


func set_muted(m: bool) -> void:
	muted = m
	AudioServer.set_bus_mute(0, m)


func _want(n: String, v: float, tau := 0.08) -> void:
	if _lv.has(n):
		_lv[n][1] = v
		_lv[n][2] = tau


func shot(n: String, vol := 1.0, pitch := 1.0) -> void:
	if muted or not _wav.has(n): return
	var p := _voices[_next]
	_next = (_next + 1) % _voices.size()
	p.stream = _wav[n]
	p.volume_linear = vol * 0.8
	p.pitch_scale = pitch
	p.play()


func click() -> void: shot("click")


# Every frame while racing.
func drive(rpm: float, throttle: float, speed: float, skid: float, scrape: float, siren: float, rain: float, crowd: float) -> void:
	if not ready_: return
	var pitch := (42.0 + rpm * 150.0) / 100.0
	for n: String in ["engine0", "engine1"]: _loop[n].pitch_scale = pitch
	var g := 0.1 + throttle * 0.12 + rpm * 0.06
	var bright := clampf(rpm * 0.75 + throttle * 0.35 - 0.1, 0.0, 1.0)
	_want("engine0", g * 1.25 * sqrt(1.0 - bright), 0.05)
	_want("engine1", g * 0.95 * sqrt(bright), 0.05)
	_loop.wind.pitch_scale = (350.0 + speed * 1300.0) / 500.0
	_want("wind", speed * speed * 0.5, 0.1)
	_want("skid", skid * 0.25, 0.04)
	_want("scrape", scrape * 0.3, 0.03)
	_want("rain", rain * (0.07 + speed * 0.05), 0.3)
	_want("crowd", crowd * (0.13 + 0.05 * sin(_t * 2.3) + 0.03 * sin(_t * 7.1)), 0.25)
	var sv := 0.0 if siren < 0.0 else clampf(1.0 - siren / 160.0, 0.0, 1.0)
	_want("siren", sv * sv * 0.12, 0.1)


func idle() -> void:
	for n: String in LOOPS: if n != "music": _want(n, 0.0, 0.15)


func set_music(level: float) -> void:
	_music = level
	_want("music", level * 0.8 if music_on else 0.0, 0.4)
