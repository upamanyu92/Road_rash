# Draws every bike, rider and car. Each part of a bike or rider is one MultiMesh shared by the whole field, so ten riders cost
# as many draw calls as one. Poses come from views/pose.gd; far riders are one simple mesh.
class_name Cast
extends Node3D

const FAR := AABB(Vector3(-60000, -2000, -60000), Vector3(120000, 4000, 120000))
const NONE := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0, -500, 0))
const RIDER := ["torso", "helmet", "visor", "arm_l", "arm_r", "farm_l", "farm_r", "hand_l", "hand_r", "thigh_l", "thigh_r", "shin_l", "shin_r", "boot_l", "boot_r"]
const BIKE := ["body", "front", "wheel_f", "wheel_r", "screen"]


# The display side of one biker: smoothed pose values and where things ended up this frame.
class Rig:
	extends RefCounted
	var b: Biker
	var pose := Pose.new()
	var root := Transform3D.IDENTITY      # bike on the road, before lean
	var tilt := Transform3D.IDENTITY      # with lean
	var rider := Transform3D.IDENTITY     # space the rider's parts are in
	var front := Transform3D.IDENTITY
	var tuck := 0.0
	var head_yaw := 0.0
	var brake := 0.0
	var steer := 0.0
	var quat := Quaternion.IDENTITY
	var dist := 0.0
	var skin := 0
	var on_bike := true
	var hand := Vector3.ZERO              # weapon hand, world
	var swing := 0.0                      # signed swing weight, for the chain
	var tint: Color
	var jacket: Color
	var helmet: Color


var race: Race
var track: Track
var tier: Dictionary
var rigs: Array[Rig] = []
var me: Rig
var near: Array[Rig] = []
var far: Array[Rig] = []
var time := 0.0
var mm := {}                              # part -> MultiMeshInstance3D
var first_person := false

var _slot: Array[Rig] = []                # who the per-instance colours were last written for
var _fslot: Array[Rig] = []
var _T := TrackSample.new()
var _T2 := TrackSample.new()
var _patch: SubViewport


func setup(r: Race, tier_: Dictionary, mats: Dictionary, meshes: Dictionary) -> void:
	race = r
	track = r.track
	tier = tier_
	var n := r.bikers.size()
	for b in r.bikers:
		var g := Rig.new()
		g.b = b
		g.skin = RiderMesh.skin_index(b.o.get("skin", RiderMesh.SKINS[0]))
		rigs.append(g)
		if b == r.player: me = g
	recolour()
	var shadow: bool = tier.shadow > 0
	for p: String in BIKE + RIDER + ["far", "beacon"]: _multi(p, meshes[p], n, shadow and p not in ["screen", "visor"], false)
	for w: String in ["bat", "machete", "katana", "baton", "chain"]: _multi("w_" + w, meshes["w_" + w], n, shadow, false)
	if tier.blur > 0 or mats.has("glint"):
		for p: String in mm: (mm[p] as MultiMeshInstance3D).material_override = mats.rider
	if tier.mirror > 0.0 and r.def.wet:
		# puddles show a field of simple bikes: nobody can tell, and it is a tenth of the triangles in one draw instead of twenty
		for p: String in mm: if p != "far": (mm[p] as MultiMeshInstance3D).layers = 1
		_multi("image", meshes.far, n, false, false).layers = Mirror.ONLY
	var kinds := {}
	for c in r.traffic.cars: kinds[c.kind] = kinds.get(c.kind, 0) + 1
	for k: int in kinds:
		_multi("car%d" % k, meshes["car%d" % k], kinds[k], shadow, false)
		_multi("carf%d" % k, meshes["carf%d" % k], kinds[k], false, false)
	var q := PlaneMesh.new()
	q.size = Vector2(1, 1)
	q.material = Mats.make("blob", [], {"u_dark": 0.45 if r.def.night else 0.62})
	_multi("blob", q, n * 2 + r.traffic.cars.size(), false, false)
	_patches(n)


