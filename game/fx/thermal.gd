# What Android will tell us about heat and battery. Everywhere else it says "n/a".
class_name Thermal

const NAMES := ["none", "light", "moderate", "severe", "critical", "emergency", "shutdown"]

static var _pm: Object
static var _ctx: Object
static var _tried := false


static func read() -> Dictionary:
	var out := {"status": "n/a", "headroom": -1.0, "battery_c": -1.0, "level": -1}
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"): return out
	if not _tried:
		_tried = true
		_ctx = Engine.get_singleton("AndroidRuntime").getApplicationContext()
		if _ctx != null: _pm = _ctx.getSystemService("power")
	if _ctx == null: return out
	var sdk := int(OS.get_version().get_slice(".", 0))
	if _pm != null and sdk >= 10:
		var s := int(_pm.getCurrentThermalStatus())
		out.status = NAMES[clampi(s, 0, NAMES.size() - 1)]
		if sdk >= 11: out.headroom = snappedf(float(_pm.getThermalHeadroom(10)), 0.01)
	var filter: Object = JavaClassWrapper.wrap("android.content.IntentFilter").IntentFilter("android.intent.action.BATTERY_CHANGED")
	var i: Object = _ctx.registerReceiver(null, filter)
	if i != null:
		out.battery_c = snappedf(int(i.getIntExtra("temperature", -10)) / 10.0, 0.1)
		out.level = int(i.getIntExtra("level", -1))
	return out
