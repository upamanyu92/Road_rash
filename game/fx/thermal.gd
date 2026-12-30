# What the phone will tell us about heat and battery, by way of the RiotLink plugin. Everywhere else it says "n/a".
class_name Thermal

const NAMES := ["none", "light", "moderate", "severe", "critical", "emergency", "shutdown"]


static func read() -> Dictionary:
	if not Engine.has_singleton("RiotLink"): return parse("-1|-1|-1|-1")
	return parse(str(Engine.get_singleton("RiotLink").heat()))


# "status|headroom|battery tenths of a degree|battery percent", -1 for what is not known.
static func parse(s: String) -> Dictionary:
	var f := s.split("|")
	if f.size() < 4: f = PackedStringArray(["-1", "-1", "-1", "-1"])
	var st := int(f[0])
	var c := float(f[2])
	return {"status": NAMES[clampi(st, 0, NAMES.size() - 1)] if st >= 0 else "n/a", "headroom": snappedf(float(f[1]), 0.01), "battery_c": c / 10.0 if c > 0.0 else -1.0, "level": int(f[3])}


# Keep Android's edge swipes off the steering buttons while racing.
static func guard_edges(on: bool) -> void:
	if Engine.has_singleton("RiotLink"): Engine.get_singleton("RiotLink").guardEdges(on)
