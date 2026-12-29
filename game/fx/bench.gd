# The performance test: rides by itself for as long as it is told to and records what a phone does about it. Results go to
# user://bench, to the log (lines tagged RIOTBENCH, so `adb logcat -s godot | grep RIOTBENCH` finds them) and to the screen.
class_name Bench
extends RefCounted

const DIR := "user://bench"

var m: Main
var total := 600.0
var t := 0.0
var ctl := Controls.new()
var rows: Array = []                 # one per minute
var _ft := PackedFloat32Array()
var _all := PackedFloat32Array()
var _draws := PackedInt32Array()
var _gpu := 0.0
var _cpu := 0.0
var _n := 0
var _next := 0.0
var _info := {}
var _last := 0
var _mem := 0.0


func _init(main: Main, seconds: float) -> void:
	m = main
	total = seconds
	_next = minf(60.0, seconds / 4.0)
	var hz := DisplayServer.screen_get_refresh_rate()
	_info = {"device": OS.get_model_name(), "os": OS.get_name() + " " + OS.get_version(), "gpu": RenderingServer.get_video_adapter_name(), "api": RenderingServer.get_video_adapter_api_version(), "driver": RenderingServer.get_current_rendering_method(),
		"tier": m.tier_name, "level": Cfg.TRACKS[m.sel_track].name, "window": str(DisplayServer.window_get_size()), "refresh": snappedf(hz, 0.1) if is_finite(hz) else 0.0, "version": m.version_code(), "boot_s": snappedf(m.boot_s, 0.1), "start": Thermal.read(), "date": Time.get_datetime_string_from_system()}
	RenderingServer.viewport_set_measure_render_time(m.get_viewport().get_viewport_rid(), true)
	print("RIOTBENCH start ", JSON.stringify(_info))


# Every frame; true when the test is over.
func frame() -> bool:
	var now := Time.get_ticks_usec()
	if _last > 0:
		var ms := (now - _last) / 1000.0
		_ft.append(ms)
		t += ms / 1000.0
	_last = now
	var vp := m.get_viewport().get_viewport_rid()
	_draws.append(RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		+ RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME) + m.mirror_draws())
	_gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	_cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	_n += 1
	if t >= _next:
		_row()
		_next += 60.0 if total > 120.0 else total / 4.0
	return t >= total


static func pct(a: PackedFloat32Array, p: float) -> float: return a[clampi(int(a.size() * p), 0, a.size() - 1)] if a.size() > 0 else 0.0


func _row() -> void:
	if _ft.is_empty(): return
	_all.append_array(_ft)
	_ft.sort()
	var sum := 0.0
	var slow := 0
	for x in _ft:
		sum += x
		if x > 1000.0 / m.tier.fps * 1.5: slow += 1
	var d := 0
	var dm := 0
	for x in _draws:
		d += x
		dm = maxi(dm, x)
	var th := Thermal.read()
	_mem = maxf(_mem, OS.get_static_memory_usage() / 1048576.0)
	var r := {"min": snappedf(t / 60.0, 0.1), "fps": snappedf(1000.0 * _ft.size() / sum, 0.1), "p50": snappedf(pct(_ft, 0.5), 0.1), "p95": snappedf(pct(_ft, 0.95), 0.1), "p99": snappedf(pct(_ft, 0.99), 0.1), "worst": snappedf(_ft[-1], 0.1),
		"slow_pct": snappedf(100.0 * slow / _ft.size(), 0.1), "draws": d / _draws.size(), "draws_max": dm, "gpu_ms": snappedf(_gpu / _n, 0.1), "render_cpu_ms": snappedf(_cpu / _n, 0.1), "scale": snappedf(m.get_viewport().scaling_3d_scale, 0.01),
		"thermal": th.status, "headroom": th.headroom, "battery_c": th.battery_c, "battery_pct": th.level}
	rows.append(r)
	print("RIOTBENCH minute ", JSON.stringify(r))
	_ft.clear()
	_draws.clear()
	_gpu = 0.0
	_cpu = 0.0
	_n = 0


