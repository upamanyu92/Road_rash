# Game data: levels, bikes, weapons, perks and the rival roster.
# The first four routes are tuned by hand; make_level() derives the other twenty from them.
class_name Cfg

const GAME_TITLE := "REDLINE RIOT"
const SAVE_VERSION := 1

const BASE := [
	{
		"id": "coast",
		"name": "Coral Coast",
		"tag": "Golden hour · Sea cliffs",
		"level": 1,
		"seed": 1207,
		"length": 5200.0,
		"straight": [70.0, 260.0],
		"radius": [120.0, 340.0],
		"turn": [0.25, 0.85],
		"maxHeading": 0.7,
		"bank": 6.0,
		"baseY": 17.0,
		"hillAmp": 7.0,
		"hillLen": 520.0,
		"roadSmooth": 84.0,
		"detailAmp": 1.2,
		"mtn": [60.0, 300.0, 16.0, 38.0],
		"blendEnd": 46.0,
		"sea": true,
		"biome": "coast",
		"guard": "L",
		"sky": {"type": "day", "elev": 11.0, "azim": 34.0, "turbidity": 6.5, "rayleigh": 2.2, "mie": 0.006, "mieG": 0.86},
		"exposure": 0.36,
		"sun": {"color": "#ffc68e", "intensity": 16.0},
		"envI": 1.5,
		"fog": {"color": "#d7b59a", "near": 120.0, "far": 1500.0},
		"clouds": {"cover": 0.02, "sharp": 0.42, "lit": "#ffd0a2", "dark": "#7d6676", "alpha": 0.92, "scale": 1.0},
		"backdrop": null,
		"grade": {"tint": [1.05, 1.0, 0.93], "sat": 1.12},
		"bloom": [0.28, 0.6, 1.0],
		"glare": 0.2,
		"dust": "#cdb48f",
		"traffic": {"same": 4, "onc": 3, "speed": [21.0, 29.0]},
		"rivals": [50.0, 58.0],
		"cops": 1,
		"prize": 1.0,
	},
	{
		"id": "desert",
		"name": "Dust Devil Run",
		"tag": "High noon · Red canyon",
		"level": 2,
		"seed": 4471,
		"length": 6000.0,
		"straight": [120.0, 420.0],
		"radius": [130.0, 380.0],
		"turn": [0.3, 1.0],
		"maxHeading": 0.85,
		"bank": 6.0,
		"baseY": 30.0,
		"hillAmp": 11.0,
		"hillLen": 640.0,
		"roadSmooth": 90.0,
		"detailAmp": 1.6,
		"mtn": [70.0, 320.0, 10.0, 52.0],
		"blendEnd": 50.0,
		"biome": "desert",
		"guard": null,
		"sky": {"type": "day", "elev": 52.0, "azim": -120.0, "turbidity": 3.2, "rayleigh": 1.1, "mie": 0.004, "mieG": 0.8},
		"exposure": 0.38,
		"sun": {"color": "#fff1dc", "intensity": 9.5},
		"envI": 1.25,
		"fog": {"color": "#d8c7b4", "near": 250.0, "far": 2200.0},
		"clouds": {"cover": 0.16, "sharp": 0.3, "lit": "#ffffff", "dark": "#a9b4c6", "alpha": 0.85, "scale": 0.8},
		"backdrop": ["#c9b3a6", "#b89a8c", "#a37c68"],
		"grade": {"tint": [1.03, 1.0, 0.95], "sat": 1.1},
		"bloom": [0.22, 0.6, 1.05],
		"glare": 0.14,
		"dust": "#d2b48c",
		"traffic": {"same": 5, "onc": 4, "speed": [23.0, 32.0]},
		"rivals": [54.0, 63.0],
		"cops": 1,
		"prize": 1.6,
	},
	{
		"id": "forest",
		"name": "Pinewood Pass",
		"tag": "Misty dawn · Mountain forest",
		"level": 3,
		"seed": 9034,
		"length": 6400.0,
		"straight": [50.0, 200.0],
		"radius": [95.0, 260.0],
		"turn": [0.35, 1.1],
		"maxHeading": 0.9,
		"bank": 7.0,
		"baseY": 60.0,
		"hillAmp": 16.0,
		"hillLen": 560.0,
		"roadSmooth": 84.0,
		"detailAmp": 1.8,
		"mtn": [55.0, 280.0, 22.0, 60.0],
		"blendEnd": 44.0,
		"biome": "forest",
		"guard": null,
		"sky": {"type": "day", "elev": 19.0, "azim": -30.0, "turbidity": 8.0, "rayleigh": 1.6, "mie": 0.009, "mieG": 0.88},
		"exposure": 0.38,
		"sun": {"color": "#ffdcae", "intensity": 13.0},
		"envI": 1.5,
		"fog": {"color": "#b4c0c2", "near": 70.0, "far": 950.0},
		"clouds": {"cover": 0.08, "sharp": 0.5, "lit": "#fff0dc", "dark": "#8c97a6", "alpha": 0.9, "scale": 1.2},
		"backdrop": ["#a9b6ba", "#8fa0a6", "#748a8f"],
		"grade": {"tint": [1.0, 1.02, 1.0], "sat": 1.05},
		"bloom": [0.28, 0.6, 1.0],
		"glare": 0.26,
		"dust": "#8a7a62",
		"traffic": {"same": 5, "onc": 5, "speed": [22.0, 30.0]},
		"rivals": [58.0, 68.0],
		"cops": 2,
		"prize": 2.4,
	},
	{
		"id": "city",
		"name": "Neon Monsoon",
		"tag": "Midnight · Rain-slick downtown",
		"level": 4,
		"seed": 2718,
		"length": 6800.0,
		"straight": [120.0, 380.0],
		"radius": [110.0, 300.0],
		"turn": [0.3, 0.9],
		"maxHeading": 0.8,
		"bank": 3.0,
		"baseY": 8.0,
		"hillAmp": 2.5,
		"hillLen": 700.0,
		"roadSmooth": 100.0,
		"detailAmp": 0.0,
		"mtn": [400.0, 500.0, 0.0, 0.0],
		"blendEnd": 40.0,
		"biome": "city",
		"guard": null,
		"city": true,
		"wet": true,
		"rain": true,
		"night": true,
		"sky": {"type": "night", "elev": 38.0, "azim": 150.0, "zenith": "#04060d", "horizon": "#2a1830", "glow": "#5a2a4a"},
		"exposure": 0.8,
		"sun": {"color": "#8fa6ff", "intensity": 0.5},
		"envI": 0.9,
		"fog": {"color": "#150f1c", "near": 40.0, "far": 620.0},
		"clouds": {"cover": -0.25, "sharp": 0.6, "lit": "#3a2a44", "dark": "#0c0a14", "alpha": 0.95, "scale": 1.0},
		"backdrop": null,
		"grade": {"tint": [0.96, 1.0, 1.08], "sat": 1.18},
		"bloom": [0.5, 0.7, 0.95],
		"glare": 0.0,
		"dust": "#9aa4b0",
		"traffic": {"same": 6, "onc": 5, "speed": [20.0, 28.0]},
		"rivals": [62.0, 74.0],
		"cops": 2,
		"prize": 3.4,
	},
]

