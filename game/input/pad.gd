# Touch, tilt, gamepad and keyboard merged into one Controls object a frame, plus one-shot actions and haptics.
class_name Pad
extends Node

const KEYS := {KEY_J: "punch", KEY_Z: "punch", KEY_K: "kick", KEY_X: "kick", KEY_P: "pause", KEY_ESCAPE: "pause", KEY_C: "cam"}

var touch := {"left": 0.0, "right": 0.0, "brake": 0.0, "gas": 0.0, "nitro": 0.0}
var ctl := Controls.new()
var auto_gas := true
var tilt := false
var tilt_sens := 1.0
var haptics := true
var has_touch := DisplayServer.is_touchscreen_available()
var active_pad := false               # a gamepad was the last thing used: hide the touch buttons
var tilt_live := 0.0                  # for the meter in the settings
var queue: Array[String] = []

var joypads := Input.get_connected_joypads      # swapped out by the tests

var _pad_prev := {}


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and KEYS.has(e.physical_keycode): queue.append(KEYS[e.physical_keycode])
	elif e is InputEventScreenTouch: active_pad = false
	elif e is InputEventJoypadButton and e.pressed: active_pad = true


func press(name_: String) -> void: queue.append(name_)


func release_all() -> void:
	for k: String in touch: touch[k] = 0.0
	queue.clear()


func take() -> Array[String]:
	var q := queue
	queue = []
	return q


# Steering angle from how far the phone is rolled, whichever way up it is held. Gravity points down in screen axes.
func _roll() -> float:
	var g := Input.get_gravity()
	if g.length_squared() < 1.0: g = Input.get_accelerometer()
	if g.length_squared() < 1.0: return 0.0
	return atan2(g.x, Vector2(g.y, g.z).length())


static func tilt_curve(angle: float, sens: float) -> float:
	var a := maxf(0.0, absf(angle) - 0.026) / (0.46 / sens)
	return signf(angle) * minf(1.0, a * (0.65 + 0.35 * minf(a, 1.0)))


func update(dt: float) -> void:
	var k := func(a: Key, b: Key) -> float: return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0
	var st: float = k.call(KEY_RIGHT, KEY_D) - k.call(KEY_LEFT, KEY_A) + touch.right - touch.left
	var th: float = maxf(k.call(KEY_UP, KEY_W), touch.gas)
	var br: float = maxf(k.call(KEY_DOWN, KEY_S), touch.brake)
	var ni: bool = k.call(KEY_SHIFT, KEY_N) > 0.0 or k.call(KEY_SPACE, KEY_SPACE) > 0.0 or touch.nitro > 0.0
	var analog := false
	if tilt:
		var a := _roll()
		tilt_live = U.damp(tilt_live, tilt_curve(a, tilt_sens), 18.0, dt)
		if st == 0.0:
			st = tilt_live
			analog = true
	for id: int in joypads.call():
		var ax := Input.get_joy_axis(id, JOY_AXIS_LEFT_X)
		if absf(ax) > 0.12:
			st = signf(ax) * (absf(ax) - 0.12) / 0.88
			analog = true
			active_pad = true
		var dp := float(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_LEFT))
		if dp != 0.0: st = dp
		th = maxf(th, Input.get_joy_axis(id, JOY_AXIS_TRIGGER_RIGHT))
		br = maxf(br, Input.get_joy_axis(id, JOY_AXIS_TRIGGER_LEFT))
		ni = ni or Input.is_joy_button_pressed(id, JOY_BUTTON_B) or Input.is_joy_button_pressed(id, JOY_BUTTON_RIGHT_SHOULDER)
		for q: Array in [[JOY_BUTTON_A, "kick"], [JOY_BUTTON_X, "punch"], [JOY_BUTTON_START, "pause"], [JOY_BUTTON_Y, "cam"]]:
			var on := Input.is_joy_button_pressed(id, q[0])
			if on and not _pad_prev.get(q[0], false): queue.append(q[1])
			_pad_prev[q[0]] = on
		break
	if auto_gas and br <= 0.0: th = 1.0
	st = clampf(st, -1.0, 1.0)
	ctl.steer = st if analog else U.damp(ctl.steer, st, 9.0 if st == 0.0 else 6.5, dt)
	ctl.throttle = th
	ctl.brake = br
	ctl.nitro = ni


# strength 0..1. Also rumbles a gamepad if one is in use.
func buzz(ms: int, strength: float) -> void:
	if not haptics: return
	if active_pad:
		for id: int in joypads.call(): Input.start_joy_vibration(id, strength * 0.7, strength, ms / 1000.0)
		return
	Input.vibrate_handheld(ms, clampf(strength, 0.05, 1.0))
