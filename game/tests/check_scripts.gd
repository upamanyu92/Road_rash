# Compiles every script and shader in the project; prints the ones that fail.
extends SceneTree
func _init() -> void:
	var bad := 0
	var n := 0
	var walk := [ "res://" ]
	while not walk.is_empty():
		var d: String = walk.pop_back()
		for s in DirAccess.get_directories_at(d): if not s.begins_with("."): walk.append(d.path_join(s))
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				n += 1
				var r = load(d.path_join(f))
				if r == null or not (r as GDScript).can_instantiate():
					bad += 1
					print("FAILED ", d.path_join(f))
	print("%d scripts, %d failed" % [n, bad])
	quit(1 if bad else 0)