# Time-of-day and weather sets that can be laid over any biome's terrain.
const MOODS := {
	"sunset": {
		"sky": {"type": "day", "elev": 4.5, "azim": 22.0, "turbidity": 9.0, "rayleigh": 3.1, "mie": 0.011, "mieG": 0.9},
		"exposure": 0.4,
		"sun": {"color": "#ff9a5c", "intensity": 13.0},
		"envI": 1.5,
		"fog": {"color": "#c98d70", "near": 110.0, "far": 1400.0},
		"clouds": {"cover": 0.12, "sharp": 0.4, "lit": "#ffb07a", "dark": "#5c4666", "alpha": 0.95, "scale": 1.0},
		"back": ["#b98a7a", "#9a6a62", "#77504f"],
		"grade": {"tint": [1.07, 0.99, 0.9], "sat": 1.15},
		"bloom": [0.34, 0.62, 0.98],
		"glare": 0.3,
	},
	"golden": {
		"sky": {"type": "day", "elev": 14.0, "azim": -48.0, "turbidity": 6.0, "rayleigh": 2.0, "mie": 0.006, "mieG": 0.86},
		"exposure": 0.37,
		"sun": {"color": "#ffd09a", "intensity": 14.0},
		"envI": 1.5,
		"fog": {"color": "#d3bb9c", "near": 130.0, "far": 1600.0},
		"clouds": {"cover": 0.06, "sharp": 0.42, "lit": "#ffe0b4", "dark": "#84728a", "alpha": 0.9, "scale": 1.1},
		"back": ["#c2ad9c", "#a68e80", "#8a7264"],
		"grade": {"tint": [1.04, 1.0, 0.94], "sat": 1.1},
		"bloom": [0.28, 0.6, 1.0],
		"glare": 0.22,
	},
	"noon": {
		"sky": {"type": "day", "elev": 58.0, "azim": 140.0, "turbidity": 2.8, "rayleigh": 1.0, "mie": 0.004, "mieG": 0.8},
		"exposure": 0.38,
		"sun": {"color": "#fff4e2", "intensity": 9.5},
		"envI": 1.3,
		"fog": {"color": "#cfd6dc", "near": 260.0, "far": 2300.0},
		"clouds": {"cover": 0.2, "sharp": 0.32, "lit": "#ffffff", "dark": "#a4b0c4", "alpha": 0.86, "scale": 0.85},
		"back": ["#bcc6cf", "#a3b0bb", "#8898a5"],
		"grade": {"tint": [1.01, 1.0, 0.98], "sat": 1.1},
		"bloom": [0.22, 0.6, 1.05],
		"glare": 0.14,
	},
	"mist": {
		"sky": {"type": "day", "elev": 16.0, "azim": -24.0, "turbidity": 9.0, "rayleigh": 1.5, "mie": 0.01, "mieG": 0.88},
		"exposure": 0.39,
		"sun": {"color": "#ffdfb6", "intensity": 11.0},
		"envI": 1.5,
		"fog": {"color": "#b9c3c4", "near": 45.0, "far": 620.0},
		"clouds": {"cover": 0.14, "sharp": 0.5, "lit": "#fff2e0", "dark": "#8f9aa8", "alpha": 0.9, "scale": 1.2},
		"back": ["#b0bcbf", "#98a8ad", "#7f9296"],
		"grade": {"tint": [1.0, 1.01, 1.0], "sat": 1.0},
		"bloom": [0.3, 0.6, 1.0],
		"glare": 0.24,
	},
	"storm": {
		"sky": {"type": "day", "elev": 30.0, "azim": 70.0, "turbidity": 14.0, "rayleigh": 0.55, "mie": 0.02, "mieG": 0.7},
		"exposure": 0.33,
		"sun": {"color": "#c9d2dc", "intensity": 3.2},
		"envI": 0.85,
		"fog": {"color": "#727c84", "near": 50.0, "far": 760.0},
		"clouds": {"cover": 0.52, "sharp": 0.36, "lit": "#8a939b", "dark": "#3c434b", "alpha": 0.98, "scale": 0.8},
		"back": ["#8b959c", "#76828a", "#636f77"],
		"grade": {"tint": [0.96, 1.0, 1.04], "sat": 0.92},
		"bloom": [0.26, 0.66, 1.0],
		"glare": 0.0,
		"wet": true,
		"rain": true,
	},
	"haze": {
		"sky": {"type": "day", "elev": 40.0, "azim": -70.0, "turbidity": 18.0, "rayleigh": 0.7, "mie": 0.03, "mieG": 0.75},
		"exposure": 0.4,
		"sun": {"color": "#ffd9a6", "intensity": 6.5},
		"envI": 1.3,
		"fog": {"color": "#cfae84", "near": 26.0, "far": 430.0},
		"clouds": {"cover": 0.3, "sharp": 0.25, "lit": "#e8c9a0", "dark": "#a8875f", "alpha": 0.9, "scale": 0.7},
		"back": ["#c9a882", "#b89670", "#a5835e"],
		"grade": {"tint": [1.06, 1.0, 0.9], "sat": 0.96},
		"bloom": [0.3, 0.62, 1.0],
		"glare": 0.1,
	},
	"moon": {
		"night": true,
		"sky": {"type": "night", "elev": 46.0, "azim": -60.0, "zenith": "#03060f", "horizon": "#141c33", "glow": "#22304f"},
		"exposure": 0.95,
		"sun": {"color": "#9db2ff", "intensity": 1.7},
		"envI": 1.0,
		"fog": {"color": "#0b1020", "near": 60.0, "far": 900.0},
		"clouds": {"cover": -0.05, "sharp": 0.55, "lit": "#2c3654", "dark": "#070a14", "alpha": 0.9, "scale": 1.0},
		"back": ["#141a2c", "#0f1423", "#0a0e1a"],
		"grade": {"tint": [0.94, 1.0, 1.1], "sat": 1.06},
		"bloom": [0.46, 0.7, 0.95],
		"glare": 0.0,
	},
	"dusk": {
		"night": true,
		"sky": {"type": "night", "elev": 30.0, "azim": 120.0, "zenith": "#0a1230", "horizon": "#6a3c4c", "glow": "#c2664a"},
		"exposure": 0.92,
		"sun": {"color": "#c7a6c8", "intensity": 1.4},
		"envI": 1.05,
		"fog": {"color": "#2a1c2c", "near": 60.0, "far": 820.0},
		"clouds": {"cover": 0.02, "sharp": 0.5, "lit": "#8a4a52", "dark": "#151226", "alpha": 0.92, "scale": 1.0},
		"back": ["#2c2030", "#221828", "#19121f"],
		"grade": {"tint": [1.03, 0.98, 1.05], "sat": 1.14},
		"bloom": [0.46, 0.7, 0.95],
		"glare": 0.0,
	},
	"tempest": {
		"night": true,
		"wet": true,
		"rain": true,
		"sky": {"type": "night", "elev": 40.0, "azim": 150.0, "zenith": "#04060c", "horizon": "#161a26", "glow": "#262b3a"},
		"exposure": 0.95,
		"sun": {"color": "#93a6e8", "intensity": 1.1},
		"envI": 0.95,
		"fog": {"color": "#0c0f17", "near": 40.0, "far": 600.0},
		"clouds": {"cover": 0.3, "sharp": 0.5, "lit": "#262c3c", "dark": "#07080d", "alpha": 0.96, "scale": 0.9},
		"back": ["#12151e", "#0d1017", "#090b11"],
		"grade": {"tint": [0.95, 1.0, 1.08], "sat": 1.05},
		"bloom": [0.5, 0.7, 0.95],
		"glare": 0.0,
	},
}