static func build_meshes(mats: Dictionary, detail: float) -> Dictionary:
	var solid: Material = mats.solid
	var out := {}
	var add := func(k: String, g: Geo, keep: bool = false) -> void:
		var m := g.mesh(solid)
		out[k] = m if keep or detail >= 1.0 else thin(m, detail)
	add.call("body", BikeMesh.body())
	add.call("front", BikeMesh.front())
	add.call("wheel_f", BikeMesh.wheel(false))
	add.call("wheel_r", BikeMesh.wheel(true))
	add.call("screen", BikeMesh.screen(), true)
	add.call("far", BikeMesh.far(), true)
	var bc := Geo.new()
	bc.paint(0.6, -1, -1, 0.3, 0.6, Geo.Mode.METAL).box(0.05, 0.36, 0.05, 0, 0.98, -0.92)
	bc.paint(1.0, 0.03, 0.02, 0.3, 0, Geo.Mode.FLASH, 0, 5.0).box(0.12, 0.09, 0.1, 0.07, 1.18, -0.92)
	bc.paint(0.03, 0.12, 1.0, 0.3, 0, Geo.Mode.FLASH, 0, 5.0).box(0.12, 0.09, 0.1, -0.07, 1.18, -0.92)
	add.call("beacon", bc, true)
	var parts: Array[Geo] = [RiderMesh.torso(), RiderMesh.helmet(), RiderMesh.visor(), RiderMesh.upper_arm(1), RiderMesh.upper_arm(-1), RiderMesh.forearm(1), RiderMesh.forearm(-1), RiderMesh.hand(1), RiderMesh.hand(-1),
		RiderMesh.thigh(1), RiderMesh.thigh(-1), RiderMesh.shin(1), RiderMesh.shin(-1), RiderMesh.boot(1), RiderMesh.boot(-1)]
	for i in RIDER.size(): add.call(RIDER[i], parts[i])
	for w: String in ["bat", "machete", "katana", "baton", "chain"]: add.call("w_" + w, RiderMesh.weapon(w))
	for k in Traffic.KINDS.size():
		add.call("car%d" % k, CarMesh.build(Traffic.KINDS[k], 0 if detail >= 0.6 else 1), true)
		add.call("carf%d" % k, CarMesh.build(Traffic.KINDS[k], 1), true)
	return out


# A lighter copy of a mesh for the lower tiers, from the engine's own simplifier.
static func thin(m: ArrayMesh, keep: float) -> ArrayMesh:
	var a := m.surface_get_arrays(0)
	var full: int = a[Mesh.ARRAY_INDEX].size()
	if full < 600: return m
	var im := ImporterMesh.new()
	var flags := Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, m.surface_get_material(0), "", flags)
	im.generate_lods(60.0, 25.0, [])
	var best := PackedInt32Array()
	for k in im.get_surface_lod_count(0):
		var ix := im.get_surface_lod_indices(0, k)
		if best.is_empty() or absf(ix.size() - full * keep) < absf(best.size() - full * keep): best = ix
	if best.is_empty() or best.size() >= full: return m
	# drop the vertices nobody uses any more
	var used := {}
	var remap := PackedInt32Array()
	for i in best:
		if not used.has(i): used[i] = used.size()
		remap.append(used[i])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for t: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]:
		var src: Variant = a[t]
		var dst: Variant = src.slice(0, 0)
		for i: int in used: dst.append(src[i])
		out[t] = dst
	var cu: PackedByteArray = a[Mesh.ARRAY_CUSTOM0]
	var cd := PackedByteArray()
	for i: int in used: cd.append_array(cu.slice(i * 4, i * 4 + 4))
	out[Mesh.ARRAY_CUSTOM0] = cd
	out[Mesh.ARRAY_INDEX] = remap
	var r := ArrayMesh.new()
	r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, flags)
	r.surface_set_material(0, m.surface_get_material(0))
	return r


