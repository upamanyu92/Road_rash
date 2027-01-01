# Progress and settings, stored as JSON. The keys match the original game's save, so an old one can be read as it is.
class_name SaveGame
extends RefCounted

const PATH := "user://save.json"
const TEST_PATH := "user://save-test.json"

var path := PATH
var cash := 0
var bikes: Array[bool] = []
var bike := 0
var track := 0
var cleared := 0
var best := {}
var sectors := {}
var weapons := {}
var weapon := ""
var name := ""
var quality := "auto"
var cap := ""                # highest tier AUTO may pick, learnt from races that ran late ...
var cap_for := ""            # ... and the build it was learnt on
var muted := false
var music := true
var auto_gas := true
var ctl := {}                # touch layout, see ui/controls_editor.gd
var tilt := false
var tilt_sens := 1.0
var haptics := true
var reduced := false         # reduced motion
var grade := true
var migrated := false


func _init(p := PATH) -> void:
	path = p
	_defaults()


func _defaults() -> void:
	bikes = []
	for i in Cfg.BIKES.size(): bikes.append(i == 0)


static func load_from(p := PATH) -> SaveGame:
	var s := SaveGame.new(p)
	for f: String in [p, p + ".bak"]:
		if not FileAccess.file_exists(f): continue
		var d = JSON.parse_string(FileAccess.get_file_as_string(f))
		if d is Dictionary:
			s.apply(d)
			break
	return s


static func exists(p := PATH) -> bool:
	return FileAccess.file_exists(p) or FileAccess.file_exists(p + ".bak")


# For test builds: every level, bike and weapon open, in a file of its own that starts as a copy of the career. Nothing done in a test
# build reaches the career, which is there again as it was once a release is installed over it.
static func all_open(career: SaveGame, p := TEST_PATH) -> SaveGame:
	var s := load_from(p)
	if not exists(p): s.apply(career.to_dict())
	s.cleared = Cfg.TRACKS.size()
	s.bikes.fill(true)
	for w: String in Cfg.SHOP_WEAPONS: s.weapons[w] = true
	return s


# Take whatever is sane from a parsed save, old or new. Anything malformed keeps its default.
func apply(d: Dictionary) -> void:
	var num := func(k: String, dv: float) -> float:
		var v = d.get(k)
		return float(v) if (v is float or v is int) and is_finite(float(v)) else dv
	var flag := func(k: String, dv: bool) -> bool:
		var v = d.get(k)
		return v if v is bool else dv
	cash = clampi(int(num.call("cash", 0)), 0, 999999999)
	if d.get("bikes") is Array:
		for i in mini(d.bikes.size(), bikes.size()): bikes[i] = d.bikes[i] is bool and d.bikes[i]
	bikes[0] = true
	best = d.best.duplicate() if d.get("best") is Dictionary else {}
	sectors = d.sectors.duplicate(true) if d.get("sectors") is Dictionary else {}
	if d.get("cleared") is float or d.get("cleared") is int: cleared = int(d.cleared)
	else:                      # a save from before levels existed: count the routes already finished on the podium
		cleared = 0
		while cleared < 4 and best.has(Cfg.TRACKS[cleared].id) and int(best[Cfg.TRACKS[cleared].id]) <= 3: cleared += 1
	cleared = clampi(cleared, 0, Cfg.TRACKS.size())
	weapons = {}
	if d.get("weapons") is Dictionary:
		for w: String in Cfg.SHOP_WEAPONS:
			if d.weapons.get(w) is bool and d.weapons[w]: weapons[w] = true
	weapon = d.weapon if d.get("weapon") is String and weapons.has(d.weapon) else ""
	bike = clampi(int(num.call("bike", 0)), 0, bikes.size() - 1)
	if not bikes[bike]: bike = 0
	track = clampi(int(num.call("track", 0)), 0, mini(cleared, Cfg.TRACKS.size() - 1))
	name = str(d.name).to_upper().left(10) if d.get("name") is String else ""
	quality = d.quality if d.get("quality") in Quality.ORDER else "auto"
	cap = d.cap if d.get("cap") is String and Quality.TIERS.has(d.cap) else ""
	cap_for = str(d.get("capFor", ""))
	muted = flag.call("muted", false)
	music = flag.call("music", true)
	auto_gas = flag.call("autoGas", auto_gas)
	ctl = d.ctl.duplicate(true) if d.get("ctl") is Dictionary else {}
	tilt = flag.call("tilt", false)
	tilt_sens = clampf(num.call("tiltSens", 1.0), 0.4, 2.0)
	haptics = flag.call("haptics", true)
	reduced = flag.call("reduced", false)
	grade = flag.call("grade", true)
	migrated = flag.call("migrated", false)


func to_dict() -> Dictionary:
	return {"v": Cfg.SAVE_VERSION, "cash": cash, "bikes": bikes, "bike": bike, "track": track, "cleared": cleared, "best": best, "sectors": sectors, "weapons": weapons,
		"weapon": weapon if weapon else null, "name": name, "quality": quality, "cap": cap, "capFor": cap_for, "muted": muted, "music": music, "autoGas": auto_gas, "ctl": ctl, "tilt": tilt, "tiltSens": tilt_sens,
		"haptics": haptics, "reduced": reduced, "grade": grade, "migrated": migrated}


# Written to a side file first and swapped in, so a phone dying mid-write cannot eat a career.
func store() -> void:
	if path == "": return
	var f := FileAccess.open(path + ".new", FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify(to_dict()))
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, path + ".bak")
	DirAccess.rename_absolute(path + ".new", path)
