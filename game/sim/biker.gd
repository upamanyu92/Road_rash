# A Biker is the player, a rival or a cop. Everything here runs in track space (s = distance along the road,
# x = metres right of the centre line); views/ turns it into 3D.
class_name Biker
extends RefCounted

enum St { RIDE, CRASH, DOWN, RUN, MOUNT, DEAD }

const GRAV := 20.0
const WCODE := ["", "chain", "bat", "machete", "katana", "baton"]


# One swing, jab or kick in progress.
class Attack:
	var kick := false
	var side := 1
	var t := 0.0
	var dur := 0.4
	var hit := false
	var weapon := ""


var race: Race
var o: Dictionary              # looks and stats this rider was made from
var is_player := false
var is_cop := false
var human := false             # a person, here or on another phone
var remote := false            # simulated on another phone; we only display it
var id := -1
var name := ""
var vmax := 60.0
var accel := 12.0
var handling := 1.0
var aggr := 0.0
var max_health := 100.0
var armor := 0.0
var nitro_cap := 1.0
var weapon := ""
var net: Dictionary = {}       # last record from the owning phone
var atk_seq := 0

var s := 0.0
var x := 0.0
var v := 0.0
var vx := 0.0
var push_vx := 0.0
var drift := 0.0
var lean := 0.0
var yaw := 0.0
var pitch := 0.0
var y := 0.0
var vy := 0.0
var air := 0.0
var airborne := false
var air_t := 0.0
var gvy_prev := 0.0
var state := St.RIDE
var st_t := 0.0
var health := 100.0
var atk: Attack = null
var atk_cd := 0.0
var inv := 0.0
var hit_t := 0.0
var regen_t := 0.0
var finished := false
var finish_pos := 0
var finish_t := 0.0
var nitro := 1.0
var nitro_on := false
var dmg := 0.0
var scrape := 0.0
var steer_in := 0.0
var accel_now := 0.0
var braking := false
var sliding := false
var crashes := 0
var out := false
var draft := 0.0
var lane_x := 0.0
var lane_t := 0.0
var eng_t := 0.0
var eng_cd := 0.0
var s_prev := 0.0
var run_phase := 0.0
var run_dir := 1
var wheel := 0.0
# the rider once he has left the bike
var rs := 0.0
var rx := 0.0
var ry := 0.0
var rvs := 0.0
var rvx := 0.0
var rvy := 0.0
var rang := 0.0
var rspin := 0.0
var bike_roll_t := 0.0
var bike_spin := 0.0
var dead := false
var dazed := 0.0
var roll_yaw := 1.2
var last_weapon_hit := ""
var last_hit_by: Biker = null
var last_hit_t := -99.0

var _T := TrackSample.new()


func _init(r: Race, desc: Dictionary) -> void:
	race = r
	o = desc
	is_player = o.get("isPlayer", false)
	is_cop = o.get("isCop", false)
	name = o.name
	human = is_player or o.get("human", false)
	remote = o.get("remote", false)
	id = o.get("id", -1)
	vmax = o.vmax
	accel = o.accel
	handling = o.get("handling", 1.0)
	aggr = o.get("aggr", 0.0)
	max_health = o.get("health", 100.0)
	armor = o.get("armor", 0.0)
	nitro_cap = 1.0 + o.get("nitroCap", 0.0)
	weapon = o.get("weapon", "")
	reset(0.0, 0.0)


func set_weapon(w: String) -> void:
	weapon = w
	race.ev.weapon_changed(self)