# name, tag, biome, mood (null = the biome's own hand-tuned look), seed
const ROSTER := [
	["Coral Coast", "Golden hour · Sea cliffs", "coast", null, 1207],
	["Dust Devil Run", "High noon · Red canyon", "desert", null, 4471],
	["Pinewood Pass", "Misty dawn · Mountain forest", "forest", null, 9034],
	["Neon Monsoon", "Midnight · Rain-slick downtown", "city", null, 2718],
	["Saltwind Causeway", "Grey squall · Sea wall", "coast", "storm", 3391],
	["Ember Mesa", "Sunset · Burning canyon", "desert", "sunset", 6120],
	["Hollow Oaks", "Late afternoon · Old forest", "forest", "golden", 7754],
	["Gridlock Alley", "Blue hour · Dry downtown", "city", "dusk", 5083],
	["Lantern Bay", "Moonlight · Sea cliffs", "coast", "moon", 8842],
	["Sidewinder", "Sandstorm · Blind dunes", "desert", "haze", 1975],
	["Thunder Ridge", "Downpour · Mountain forest", "forest", "storm", 4406],
	["Chrome Canyon", "Midnight · Monsoon avenues", "city", null, 6617],
	["Breaker Point", "Clear noon · Open cliffs", "coast", "noon", 2254],
	["Ghostlight Flats", "Moonlight · Empty desert", "desert", "moon", 9391],
	["Blackpine Run", "Moonlight · Deep forest", "forest", "moon", 3068],
	["Afterburner Avenue", "Dry night · Fast boulevards", "city", "moon", 7432],
	["Wrecker's Reef", "Sunset · Narrow headlands", "coast", "sunset", 5519],
	["Scorpion Pass", "Golden hour · Switchbacks", "desert", "golden", 8170],
	["Widowmaker", "Thick fog · Mountain pass", "forest", "mist", 1643],
	["Riot Row", "Blue hour · Hostile streets", "city", "dusk", 4925],
	["Tempest Head", "Night storm · Sea cliffs", "coast", "tempest", 6806],
	["Devil's Anvil", "White noon · Endless canyon", "desert", "noon", 3577],
	["Last Light", "Sunset · Burning pines", "forest", "sunset", 9920],
	["Redline Riot", "Midnight · The final downtown", "city", null, 1111],
]

