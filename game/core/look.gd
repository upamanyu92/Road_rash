# The air and the colours of each level, by time of day and weather. config.gd came over from 1.x and feeds the race; nothing
# here does, it is only for the eye.
class_name Look

# mist      density at its floor (1/m), the height over which it thins (m), how far below the road its floor lies (m)
# sun       how much light the air scatters towards you when you look at the sun or moon, and how tight that glow is
# rays      shafts of light through gaps, on the tiers that can read the frame
# low       street light caught in the mist near the ground, and the height it reaches (m)
# fill      more light from sky and moon than config.gd gives, where the road would be lost in the dark
# expo      exposure against the one in config.gd
# blue      clean air for a deep sky, where the one in config.gd is pale: how strongly it scatters, how bright it looks
# air       colour of haze and mist where the one in config.gd is too dark to be seen as light
# shade, light   what the grade pushes dark and bright tones towards
# punch     contrast curve, 0 = none; sat = saturation; leaf = how far bright greens are pulled towards olive
const SETS := {
	"coast": {"mist": [0.0014, 9.0, 3.0], "sun": [0.5, 9.0], "rays": 0.5, "shade": [0.8, 1.0, 1.15], "light": [1.08, 1.0, 0.86], "punch": 0.34, "sat": 1.0, "leaf": 0.7},
	"desert": {"mist": [0.0009, 14.0, 2.0], "sun": [0.16, 6.0], "expo": 0.82, "blue": [1.3, 0.66], "shade": [0.86, 1.0, 1.12], "light": [1.06, 1.0, 0.88], "punch": 0.42, "sat": 0.94, "leaf": 0.8},
	"forest": {"mist": [0.0056, 9.0, 1.0], "sun": [0.6, 7.0], "rays": 0.9, "shade": [0.8, 1.02, 1.08], "light": [1.08, 1.01, 0.86], "punch": 0.34, "sat": 0.96, "leaf": 0.8},
	"city": {"mist": [0.0062, 12.0, 0.0], "sun": [0.0, 8.0], "low": [Color(1.0, 0.5, 0.24), 0.05, 9.0], "air": "#2b1c3a", "shade": [0.82, 0.92, 1.22], "light": [1.05, 0.99, 0.95], "punch": 0.34, "sat": 1.06, "leaf": 0.5},
	"sunset": {"mist": [0.0026, 11.0, 2.0], "sun": [0.8, 8.0], "rays": 0.9, "shade": [0.86, 0.92, 1.22], "light": [1.12, 0.99, 0.8], "punch": 0.34, "sat": 1.02, "leaf": 0.7},
	"golden": {"mist": [0.003, 9.0, 2.0], "sun": [0.55, 7.0], "rays": 0.6, "shade": [0.84, 0.99, 1.12], "light": [1.1, 1.0, 0.82], "punch": 0.34, "sat": 0.98, "leaf": 0.8},
	"noon": {"mist": [0.0009, 14.0, 2.0], "sun": [0.1, 6.0], "expo": 0.78, "air": "#cfe2f4", "blue": [1.3, 0.6], "shade": [0.88, 1.0, 1.1], "light": [1.03, 1.0, 0.95], "punch": 0.4, "sat": 0.96, "leaf": 0.9},
	"mist": {"mist": [0.0125, 16.0, 1.0], "sun": [0.4, 5.0], "rays": 0.7, "shade": [0.88, 1.01, 1.06], "light": [1.03, 1.0, 0.94], "punch": 0.2, "sat": 0.86, "leaf": 0.8},
	"storm": {"mist": [0.0058, 18.0, 1.0], "sun": [0.06, 4.0], "shade": [0.8, 1.0, 1.13], "light": [0.94, 1.0, 1.05], "punch": 0.36, "sat": 0.82, "leaf": 0.9},
	"haze": {"mist": [0.0105, 26.0, 1.0], "sun": [0.4, 4.0], "rays": 0.25, "shade": [0.98, 0.95, 0.9], "light": [1.08, 1.0, 0.84], "punch": 0.26, "sat": 0.88, "leaf": 0.9},
	"moon": {"mist": [0.0036, 8.0, 1.5], "sun": [0.5, 7.0], "shade": [0.7, 0.92, 1.28], "light": [0.92, 1.0, 1.1], "punch": 0.32, "sat": 0.92, "leaf": 0.8},
	"dusk": {"mist": [0.0036, 9.0, 1.0], "sun": [0.3, 6.0], "shade": [0.86, 0.88, 1.24], "light": [1.1, 0.98, 0.88], "punch": 0.32, "sat": 1.02, "leaf": 0.7},
	"tempest": {"mist": [0.006, 14.0, 1.0], "sun": [0.1, 5.0], "fill": 2.0, "air": "#171d2a", "shade": [0.74, 0.96, 1.2], "light": [0.93, 1.01, 1.08], "punch": 0.34, "sat": 0.86, "leaf": 0.9},
}


# The mood of a level, or its biome's own look where it has none.
static func key(def: Dictionary) -> String:
	var m = Cfg.ROSTER[int(def.level) - 1][3]
	return def.biome if m == null else m


# What the light of a level is multiplied by.
static func gain(def: Dictionary) -> float: return def.exposure / 0.6 * SETS[key(def)].get("expo", 1.0)


static func of(def: Dictionary) -> Dictionary:
	var k := key(def)
	var d: Dictionary = SETS[k].duplicate()
	if def.city and not d.has("low"):
		d.low = [Color(1.0, 0.55, 0.28), 0.03, 9.0]
		if k == "moon": d.air = "#1c2036"
	return d