func _multi(name_: String, mesh: Mesh, n: int, shadow: bool, colors: bool) -> MultiMeshInstance3D:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = colors or Mats.compat
	m.use_custom_data = true
	m.mesh = mesh
	m.custom_aabb = FAR
	m.instance_count = n
	Mats.fill_white(m)
	m.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.name = name_
	mi.multimesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if name_ != "blob": mi.layers = 1 | 2
	add_child(mi)
	mm[name_] = mi
	return mi


func recolour() -> void:
	for g in rigs:
		g.tint = U.lin(g.b.o.color)
		g.jacket = U.lin(g.b.o.jacket)
		g.helmet = U.lin(g.b.o.helmet)
	_slot.clear()
	_fslot.clear()


# Names and numbers on the riders' backs, one small texture for the whole field.
func _patches(n: int) -> void:
	var list := []
	for g in rigs:
		var o := g.b.o
		var j := Color(o.jacket)
		list.append({"name": "" if g.b.is_player and race.mp.is_empty() else g.b.name.to_upper(), "number": o.get("number", 0), "cop": g.b.is_cop, "ink": Color("#111113") if j.get_luminance() > 0.45 else Color("#f4f4f2")})
	_patch = SubViewport.new()
	_patch.size = Vector2i(1024, 256)
	_patch.disable_3d = true
	_patch.transparent_bg = true
	_patch.render_target_update_mode = SubViewport.UPDATE_ONCE
	_patch.add_child(Paint.patches(list))
	add_child(_patch)
	var q := QuadMesh.new()
	q.size = Vector2(0.23, 0.23)
	q.material = Mats.make("print", [], {"t_print": _patch.get_texture(), "u_glow": 0.0})
	_multi("patch", q, n, false, true)


# ----------------------------------------------------------------- frame
func update(dt: float, cam: Vector3, menu: bool) -> void:
	time += dt
	near.clear()
	far.clear()
	near.append(me)
	_place(me, dt, menu)
	me.dist = me.root.origin.distance_to(cam)
	var view: float = tier.view
	var lod: float = tier.lod
	for g in rigs:
		if g == me or g.b.out: continue
		var ds := absf(g.b.s - race.player.s)
		if ds > view: continue
		var rough := ds > lod + 40.0
		_place(g, dt, menu, rough)
		g.dist = g.root.origin.distance_to(cam)
		if not menu and g.dist * g.dist < 12.0: continue            # never through the lens
		if g.dist < lod or not g.on_bike: near.append(g)
		else: far.append(g)
	_draw_riders()
	_draw_cars(cam)