func reset(s_: float, x_: float) -> void:
	s = s_; x = x_; v = 0.0; vx = 0.0; push_vx = 0.0; drift = 0.0; lean = 0.0; yaw = 0.0; pitch = 0.0
	y = 0.0; vy = 0.0; air = 0.0; airborne = false; air_t = 0.0; gvy_prev = 0.0
	state = St.RIDE; st_t = 0.0; health = max_health; atk = null; atk_cd = 0.0; inv = 0.0; hit_t = 0.0; regen_t = 0.0
	finished = false; finish_pos = 0; finish_t = 0.0
	nitro = 1.0; nitro_on = false; dmg = 0.0; scrape = 0.0; steer_in = 0.0; accel_now = 0.0; crashes = 0; out = false; draft = 0.0
	braking = false; sliding = false
	lane_x = x_; lane_t = 2.0 + race.rnd.f() * 4.0; eng_t = 0.0; eng_cd = 4.0 + race.rnd.f() * 6.0
	s_prev = s_; run_phase = 0.0; run_dir = 1; wheel = 0.0
	rs = s_; rx = x_; ry = 0.0; rvs = 0.0; rvx = 0.0; rvy = 0.0; rang = 0.0; rspin = 0.0; bike_roll_t = 0.0; bike_spin = 0.0
	dead = false; dazed = 0.0; roll_yaw = 1.2; last_weapon_hit = ""; last_hit_by = null; last_hit_t = -99.0
	net = {}
	race.ev.attached(self)
	race.track.sample(s_, _T)
	y = race.track.ground_y(_T, x_)


# ---------------------------------------------------------------- riding
func ride_player(dt: float, inp: Controls) -> void:
	race.track.sample(s, _T)
	var off := absf(x) > Track.RH + 0.2
	var on := inp.nitro and nitro > 0.02 and v > 8.0 and not airborne
	if on and not nitro_on:
		race.ev.nitro_started(self)
	nitro = maxf(0.0, nitro - dt * 0.24 / nitro_cap) if on else minf(1.0, nitro + dt * 0.028)
	nitro_on = on
	# slipstream: tuck in behind another rider for a tow
	var tow := 0.0
	if v > 28.0:
		for q in race.bikers:
			if q == self or q.out or q.state != St.RIDE: continue
			var ds := q.s - s
			if ds > 2.5 and ds < 24.0 and absf(q.x - x) < 1.3:
				tow = maxf(tow, 1.0 - (ds - 2.5) / 21.5)
	draft = U.damp(draft, tow, 2.5 if tow > draft else 4.0, dt)
	var top := vmax * (1.24 if on else 1.0) * (1.0 - dmg * 0.0016) * (1.0 + draft * 0.07)
	var a := 0.0
	if not airborne:
		if inp.throttle > 0.0: a += accel * inp.throttle * (1.9 if on else 1.0) * (1.0 + draft * 0.35) * maxf(0.0, 1.0 - pow(v / top, 2.4))
		else: a -= 1.2 + v * 0.035
		if v > top: a -= (v - top) * 0.8
		if inp.brake > 0.0: a -= (23.0 if race.def.wet else 27.0) * inp.brake
		a -= 9.81 * _T.ty * 0.55
		if off:
			var lim := vmax * 0.5
			a -= 2.5
			if v > lim: a -= (v - lim) * 1.5
	accel_now = a
	braking = inp.brake > 0.0
	v = maxf(0.0, v + a * dt)
	var sf := clampf(v / 10.0, 0.0, 1.0)
	var rate := lerpf(7.0, 10.5, clampf(v / 60.0, 0.0, 1.0)) * handling * (0.7 if off else 1.0)
	# the bike has to roll into a turn: steering gets heavier with speed
	if not airborne:
		vx = U.damp(vx, inp.steer * rate * sf, lerpf(8.5, 5.2, clampf(v / 70.0, 0.0, 1.0)), dt)
	# bends push the bike wide with the square of speed: carry too much and you run out of road
	drift = 0.0 if airborne else _T.curv * v * v * (0.106 if race.def.wet else 0.096)
	sliding = absf(drift) > 4.6 and not off
	steer_in = inp.steer