func finish() -> String:
	_row()
	RenderingServer.viewport_set_measure_render_time(m.get_viewport().get_viewport_rid(), false)
	_all.sort()
	var sum := 0.0
	for x in _all: sum += x
	var o := {"info": _info, "rows": rows, "fps": snappedf(1000.0 * _all.size() / maxf(sum, 1.0), 0.1), "p50": snappedf(pct(_all, 0.5), 0.1), "p95": snappedf(pct(_all, 0.95), 0.1), "p99": snappedf(pct(_all, 0.99), 0.1),
		"minutes": snappedf(t / 60.0, 0.1), "video_mb": snappedf(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0, 1.0), "memory_mb": snappedf(_mem, 1.0), "end": Thermal.read()}
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open("%s/%s.json" % [DIR, Time.get_datetime_string_from_system().replace(":", "")], FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(o, "\t"))
	var l := FileAccess.open(DIR + "/last.txt", FileAccess.WRITE)
	if l: l.store_string("Last test: %s, %s tier, %.0f min: %.1f fps, median %.1f ms, 95%% under %.1f ms, up to %d draw calls, thermal %s." % [_info.level, _info.tier, o.minutes, o.fps, o.p50, o.p95, rows.map(func(r: Dictionary) -> int: return r.draws_max).max(), o.end.status])
	print("RIOTBENCH done ", JSON.stringify(o))
	return report(o)


static func report(o: Dictionary) -> String:
	var i: Dictionary = o.info
	var s := "%s · %s · %s\n%s · %s tier · %s · %.0f Hz · build %s, started in %.1f s\n\n" % [i.device, i.os, i.gpu, i.level, str(i.tier).to_upper(), i.window, i.refresh, i.version, i.boot_s]
	s += "Whole run (%.1f min): %.1f fps, median %.1f ms, p95 %.1f ms, p99 %.1f ms\nBattery %s → %s °C, thermal %s → %s, memory %d MB, video memory %d MB\n\n" % [o.minutes, o.fps, o.p50, o.p95, o.p99, i.start.battery_c, o.end.battery_c, i.start.status, o.end.status, o.memory_mb, o.video_mb]
	for r: Dictionary in o.rows:
		s += "min %.1f: %.1f fps, p50 %.1f, p95 %.1f, p99 %.1f, slow %.1f%%, draws %d (max %d), GPU %.1f ms, scale %.2f, %s, %s °C\n" % [r.min, r.fps, r.p50, r.p95, r.p99, r.slow_pct, r.draws, r.draws_max, r.gpu_ms, r.scale, r.thermal, r.battery_c]
	return s


static func last_summary() -> String: return FileAccess.get_file_as_string(DIR + "/last.txt") if FileAccess.file_exists(DIR + "/last.txt") else ""


# Rides like a careful player: keeps right, pulls out round slow cars when the other lane is clear, brakes when it is not.
func drive() -> Controls:
	var r := m.race
	var p := r.player
	return ride(r, p, ctl)


static func ride(r: Race, p: Biker, c: Controls) -> Controls:
	var want := 2.4
	var brake := 0.0
	for q in r.traffic.cars:
		if not q.active: continue
		var ds := q.s - p.s
		if q.dir > 0 and ds > 0.0 and ds < 12.0 + p.v * 1.1:
			var free := true
			for o in r.traffic.cars:
				if o.active and o.dir < 0 and o.s > p.s - 4.0 and o.s - p.s < 60.0 + p.v * 3.0: free = false
			if free: want = -0.6
			else:
				want = 4.75
				if ds < p.v * 0.9 and p.v > q.v + 3.0 and p.x < q.x + 1.4: brake = 1.0
	var o := TrackSample.new()
	r.track.sample(p.s + p.v * 0.35, o)
	c.steer = clampf((want - p.x) * 0.42 - p.vx * 0.2 + o.curv * p.v * 1.6, -1.0, 1.0)
	c.throttle = 0.0 if brake > 0.0 else 1.0
	c.brake = brake
	c.nitro = p.nitro > 0.6 and absf(o.curv) < 0.003 and brake == 0.0 or (p.nitro_on and p.nitro > 0.05)
	return c