# dmg is against a 100-point rider. lethal: a blow that empties the bar ends that rider's race.
const WEAPONS := {
	"chain": {
		"name": "Chain",
		"tier": 1,
		"price": 2000,
		"unlock": 2,
		"dmg": 22,
		"reach": 2.5,
		"dur": 0.46,
		"push": 2.4,
		"lethal": false,
		"desc": "Longest reach. Stings and tangles.",
	},
	"bat": {
		"name": "Baseball bat",
		"tier": 2,
		"price": 5000,
		"unlock": 6,
		"dmg": 36,
		"reach": 2.05,
		"dur": 0.42,
		"push": 3.6,
		"lethal": false,
		"desc": "Blunt and heavy. Breaks grip and bones.",
	},
	"machete": {
		"name": "Machete",
		"tier": 3,
		"price": 12000,
		"unlock": 11,
		"dmg": 56,
		"reach": 1.95,
		"dur": 0.38,
		"push": 2.0,
		"lethal": true,
		"desc": "A deep cut. Two blows end a race.",
	},
	"katana": {
		"name": "Katana",
		"tier": 4,
		"price": 25000,
		"unlock": 17,
		"dmg": 84,
		"reach": 2.3,
		"dur": 0.36,
		"push": 2.0,
		"lethal": true,
		"desc": "Razor steel. Usually one clean hit.",
	},
	"baton": {"name": "Baton", "tier": 1, "price": 0, "unlock": 99, "dmg": 16, "reach": 1.95, "dur": 0.38, "push": 2.2, "lethal": false, "desc": ""},
}
const SHOP_WEAPONS := ["chain", "bat", "machete", "katana"]
const FIST := {"dmg": 4.0, "reach": 1.6, "dur": 0.34, "push": 1.9}
const KICK := {"dmg": 6.0, "reach": 1.8, "dur": 0.44, "push": 5.8}