func ride_ai(dt: float) -> void:
	var p := race.target_for(self)
	race.track.sample(s, _T)
	var vt := vmax
	var gap := p.s - s
	if not is_cop:
		if gap > 140.0: vt *= 1.08
		elif gap < -260.0: vt *= 0.9
		elif gap < -120.0: vt *= 0.96
	vt *= 1.0 - minf(0.2, absf(_T.curv) * 16.0)
	if finished: vt = 16.0
	lane_t -= dt
	if lane_t <= 0.0:
		lane_t = 3.0 + race.rnd.f() * 6.0
		lane_x = (race.rnd.f() * 2.0 - 1.0) * 3.9
	var tx := lane_x
	var brake := false
	var look := 14.0 + v * 0.9
	for c in race.traffic.near(self):
		if not c.active: continue
		var ds := c.s - s
		if c.dir < 0:
			if ds > 0.0 and ds < 60.0 + (v - c.v) * 2.2 and absf(c.x - tx) < c.half_w + 1.3: tx = c.x + c.half_w + 1.6
		elif ds > -2.0 and ds < look and v > c.v - 2.0 and absf(c.x - tx) < c.half_w + 1.2:
			var left := c.x - c.half_w - 1.5
			var right := c.x + c.half_w + 1.5
			tx = right if right < Track.RH - 0.8 else left
			if ds < 9.0 and absf(c.x - x) < c.half_w + 0.7: brake = true
	# pick a fight with the player
	var ds_p := p.s - s
	var dx_p := p.x - x
	eng_cd -= dt
	var can_fight := p.state == St.RIDE and not p.finished and not finished and race.racing() and (is_cop or aggr > 0.2)
	if can_fight and absf(ds_p) < 14.0 and eng_cd <= 0.0 and eng_t <= 0.0 and (is_cop or race.rnd.f() < aggr * dt * 1.3):
		eng_t = 8.0 if is_cop else 3.0 + race.rnd.f() * 4.0
	if eng_t > 0.0 or is_cop:
		eng_t -= dt
		if eng_t <= 0.0: eng_cd = 5.0 + race.rnd.f() * 7.0
		if can_fight and absf(ds_p) < 16.0:
			var side := -1.0 if dx_p >= 0.0 else 1.0
			tx = p.x + side * 1.15
			vt = clampf(p.v + ds_p * 1.6, v - 12.0, vmax * 1.08)
			var reach: float = Cfg.WEAPONS[weapon].reach if weapon else Cfg.FIST.reach
			if absf(ds_p) < 1.5 and absf(dx_p) > 0.45 and absf(dx_p) < reach and atk_cd <= 0.0 and atk == null and p.inv <= 0.0:
				if race.rnd.f() < (0.6 + aggr) * dt * 2.4:
					attack(race.rnd.f() < (0.1 if weapon else 0.22), 1 if dx_p > 0.0 else -1)
	if is_cop and race.racing():
		# police shadow the player: close fast from behind, brake hard when ahead, park beside a downed rider
		var riding := p.state == St.RIDE
		var d := (p.s if riding else p.rs) - s
		vt = clampf((p.v if riding else 0.0) + signf(d) * sqrt(32.0 * maxf(0.0, absf(d) - 1.5)), 0.0, vmax)
		if not riding: tx = p.rx + 1.6
	tx = clampf(tx, -Track.RH + 0.6, Track.RH - 0.6)
	vx = U.damp(vx, clampf((tx - x) * 2.2, -5.5, 5.5), 5.0, dt)
	var acc := -22.0 if brake else clampf((vt - v) * (3.0 if is_cop else 1.5), -26.0 if is_cop else -14.0, accel)
	v = maxf(0.0, v + acc * dt)
	drift = 0.0
	steer_in = clampf(vx / 6.0, -1.0, 1.0)
	accel_now = acc
	braking = brake