# Where the bike stands and how the rider sits, runs or lies.
func _place(g: Rig, dt: float, menu: bool, rough := false) -> void:
	var b := g.b
	track.sample(b.s, _T)
	var riding := b.state == Biker.St.RIDE
	var gy := track.ground_y(_T, b.x)
	var o := Vector3(_T.x + _T.rx * b.x, b.y if riding and not menu else gy, _T.z + _T.rz * b.x)
	if riding and (menu or b.y == 0.0): o.y = gy
	var z := Vector3(_T.tx, _T.ty, _T.tz).normalized()
	var y := Vector3(_T.ux, _T.uy, _T.uz)
	var x := y.cross(z).normalized()
	y = z.cross(x)
	var bs := Basis(x, y, z) * Basis(Vector3.UP, -b.yaw) * Basis(Vector3.RIGHT, -b.pitch)
	g.root = Transform3D(bs, o)
	g.tilt = g.root * Transform3D(Basis(Vector3.BACK, b.lean), Vector3(0, 0.0 if riding else absf(sin(b.lean)) * 0.2, 0))
	b.wheel += b.v * dt / 0.311
	g.brake += ((1.0 if b.braking else 0.0) - g.brake) * minf(1.0, dt * 18.0)
	g.on_bike = riding
	if rough and riding: return
	# bars: a lot of lock when walking pace, barely any at speed
	var want := clampf(b.steer_in, -1.0, 1.0) * lerpf(0.42, 0.05, clampf(b.v / 42.0, 0.0, 1.0)) if riding else 0.3 * signf(b.lean)
	g.steer = U.damp(g.steer, want, 9.0, dt)
	g.front = g.tilt * Pose.front_xf(g.steer)
	var build: Array = b.o.get("build", [1.0, 1.0])
	if riding:
		var a := b.atk
		var punch := 0.0
		var raise := 0.0
		var kick := 0.0
		var side := 0.0
		if a != null:
			var f := clampf(a.t / a.dur, 0.0, 1.0)
			side = -1.0 if a.side > 0 else 1.0
			if a.kick: kick = pow(sin(PI * f), 0.6)
			elif a.weapon != "":        # raise, swing through, recover
				raise = U.sstep(0.0, 0.4, f) if f < 0.4 else 1.0 - U.sstep(0.4, 0.58, f)
				punch = 0.0 if f < 0.4 else U.sstep(0.4, 0.58, f) if f < 0.58 else 1.0 - U.sstep(0.62, 1.0, f)
			else: punch = pow(sin(PI * f), 0.6)
		g.swing = side * (punch - raise * 0.6)
		var busy := maxf(punch, maxf(raise, kick))
		g.tuck = U.damp(g.tuck, clampf((b.v - 36.0) / 26.0, 0.0, 1.0) * (0.2 if b.braking else 1.0) * (1.0 - busy), 4.0, dt)
		var sway := sin(time * 31.0 + b.id * 1.7) * 0.0025 * clampf(b.v / 20.0, 0.3, 1.0)
		# the head looks where the fight is, or into the corner
		g.head_yaw = U.damp(g.head_yaw, side * 0.75 if a != null else -b.steer_in * 0.2 - b.lean * 0.25, 14.0 if a != null else 5.0, dt)
		g.pose.ride(g.steer, b.lean, sway, clampf(-b.accel_now / 500.0, -0.03, 0.04), g.tuck, punch, raise, kick, side, Vector3(lerpf(0.16, 0.05, g.tuck), g.head_yaw, -b.lean * 0.62), b.weapon, build[0], build[1])
		g.rider = g.tilt
		g.quat = g.root.basis.get_rotation_quaternion()
	else: _on_foot(g, build)
	g.hand = g.rider * g.pose.hand_pos[1 if g.swing <= 0.0 else 0]


func _on_foot(g: Rig, build: Array) -> void:
	var b := g.b
	track.sample(b.rs, _T2)
	var gy := track.ground_y(_T2, b.rx)
	var p := Vector3(_T2.x + _T2.rx * b.rx, gy, _T2.z + _T2.rz * b.rx)
	var z := Vector3(_T2.tx, _T2.ty, _T2.tz).normalized()
	var x := Vector3.UP.cross(z).normalized()
	z = x.cross(Vector3.UP)
	var run := 0.0
	var flat := 0.0
	g.swing = 0.0
	if b.state in [Biker.St.CRASH, Biker.St.DOWN, Biker.St.DEAD]:
		# thrown clear: the body flattens out, slides and rolls along its length
		var lying := b.state != Biker.St.CRASH
		flat = 1.0 if lying else U.sstep(0.0, 0.22, b.st_t)
		var q := Basis(x, Vector3.UP, z) * Basis(Vector3.UP, b.roll_yaw * flat) * Basis(Vector3.RIGHT, -PI * 0.5 * flat) * Basis(Vector3.UP, b.rang)
		g.rider = Transform3D(q, p + Vector3(0, 0.17 if lying else b.ry - 0.1, 0)) * Transform3D(Basis.IDENTITY, Vector3(0, -1.0, 0))
	else:
		run = 1.0 - clampf(b.st_t / 0.38, 0.0, 1.0) if b.state == Biker.St.MOUNT else 1.0
		var bob := absf(sin(b.run_phase)) * 0.07 * run
		if b.run_dir < 0:
			x = -x
			z = -z
		var bs := Basis(x, Vector3.UP, z)
		if b.state == Biker.St.MOUNT:
			var f := clampf(b.st_t / 0.38, 0.0, 1.0)
			bs = Basis(bs.get_rotation_quaternion().slerp(g.tilt.basis.get_rotation_quaternion(), f))
			p = p.lerp(g.tilt.origin, f)
		g.rider = Transform3D(bs, p + Vector3(0, bob, 0))
	g.tuck = 0.0
	g.pose.ground(run, b.run_phase, flat, build[0], build[1])