# One reward for the first time each level is cleared, on top of a cash bonus.
const PERKS := [
	{"cash": 1000, "text": "Starter purse"},
	{"weapon": "chain", "text": "Chain on sale in the shop"},
	{"hp": 10, "text": "Padded leathers · +10 health"},
	{"nitro": 0.2, "text": "Bigger nitro bottle · +20%"},
	{"grip": 0.03, "text": "Race tyres · sharper steering"},
	{"weapon": "bat", "text": "Baseball bat on sale in the shop"},
	{"armor": 0.1, "text": "Body armour · −10% damage taken"},
	{"prize": 0.1, "text": "Sponsor deal · +10% prize money"},
	{"hp": 10, "text": "Reinforced leathers · +10 health"},
	{"bike": "wraith", "text": "Wraith 1500 on sale in the garage"},
	{"weapon": "machete", "text": "Machete on sale in the shop"},
	{"armor": 0.1, "text": "Kevlar lining · −10% damage taken"},
	{"nitro": 0.2, "text": "Twin nitro bottles · +20%"},
	{"hp": 15, "text": "Race suit · +15 health"},
	{"prize": 0.15, "text": "Title sponsor · +15% prize money"},
	{"bike": "phantom", "text": "Phantom RR on sale in the garage"},
	{"weapon": "katana", "text": "Katana on sale in the shop"},
	{"armor": 0.1, "text": "Plate inserts · −10% damage taken"},
	{"nitro": 0.2, "text": "Triple nitro bottles · +20%"},
	{"hp": 15, "text": "Pro suit · +15 health"},
	{"prize": 0.15, "text": "Factory contract · +15% prize money"},
	{"grip": 0.04, "text": "Slick tyres · sharper steering"},
	{"hp": 20, "text": "Champion suit · +20 health"},
	{"cash": 50000, "text": "Champion of the Riot"},
]