func integrate(dt: float) -> void:
	var tr := race.track
	s_prev = s
	s = minf(tr.length - 30.0, s + v * dt)
	x += (vx + drift + push_vx) * dt
	push_vx = U.damp(push_vx, 0.0, 4.5, dt)
	scrape = maxf(0.0, scrape - dt * 6.0)
	var hw := 0.38
	if x < -race.wall_l + hw and _wall(-1, -race.wall_l + hw, dt): return
	if x > race.wall_r - hw and _wall(1, race.wall_r - hw, dt): return
	if absf(x) > 26.0:
		x = signf(x) * 26.0
		vx = 0.0
	if not is_player and absf(x) > Track.RH + 1.6:
		crash("offroad", signf(x) * 2.0)
		return

	tr.sample(s, _T)
	var gy := tr.ground_y(_T, x)
	var gvy := v * _T.ty
	if airborne:
		vy -= GRAV * dt
		y += vy * dt
		air_t += dt
		if y <= gy:
			y = gy
			airborne = false
			race.on_land(self, gvy - vy, air_t)
	elif is_player and v > 34.0 and absf(x) < Track.RH and gvy_prev - gvy > GRAV * dt:
		airborne = true
		air_t = 0.0
		vy = gvy_prev
		y += vy * dt
		if y < gy:
			y = gy
			airborne = false
	else: y = gy
	gvy_prev = gvy
	air = y - gy

	var lean_t := clampf(steer_in * 0.5 * clampf(v / 15.0, 0.0, 1.0) - atan(_T.curv * v * v / 9.81) * 0.62, -0.8, 0.8)
	lean = U.damp(lean, lean_t, 6.0, dt)
	yaw = U.damp(yaw, atan2(vx + push_vx, maxf(v, 8.0)), 10.0, dt)
	var pt: float
	if airborne: pt = clampf(vy * 0.02, -0.3, 0.25)
	elif accel_now > 0.0: pt = clampf(accel_now / 26.0, 0.0, 1.0) * 0.09 * (1.0 - clampf(v / 45.0, 0.0, 1.0))
	else: pt = clampf(accel_now / 26.0, -1.0, 0.0) * 0.04
	pitch = U.damp(pitch, pt, 8.0, dt)

	if is_player and absf(x) > Track.RH + 0.3 and v > 5.0:
		var b := int(s / 30.0)
		for k in range(b - 1, b + 2):
			for q: Vector3 in race.obstacles.get(k, []):       # (s, x, radius)
				if q.x > s_prev - 0.9 - q.z and q.x < s + 0.9 + q.z and absf(q.y - x) < 0.42 + q.z:
					crash("obstacle", -signf(x) * 1.5)
					return
	if not finished and s >= tr.finish:
		finished = true
		race.on_finish(self)


func _wall(side: int, xc: float, dt: float) -> bool:
	var vlat := (vx + drift + push_vx) * side
	x = xc
	if vlat > 8.0 and v > 28.0:
		crash("wall", -side * 2.5)
		return true
	vx = -side * clampf(vlat * 0.3, 0.5, 2.5)
	push_vx = 0.0
	if v > 6.0:
		v *= exp(-0.45 * dt)
		scrape = 1.0
		race.on_scrape(self, side, dt)
	return false


# ---------------------------------------------------------------- combat
func attack(kick: bool, side: int) -> void:
	if atk != null or state != St.RIDE: return
	var w := "" if kick else weapon
	atk = Attack.new()
	atk.kick = kick
	atk.side = side
	atk.dur = Cfg.KICK.dur if kick else Cfg.WEAPONS[w].dur if w else Cfg.FIST.dur
	atk.hit = remote
	atk.weapon = w
	atk_seq = (atk_seq + 1) % 1000
	race.ev.swing(self)


func _combat(dt: float) -> void:
	if inv > 0.0: inv -= dt
	if hit_t > 0.0: hit_t -= dt
	if regen_t > 0.0: regen_t -= dt
	elif is_player and state == St.RIDE: health = minf(max_health, health + dt * 3.0)
	var a := atk
	if a == null:
		atk_cd -= dt
		return
	a.t += dt
	# a weapon is raised first and lands later in the swing than a jab
	if not a.hit and a.t >= a.dur * (0.56 if a.weapon else 0.42):
		a.hit = true
		_resolve(a)
	if a.t >= a.dur:
		atk = null
		atk_cd = 0.06 if is_player else 0.9 + race.rnd.f() * 1.3


func _resolve(a: Attack) -> void:
	var spec: Dictionary = Cfg.KICK if a.kick else Cfg.WEAPONS[a.weapon] if a.weapon else Cfg.FIST
	var best: Biker = null
	var bd := 1e9
	for q in race.bikers:
		if q == self or q.state != St.RIDE or q.inv > 0.0 or q.out: continue
		if not human and not q.human: continue
		var ds := q.s - s
		var dx := (q.x - x) * a.side
		if absf(ds) < 1.8 and dx > 0.3 and dx < spec.reach:
			var d := absf(ds) + dx
			if d < bd:
				bd = d
				best = q
	if best == null: return
	var h := Hit.new()
	h.dmg = spec.dmg * (1.25 if is_player else 0.8)
	h.side = a.side
	h.push = spec.push
	h.kick = a.kick
	h.weapon = a.weapon
	h.lethal = not a.kick and a.weapon != "" and Cfg.WEAPONS[a.weapon].lethal
	race.strike(self, best, h)


