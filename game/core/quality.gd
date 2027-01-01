# Low / Medium / High / Ultra: every knob the renderer, world and effects read, in one table.
class_name Quality

const ORDER := ["auto", "low", "medium", "high", "ultra"]

# fps        what the tier aims for; the resolution scaler steers towards it
# scale      3D resolution at best and at worst, as a share of the screen's
# max_px     ... but never more lines than this, so that a 1440p screen does not cost twice as much as a 1080p one
# detail     share of the triangles kept on bikes and riders
# near       up to here trees are 3D, beyond it they are cards
# shadow_soft  0 hard edges, 1 and 2 filtered ones
# relief     storeys of a street with real window surrounds, balconies and so on; 0 leaves only shop fronts
# turf       patches of real blades along every 3 m of verge, on each side
# glint      without a mirror camera: signs, shops and headlights get an upside-down twin that shows on the wet road
# msaa, fxaa  smooth edges: samples per pixel, and a filter over the finished frame (it rides along in the tone mapping pass)
# lights     street lamps near the player that are real lights (the rest are in the road shader)
const TIERS := {
	"low": {"relief": 0, "detail": 0.3, "fps": 30, "scale": 0.72, "max_px": 780, "min_scale": 0.5, "msaa": 0, "fxaa": false, "shadow": 0, "shadow_dist": 0.0, "shadow_soft": 0, "view": 560.0, "near": 60.0, "small": 90.0, "grass": 0, "turf": 0, "crowd": 1, "sky": 1024, "tex": 512, "print": 1024,
		"normals": false, "bloom": false, "mirror": 0.0, "glint": false, "beams": 2, "soft": false, "lights": 0, "blur": 0, "chain_iters": 4, "chains": 1, "rain": 600, "splash": 0, "mist": 0, "particles": 160, "lod": 26.0},
	"medium": {"relief": 1, "detail": 0.5, "fps": 60, "scale": 0.82, "max_px": 900, "min_scale": 0.55, "msaa": 0, "fxaa": true, "shadow": 1024, "shadow_dist": 42.0, "shadow_soft": 0, "view": 720.0, "near": 90.0, "small": 130.0, "grass": 1, "turf": 3, "crowd": 2, "sky": 1024, "tex": 1024, "print": 1024,
		"normals": true, "bloom": true, "mirror": 0.0, "glint": true, "beams": 4, "soft": true, "lights": 1, "blur": 0, "chain_iters": 8, "chains": 2, "rain": 1300, "splash": 60, "mist": 8, "particles": 260, "lod": 34.0},
	"high": {"relief": 3, "detail": 1.0, "fps": 60, "scale": 1.0, "max_px": 1080, "min_scale": 0.6, "msaa": 2, "fxaa": true, "shadow": 1024, "shadow_dist": 60.0, "shadow_soft": 0, "view": 900.0, "near": 120.0, "small": 170.0, "grass": 3, "turf": 9, "crowd": 3, "sky": 2048, "tex": 1024, "print": 2048,
		"normals": true, "bloom": true, "mirror": 0.5, "glint": false, "beams": 6, "soft": true, "lights": 2, "blur": 8, "chain_iters": 12, "chains": 3, "rain": 2400, "splash": 140, "mist": 16, "particles": 400, "lod": 45.0},
	"ultra": {"relief": 5, "detail": 1.0, "fps": 60, "scale": 1.0, "max_px": 1440, "min_scale": 0.7, "msaa": 4, "fxaa": false, "shadow": 2048, "shadow_dist": 85.0, "shadow_soft": 2, "view": 1200.0, "near": 170.0, "small": 230.0, "grass": 5, "turf": 15, "crowd": 4, "sky": 2048, "tex": 1024, "print": 2048,
		"normals": true, "bloom": true, "mirror": 0.5, "glint": false, "beams": 8, "soft": true, "lights": 3, "blur": 12, "chain_iters": 16, "chains": 5, "rain": 3800, "splash": 220, "mist": 24, "particles": 600, "lod": 60.0},
}


# What "auto" means on this device; the resolution scaler deals with what is left.
static func auto() -> String:
	if not OS.has_feature("mobile"): return "high"
	return tier_for(RenderingServer.get_video_adapter_name(), int(OS.get_memory_info().get("physical", 0)) >> 20, OS.get_processor_count())


# High needs a fast GPU, and memory does not tell: plenty of mid-range phones have 8 GB. Medium is the answer when in doubt.
static func tier_for(gpu: String, mem_mb: int, cores: int) -> String:
	if mem_mb > 0 and (mem_mb < 3300 or cores < 6): return "low"
	var g := gpu.to_lower()
	var re := RegEx.create_from_string("(adreno|mali|powervr)[^0-9]*?-?([a-z]*)([0-9]+)")
	var m := re.search(g)
	var n := int(m.get_string(3)) if m != null else 0
	if g.contains("adreno"):
		if n < 615: return "low"
		return "high" if n in [650, 660, 680, 690] or (n >= 725 and n < 800) or n >= 825 else "medium"
	if g.contains("immortalis") or g.contains("xclipse"): return "high"
	if g.contains("mali"):
		if g.contains("mali-t") or n < 57 or n in [71, 72, 310]: return "low"                 # G71 and G72 were fast in 2017
		return "high" if n >= 710 and mem_mb > 7300 else "medium"
	if g.contains("powervr") and (g.contains(" ge") or g.contains(" gm")): return "low"
	return "medium"


# `cap`: the best tier this phone has been seen to cope with, see _ease() in main.gd. It only holds AUTO down.
static func resolve(name_: String, cap := "") -> String:
	if Mats.compat: return "medium" if name_ in ["medium", "high", "ultra"] else "low"      # an old phone on OpenGL
	if name_ != "auto" and TIERS.has(name_): return name_
	var q := auto()
	return cap if TIERS.has(cap) and ORDER.find(cap) < ORDER.find(q) else q


# The settings of a tier, minus what this renderer cannot do.
static func tier(name_: String) -> Dictionary:
	var t: Dictionary = TIERS[name_].duplicate()
	if Mats.compat:
		for k: String in ["bloom", "soft", "glint", "fxaa"]: t[k] = false
		t.lights = 0
	return t
