# Which lights get a visible shaft this frame: the nearest street lamps, and the headlights of whatever is close and lit.
class_name Beams
extends Node3D

var lamps := MultiMesh.new()
var heads := MultiMesh.new()
var max_lamps := 4
var max_heads := 6
var strength := 1.0
var _tint := Color(1.0, 0.66, 0.36)


func setup(def: Dictionary, tier: Dictionary, lab: TexLab, gain: float) -> void:
	max_lamps = tier.beams
	max_heads = tier.beams
	strength = (0.3 if def.rain else 0.18) * gain
	for q: Array in [[lamps, Vector3(0.14, 4.2, 8.2), max_lamps], [heads, Vector3(0.07, 2.6, 17.0), max_heads]]:
		var m: MultiMesh = q[0]
		var c: Vector3 = q[1]
		var mat := Mats.make("beam", ["SOFT"] if tier.soft else [], {"t_noise": lab.tex.noise, "drift": 1.6 if def.rain else 0.6, "cone": c})
		mat.render_priority = 4
		var mesh := _cone(c)
		mesh.surface_set_material(0, mat)
		m.transform_format = MultiMesh.TRANSFORM_3D
		Mats.whiten(m)
		m.use_custom_data = true
		m.mesh = mesh
		m.custom_aabb = Cast.FAR
		m.instance_count = q[2]
		Mats.fill_white(m)
		m.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


# A closed cone from the origin along +Y, a little wider than the light in it: only its far side is drawn, to get each pixel once.
static func _cone(c: Vector3) -> ArrayMesh:
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	var seg := 14
	var wide := 1.0 / cos(PI / seg)
	for q: Array in [[c.x * wide + 0.02, -0.02], [c.y * wide + 0.02, c.z + 0.02]]:
		for i in seg: v.append(Vector3(cos(float(i) / seg * TAU) * q[0], q[1], sin(float(i) / seg * TAU) * q[0]))
	for i in seg:
		var j := (i + 1) % seg
		ix.append_array(PackedInt32Array([i, j, i + seg, j, j + seg, i + seg]))
		if i > 0 and i < seg - 1: ix.append_array(PackedInt32Array([0, i + 1, i, seg, seg + i, seg + i + 1]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func _aim(o: Vector3, d: Vector3) -> Transform3D:
	var y := d.normalized()
	var x := y.cross(Vector3(0.2, 0.05, 1.0)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), o)


func update(cam: Vector3, ahead: Vector3, world: World, cast: Cast, first_person: bool) -> void:
	var n := 0
	for p in world.near_lamps(cam + ahead * 14.0, max_lamps):
		var d := p.distance_to(cam)
		lamps.set_instance_transform(n, _aim(p, Vector3.DOWN))
		lamps.set_instance_custom_data(n, Color(_tint, strength * 1.5 * smoothstep(130.0, 60.0, d)))
		n += 1
	lamps.visible_instance_count = n
	n = 0
	# the player's own beam first, then oncoming and overtaken traffic, then rivals
	var me := cast.me
	if me.on_bike and not first_person and max_heads > 0:
		heads.set_instance_transform(n, _aim(me.tilt * Vector3(0, 0.84, 0.8), me.root.basis.z - me.root.basis.y * 0.075))
		heads.set_instance_custom_data(n, Color(1.0, 0.94, 0.8, strength * 0.9))
		n += 1
	for c in cast.race.traffic.cars:
		if n >= max_heads: break
		if not c.active or absf(c.s - cast.race.player.s) > 95.0: continue
		var t := cast.car_xf(c)
		var y: float = CarMesh.TYPES[Traffic.KINDS[c.kind]].ly[0]
		heads.set_instance_transform(n, _aim(t * Vector3(0, y, c.half_l), t.basis.z - t.basis.y * 0.05))
		heads.set_instance_custom_data(n, Color(1.0, 0.95, 0.85, strength * 1.2))
		n += 1
	for g in cast.near:
		if n >= max_heads: break
		if g == me or not g.on_bike: continue
		heads.set_instance_transform(n, _aim(g.tilt * Vector3(0, 0.84, 0.8), g.root.basis.z - g.root.basis.y * 0.075))
		heads.set_instance_custom_data(n, Color(1.0, 0.94, 0.8, strength * 0.7))
		n += 1
	heads.visible_instance_count = n