const BIKES := [
	{"id": "kestrel", "name": "Kestrel 600", "vmax": 61.0, "accel": 13.0, "handling": 1.0, "price": 0, "color": "#d2281e", "desc": "Light, forgiving, honest."},
	{"id": "viper", "name": "Viper 900", "vmax": 69.0, "accel": 16.0, "handling": 0.96, "price": 6000, "color": "#1565d8", "desc": "Serious pull out of corners."},
	{"id": "banshee", "name": "Banshee 1300", "vmax": 78.0, "accel": 19.5, "handling": 0.92, "price": 16000, "color": "#101114", "desc": "Too fast for good decisions."},
	{
		"id": "wraith",
		"name": "Wraith 1500",
		"vmax": 84.0,
		"accel": 22.0,
		"handling": 0.9,
		"price": 30000,
		"color": "#e9e9ec",
		"desc": "Built for the long straights.",
		"perk": true,
	},
	{
		"id": "phantom",
		"name": "Phantom RR",
		"vmax": 90.0,
		"accel": 24.5,
		"handling": 0.88,
		"price": 55000,
		"color": "#3a0d6e",
		"desc": "A factory bike that fell off a truck.",
		"perk": true,
	},
]

const RIVALS := [
	{"name": "Razor", "build": [1.0, 1.0], "skin": "#c98a62", "number": 12, "color": "#f2c200", "helmet": "#18181a", "skill": 1.0, "aggr": 0.75},
	{"name": "Duchess", "build": [0.93, 0.97], "skin": "#e0b089", "number": 23, "color": "#b3122a", "helmet": "#f1f1f1", "skill": 0.985, "aggr": 0.55},
	{"name": "Mack", "build": [1.1, 1.03], "skin": "#8d5a3c", "number": 34, "color": "#2f7d32", "helmet": "#d06a00", "skill": 0.97, "aggr": 0.9},
	{"name": "Voltage", "build": [0.96, 1.02], "skin": "#d9a27c", "number": 45, "color": "#7b2ff7", "helmet": "#e8e8ee", "skill": 0.955, "aggr": 0.4},
	{"name": "Sable", "build": [1.0, 0.99], "skin": "#5d3b28", "number": 56, "color": "#1a1a1e", "helmet": "#c21f1f", "skill": 0.94, "aggr": 0.65},
	{"name": "Grinder", "build": [1.07, 1.0], "skin": "#caa07e", "number": 67, "color": "#d8d8dc", "helmet": "#1e63d0", "skill": 0.925, "aggr": 0.85},
	{"name": "Ivy", "build": [0.92, 0.96], "skin": "#b9784f", "number": 78, "color": "#00a3a3", "helmet": "#f6d000", "skill": 0.91, "aggr": 0.35},
	{"name": "Bones", "build": [0.94, 1.04], "skin": "#e6bd9a", "number": 89, "color": "#e25c14", "helmet": "#f4f4f4", "skill": 0.895, "aggr": 0.7},
	{"name": "Tank", "build": [1.16, 1.02], "skin": "#a06a48", "number": 91, "color": "#5a4630", "helmet": "#2a2a2a", "skill": 0.88, "aggr": 0.95},
]

const PRIZES: Array[int] = [3000,2000,1300,800,600,450,300,200,100,50]
const WEAPON_TIERS := ["chain", "bat", "machete", "katana"]

static var TRACKS: Array[Dictionary] = _all()


static func _all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in ROSTER.size():
		out.append(make_level(i))
	return out


static func _base(biome: String) -> Dictionary:
	for b: Dictionary in BASE:
		if b.biome == biome:
			return b
	return BASE[0]