func _draw_riders() -> void:
	var n := near.size()
	for p: String in BIKE + RIDER: _count(p, n)
	var hub_f := BikeMesh.HUB_F
	var hub_r := BikeMesh.HUB_R
	var m_body: MultiMesh = mm.body.multimesh
	var m_front: MultiMesh = mm.front.multimesh
	var m_wf: MultiMesh = mm.wheel_f.multimesh
	var m_wr: MultiMesh = mm.wheel_r.multimesh
	var m_sc: MultiMesh = mm.screen.multimesh
	var rm: Array[MultiMesh] = []
	for p: String in RIDER: rm.append(mm[p].multimesh)
	var weapons := {}
	var np := 0
	var nb := 0
	var blobs: MultiMesh = mm.blob.multimesh
	var bc := 0
	for k in n:
		var g := near[k]
		var b := g.b
		if k >= _slot.size(): _slot.append(null)
		if _slot[k] != g:
			_slot[k] = g
			for m: MultiMesh in [m_front, m_wf, m_wr, m_sc]: m.set_instance_custom_data(k, Color(g.tint, 0))
			for i in rm.size():
				var c := g.helmet if i == 1 or i == 2 else g.jacket
				c.a = g.skin
				rm[i].set_instance_custom_data(k, c)
		m_body.set_instance_custom_data(k, Color(g.tint, g.brake))
		m_body.set_instance_transform(k, g.tilt)
		m_front.set_instance_transform(k, g.front)
		var spin := Basis(Vector3.RIGHT, fmod(b.wheel, TAU))
		m_wf.set_instance_transform(k, g.front * Transform3D(spin, hub_f))
		m_wr.set_instance_transform(k, g.tilt * Transform3D(spin, hub_r))
		m_sc.set_instance_transform(k, g.tilt)
		var hide := first_person and g == me and g.on_bike
		for i in rm.size():
			rm[i].set_instance_transform(k, NONE if hide and i in [0, 1, 2, 3, 4, 9, 10] else g.rider * g.pose.p[i])
		if not hide:
			var pm: MultiMesh = mm.patch.multimesh
			pm.set_instance_transform(np, g.rider * g.pose.p[Pose.PATCH])
			pm.set_instance_color(np, Color(1, 1, 1, 0))
			var at := rigs.find(g)
			pm.set_instance_custom_data(np, Color(at % 8 * 0.125, at / 8 * 0.5, 0.125, 0.5))
			np += 1
		if b.weapon != "" and g.on_bike and not (b.weapon == "chain" and _live_chain(g)):
			var w: MultiMesh = mm["w_" + b.weapon].multimesh
			var c: int = weapons.get(b.weapon, 0)
			w.set_instance_transform(c, g.rider * g.pose.p[Pose.WEAPON])
			w.set_instance_custom_data(c, Color(1, 1, 1, 0))
			weapons[b.weapon] = c + 1
		if b.is_cop:
			var bm: MultiMesh = mm.beacon.multimesh
			bm.set_instance_transform(nb, g.tilt)
			bm.set_instance_custom_data(nb, Color(1, 1, 1, 0))
			nb += 1
		if b.air < 3.0:
			blobs.set_instance_transform(bc, g.root * Transform3D(Basis.from_scale(Vector3(0.95, 1, 2.3)), Vector3(0, 0.03 - b.air, 0)))
			bc += 1
		if not g.on_bike:
			var q := g.rider * Vector3(0, 0.95, 0)
			blobs.set_instance_transform(bc, Transform3D(Basis.from_scale(Vector3(1.1, 1, 1.1)), Vector3(q.x, track.ground_y(_T2, b.rx) + 0.04, q.z)))
			bc += 1
	_count("patch", np)
	_count("beacon", nb)
	if mm.has("image"):
		var im: MultiMesh = mm.image.multimesh
		var ni := 0
		for g in near:
			if not g.on_bike: continue
			im.set_instance_transform(ni, g.tilt)
			im.set_instance_custom_data(ni, Color(g.tint, 0))
			ni += 1
		_count("image", ni)
	for w: String in ["bat", "machete", "katana", "baton", "chain"]: _count("w_" + w, weapons.get(w, 0))
	# the rest of the field
	var fm: MultiMesh = mm.far.multimesh
	_count("far", far.size())
	for k in far.size():
		var g := far[k]
		if k >= _fslot.size(): _fslot.append(null)
		if _fslot[k] != g:
			_fslot[k] = g
			fm.set_instance_custom_data(k, Color(g.tint, 0))
		fm.set_instance_transform(k, g.tilt)
		if g.dist < 120.0:
			blobs.set_instance_transform(bc, g.root * Transform3D(Basis.from_scale(Vector3(0.95, 1, 2.3)), Vector3(0, 0.03, 0)))
			bc += 1
	_blobs = bc


