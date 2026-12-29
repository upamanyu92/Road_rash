# Small maths helpers. The simulation runs on plain 64-bit floats and these follow the original formulas term by term,
# so a race here can be compared number for number with the one it was ported from.
class_name U


static func damp(a: float, b: float, lambda: float, dt: float) -> float:
	return a + (b - a) * (1.0 - exp(-lambda * dt))


# Round halves up, as the original does (GDScript's round() sends -0.5 the other way).
static func jround(x: float) -> int:
	return int(floorf(x + 0.5))


static func sstep(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func money(n: float) -> String:
	var s := str(absi(jround(n)))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return ("-" if n < -0.5 else "") + s + out


static func ordinal(n: int) -> String:
	if n % 100 > 10 and n % 100 < 14:
		return "th"
	return ["th", "st", "nd", "rd"][n % 10] if n % 10 < 4 else "th"


static func clock(t: float, dp := 1) -> String:
	t = snappedf(t, pow(10.0, -dp))
	var s := fmod(t, 60.0)
	return "%d:%s%s" % [int(t / 60.0), "0" if s < 10.0 else "", String.num(s, dp).pad_decimals(dp)]


# '#rrggbb' to linear light.
static func lin(hex: String) -> Color:
	return Color(hex).srgb_to_linear()


# Where baked textures and sounds are kept. On a phone that is the system's cache folder: Android leaves it out of backups,
# whose 25 MB allowance is needed for the save game, and may empty it when storage runs low. Then they are simply made again.
static func cache_dir() -> String:
	return OS.get_cache_dir().path_join("riot") if OS.get_name() == "Android" and OS.get_cache_dir().is_absolute_path() else "user://cache"