static func make_level(i: int) -> Dictionary:
	var row: Array = ROSTER[i]
	var n := i + 1
	var t := float(i) / float(ROSTER.size() - 1)
	var base := _base(row[2])
	var mood = MOODS[row[3]] if row[3] != null else null
	var d: Dictionary = {"wet": false, "rain": false, "night": false, "city": false, "sea": false, "guard": null}
	d.merge(base, true)
	d.merge({"name": row[0], "tag": row[1], "seed": row[4], "level": n, "id": base.id if i < 4 else "l%d-%s" % [n, row[2]]}, true)
	if mood != null:
		d.merge({"wet": false, "rain": false, "night": false}, true)
		d.merge(mood, true)
		d.backdrop = mood.back if base.backdrop != null else null
		d.erase("back")
	# the further in, the longer, twistier and hillier the road
	var tight := lerpf(1.0, 0.78, t)
	d.length = float(U.jround((base.length + i * 110.0) / 100.0) * 100)
	d.radius = [maxf(86.0, base.radius[0] * tight), maxf(200.0, base.radius[1] * lerpf(1.0, 0.85, t))]
	d.straight = [base.straight[0] * lerpf(1.0, 0.7, t), base.straight[1] * lerpf(1.0, 0.72, t)]
	d.turn = [base.turn[0], minf(1.35, base.turn[1] * lerpf(1.0, 1.3, t))]
	d.hillAmp = base.hillAmp * lerpf(1.0, 1.45, t)
	# opposition
	var lo := 50.0 + 26.0 * t
	d.rivals = [lo, lo + 8.0 + 4.0 * t]
	d.rivalAccel = 4.0 * t
	d.rivalAggr = 1.0 + 0.6 * t
	d.rivalHealth = float(U.jround(100.0 + 40.0 * t))
	d.traffic = {"same": U.jround(lerpf(4.0, 9.0, t)), "onc": U.jround(lerpf(3.0, 8.0, t)), "speed": [21.0 + 3.0 * t, 29.0 + 5.0 * t]}
	d.cops = 1 if n < 3 else 2 if n < 10 else 3
	d.prize = ("%.2f" % (1.0 + i * 0.45)).to_float()
	d.qualify = 3 if n <= 12 else 2 if n <= 20 else 1
	# what the pack is carrying: tier rises with the level, and so does the number of armed riders
	d.maxTier = 0 if n < 2 else 1 if n < 5 else 2 if n < 10 else 3 if n < 16 else 4
	d.armed = mini(9, U.jround(lerpf(1.4, 8.4, t))) if d.maxTier else 0
	# fog banks and rain squalls drift along the route
	var foggy: bool = mood != null and row[3] in ["mist", "haze", "storm", "tempest"]
	d.dyn = {"fog": 0.55 if foggy else 0.25 if i >= 4 else 0.0, "period": 900.0 + (int(row[4]) % 700)}
	return d


# Weapon a rival carries on a level: deterministic, so every device in a multiplayer race agrees.
static func rival_weapon(def: Dictionary, idx: int):
	if not def.maxTier:
		return null
	var h := fmod(absf(sin((def.seed + 1) * (idx + 3) * 12.9898) * 43758.5453), 1.0)
	var order := [0, 4, 2, 7, 5, 1, 8, 3, 6]      # which riders are armed first
	if order.find(idx) >= def.armed:
		return null
	var tier: int = maxi(1, def.maxTier - (0 if h < 0.45 else 1 if h < 0.8 else 2))
	return WEAPON_TIERS[tier - 1]


# Everything the player has earned from the first `cleared` levels.
static func perks_for(cleared: int) -> Dictionary:
	var p := {"hp": 0.0, "nitro": 0.0, "grip": 0.0, "armor": 0.0, "prize": 0.0, "weapons": {}, "bikes": {}}
	for i in mini(cleared, PERKS.size()):
		var k: Dictionary = PERKS[i]
		for f: String in ["hp", "nitro", "grip", "armor", "prize"]:
			if k.has(f):
				p[f] += k[f]
		if k.has("weapon"):
			p.weapons[k.weapon] = true
		if k.has("bike"):
			p.bikes[k.bike] = true
	return p