var _blobs := 0
var live_chains := {}                     # Rig -> true, set by fx/chain.gd: those are drawn link by link


func _live_chain(g: Rig) -> bool: return live_chains.has(g)


# World transform of a traffic car.
func car_xf(c: Traffic.Car) -> Transform3D:
	track.sample(c.s, _T)
	var x := c.x + sin(time * 0.5 + c.wob) * 0.18
	var z := Vector3(_T.tx, _T.ty, _T.tz).normalized() * c.dir
	var y := Vector3(_T.ux, _T.uy, _T.uz)
	var l := y.cross(z).normalized()
	return Transform3D(Basis(l, z.cross(l), z), Vector3(_T.x + _T.rx * x, _T.y + _T.ry * x, _T.z + _T.rz * x))


func _draw_cars(cam: Vector3) -> void:
	var cnt := {}
	var blobs: MultiMesh = mm.blob.multimesh
	for c in race.traffic.cars:
		if not c.active or absf(c.s - race.player.s) > tier.view: continue
		var t := car_xf(c)
		var d := t.origin.distance_to(cam)
		var key := "car%d" % c.kind if d < 55.0 else "carf%d" % c.kind
		var k: int = cnt.get(key, 0)
		cnt[key] = k + 1
		var m: MultiMesh = mm[key].multimesh
		m.set_instance_transform(k, t)
		var col := U.lin(CarMesh.COLORS[c.color])
		m.set_instance_custom_data(k, Color(col, 0.0))
		if d < 160.0 and _blobs < blobs.instance_count:
			blobs.set_instance_transform(_blobs, t * Transform3D(Basis.from_scale(Vector3(c.half_w * 2.5, 1, c.half_l * 2.3)), Vector3(0, 0.03, 0)))
			_blobs += 1
	for k: String in mm:
		if k.begins_with("car"): _count(k, cnt.get(k, 0))
	_count("blob", _blobs)


func _count(part: String, n: int) -> void:
	var mi: MultiMeshInstance3D = mm[part]
	mi.multimesh.visible_instance_count = n
	mi.visible = n > 0