func take_hit(h: Hit, by: Biker) -> void:
	var d := h.dmg * (1.0 - armor)
	health -= d
	push_vx += h.side * h.push
	hit_t = 0.25
	regen_t = 4.0
	last_weapon_hit = h.weapon
	if not human:
		eng_t = maxf(eng_t, 2.5)
		eng_cd = 0.0
	race.on_hit(by, self, d, h)
	if health > 0.0: return
	health = 0.0
	if h.lethal: dead = true
	elif h.weapon == "bat": dazed = 1.8               # a bat leaves you on the tarmac for a while
	crash("dead" if h.lethal else "ko", h.side * 3.2, by)


# ----------------------------------------------------------------- crash
func crash(cause: String, kick_x := 0.0, by: Biker = null) -> void:
	if state != St.RIDE: return
	state = St.CRASH
	st_t = 0.0
	atk = null
	nitro_on = false
	airborne = false
	crashes += 1
	roll_yaw = (1.0 if kick_x >= 0.0 else -1.0) * (1.0 + race.rnd.f() * 0.5)
	rs = s; rx = x; ry = 1.0 + air; rvs = v * 0.82; rvx = (vx + push_vx) * 0.5 + kick_x
	rvy = 3.5 + minf(6.0, v * 0.07); rang = 0.0; rspin = clampf(v * 0.2, 4.0, 13.0)
	bike_roll_t = (-1.0 if kick_x >= 0.0 else 1.0) * 1.42
	bike_spin = (race.rnd.f() - 0.5) * 3.0
	vx = -kick_x * 0.4
	push_vx = 0.0
	drift = 0.0
	race.ev.thrown(self)
	race.on_crash(self, cause, by)


func _crashed(dt: float) -> void:
	v = maxf(0.0, v - (14.0 + v * 0.25) * dt)
	s = minf(race.track.length - 30.0, s + v * dt)
	x += vx * dt
	vx = U.damp(vx, 0.0, 2.0, dt)
	var lim_l := race.wall_l - 0.5 if race.wall_l < 90.0 else 13.0
	var lim_r := race.wall_r - 0.5 if race.wall_r < 90.0 else 13.0
	x = clampf(x, -lim_l, lim_r)
	lean = U.damp(lean, 0.0 if state == St.MOUNT else bike_roll_t, 9.0, dt)
	yaw += bike_spin * dt * clampf(v / 20.0, 0.0, 1.0)
	pitch = U.damp(pitch, 0.0, 6.0, dt)
	if v > 3.0: race.ev.slide(self, dt)
	st_t += dt
	match state:
		St.CRASH:
			rvy -= GRAV * dt
			ry += rvy * dt
			rs += rvs * dt
			rx += rvx * dt
			if ry <= 0.32:
				ry = 0.32
				if rvy < -3.0:
					rvy = -rvy * 0.32
					race.ev.body_hit(self)
				else: rvy = 0.0
				rvs = maxf(0.0, rvs - (13.0 + rvs * 0.6) * dt)
				rvx = U.damp(rvx, 0.0, 3.0, dt)
			rx = clampf(rx, -lim_l, lim_r)
			rang += rspin * dt * clampf(rvs / 8.0, 0.12, 1.0)
			if (rvs < 1.2 and ry <= 0.33 and v < 1.5) or st_t > 4.5:
				state = St.DOWN
				st_t = 0.0
		St.DOWN:
			if dead:
				state = St.DEAD
				st_t = 0.0
			elif st_t > (0.5 if is_player else 0.9) + dazed:
				state = St.RUN
				st_t = 0.0
				dazed = 0.0
		St.DEAD: pass          # this rider's race is over: stay where they fell
		St.RUN:
			var ds := s - rs
			var dx := x - rx
			var d := sqrt(ds * ds + dx * dx)
			var sp := maxf(8.5, d / 1.5)
			if d < 1.0 or st_t > 4.0:
				state = St.MOUNT
				st_t = 0.0
			else:
				rs += ds / d * sp * dt
				rx += dx / d * sp * dt
				run_dir = 1 if ds >= 0.0 else -1
				run_phase += dt * 13.0
		St.MOUNT:
			if st_t > 0.38 and not remote: _remount()      # a remote rider remounts when their phone says so


