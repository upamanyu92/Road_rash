# Which graphics tier "auto" picks for GPUs people really have, by the names their drivers report.
extends SceneTree

const WANT := [
	["Adreno (TM) 610", 4000, 8, "low"], ["Adreno (TM) 613", 6000, 8, "low"], ["Adreno (TM) 618", 6000, 8, "medium"], ["Adreno (TM) 619", 8000, 8, "medium"], ["Adreno (TM) 642L", 8000, 8, "medium"],
	["Adreno (TM) 660", 8000, 8, "high"], ["Adreno (TM) 710", 8000, 8, "medium"], ["Adreno (TM) 740", 12000, 8, "high"], ["Adreno (TM) 750", 12000, 8, "high"], ["Adreno (TM) 810", 8000, 8, "medium"], ["Adreno (TM) 830", 16000, 8, "high"],
	["Adreno (TM) 509", 4000, 8, "low"], ["Mali-G52 MC2", 4000, 8, "low"], ["Mali-G57 MC2", 8000, 8, "medium"], ["Mali-G57", 6000, 8, "medium"], ["Mali-G68 MC4", 8000, 8, "medium"], ["Mali-G78", 8000, 8, "medium"], ["Mali-G610 MC6", 8000, 8, "medium"],
	["Mali-G615 MC2", 8000, 8, "medium"], ["Mali-G715", 12000, 9, "high"], ["Mali-G715-Immortalis MC11", 12000, 8, "high"], ["Mali-G72", 6000, 8, "low"], ["Mali-T830", 4000, 8, "low"], ["Mali-G310", 8000, 8, "low"],
	["Samsung Xclipse 920", 8000, 8, "high"], ["PowerVR Rogue GE8320", 4000, 8, "low"], ["PowerVR B-Series BXM-8-256", 8000, 8, "medium"], ["Adreno (TM) 740", 3000, 8, "low"], ["Something New", 8000, 8, "medium"],
]


func _init() -> void:
	var bad := 0
	for w: Array in WANT:
		var t := Quality.tier_for(w[0], w[1], w[2])
		if t != w[3]:
			bad += 1
			print("FAIL  %s, %d MB: %s, wanted %s" % [w[0], w[1], t, w[3]])
	# AUTO is held down by what was learnt on this phone, never lifted by it, and a choice made by hand always counts
	for w: Array in [["auto", "", "high"], ["auto", "medium", "medium"], ["auto", "low", "low"], ["auto", "ultra", "high"], ["auto", "nonsense", "high"], ["ultra", "low", "ultra"], ["nonsense", "", "high"]]:
		var t := Quality.resolve(w[0], w[1])
		if t != w[2]:
			bad += 1
			print("FAIL  %s held to '%s': %s, wanted %s" % [w[0], w[1], t, w[2]])
	print("%d GPUs, %d wrong" % [WANT.size(), bad])
	quit(1 if bad else 0)