func _remount() -> void:
	state = St.RIDE
	v = 0.0; vx = 0.0; push_vx = 0.0; lean = 0.0; yaw = 0.0; inv = 1.6; gvy_prev = 0.0
	if absf(x) > Track.RH - 0.7: x = signf(x) * (Track.RH - 0.9)
	health = maxf(health, max_health * (0.6 if is_player else 0.5))
	race.ev.attached(self)


func update(dt: float, inp: Controls, now: float) -> void:
	if out: return
	if remote:
		_remote(dt, now)
		_combat(dt)
		return
	if state == St.RIDE:
		if is_player and not finished and inp != null: ride_player(dt, inp)
		else: ride_ai(dt)
		integrate(dt)
	else: _crashed(dt)
	_combat(dt)


# --------------------------------------------------------------- network
static func _r2(q: float) -> float:
	return floorf(q * 100.0 + 0.5) / 100.0


# Compact record of this rider for the link.
func rec() -> Array:
	return [id, _r2(s), _r2(x), _r2(v), _r2(vx + push_vx), _r2(lean), _r2(air), state, U.jround(health),
		WCODE.find(weapon), atk_seq, 0 if atk == null else (2 if atk.kick else 1) * atk.side, crashes,
		(1 if finished else 0) | (2 if out else 0) | (4 if dead else 0) | (8 if nitro_on else 0) | (16 if braking else 0), _r2(finish_t) if finished else 0.0]


# Take a record from the phone that owns this rider.
func apply_net(r: Array, now: float) -> void:
	var fl := int(r[13])
	var st := int(r[7])
	var w: String = WCODE[clampi(int(r[9]), 0, 5)]
	net = {"t": now, "s": float(r[1]), "x": float(r[2]), "v": float(r[3]), "vx": float(r[4]), "lean": float(r[5]), "air": float(r[6])}
	health = r[8]
	nitro_on = fl & 8
	braking = fl & 16
	out = fl & 2
	if w != weapon: set_weapon(w)
	if fl & 4: dead = true
	if st != St.RIDE and state == St.RIDE:
		s = r[1]; x = r[2]; v = r[3]
		crash("dead" if dead else "net", (race.rnd.f() - 0.5) * 5.0)
	elif st == St.RIDE and state != St.RIDE and st_t > 0.25 and not dead:
		s = r[1]; x = r[2]
		_remount()
	crashes = int(r[12])
	if int(r[10]) != atk_seq:
		atk_seq = int(r[10])
		var a := int(r[11])
		if a and state == St.RIDE:
			atk = null
			attack(absi(a) == 2, signi(a))
			atk_seq = int(r[10])
	if fl & 1 and not finished:
		finished = true
		finish_t = r[14]
		race.on_finish(self)


# Dead reckoning between records.
func _remote(dt: float, now: float) -> void:
	if state != St.RIDE:
		_crashed(dt)
		return
	if net.is_empty(): return
	var age := clampf(now - net.t, 0.0, 0.5)
	var ts: float = net.s + net.v * age
	var tx: float = net.x + net.vx * age
	var k := 1.0 - exp(-9.0 * dt)
	s_prev = s
	v = net.v
	vx = net.vx
	s += v * dt
	x += vx * dt
	if absf(ts - s) > 45.0:
		s = ts
		x = tx
	else:
		s += (ts - s) * k
		x += (tx - x) * k
	s = clampf(s, 0.0, race.track.length - 30.0)
	race.track.sample(s, _T)
	air = U.damp(air, net.air, 12.0, dt)
	y = race.track.ground_y(_T, x) + air
	lean = U.damp(lean, net.lean, 10.0, dt)
	yaw = U.damp(yaw, atan2(vx, maxf(v, 8.0)), 10.0, dt)
	pitch = U.damp(pitch, 0.0, 8.0, dt)
	steer_in = clampf(vx / 6.0, -1.0, 1.0)
	accel_now = 0.0
	drift = 0.0
