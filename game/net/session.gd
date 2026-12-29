# Multiplayer session for 2 to 4 phones. One phone hosts and owns the world (AI riders, the start, the shared clock); every
# phone owns its own rider. Riders travel as small records; blows travel as events to the phone that owns the victim.
# The link underneath is pluggable: Bluetooth through the Android plugin, or an in-process one for tests.
class_name Session
extends RefCounted

const SNAP := 1.0 / 12.0
const STATE := 1.0 / 15.0
const MAX_PLAYERS := 4
const GRID := 10
const SKINS := ["#c99672", "#8d5a3c", "#e0b089", "#5d3b28"]
const STATUS := {"hosting": "Waiting for riders to join", "scanning": "Searching for a host nearby", "scandone": "Search finished", "connecting": "Connecting",
	"off": "Bluetooth is switched off", "denied": "Bluetooth permission was not granted", "none": "This phone has no Bluetooth"}

var g_mp := {}                      # the race this session is running, for Race.mp
var g: Object                      # Main, or a stand-in in tests: race, save, sel_bike, sel_track, mp_load, mp_go, mp_ended, mp_lobby, say
var link: Link
var host: bool
var stage := "lobby"               # lobby -> loading -> race
var players: Array = []            # {id, peer, name, bike, skin, ready}
var my_id := 0
var linked := false
var devices: Array = []
var status := ""
var level := 0
var offset := 0.0
var rtt := 9.0
var closed := false
var _ping_t := 0.0
var _send_t := 0.0
var _load_t := 0.0


func _init(game: Object, l: Link, role: String) -> void:
	g = game
	link = l
	host = role == "host"
	my_id = 0 if host else -1
	linked = host
	level = g.sel_track
	if host: players.append({"id": 0, "peer": -1, "name": _name(0), "bike": g.sel_bike, "skin": SKINS[0], "ready": false})
	link.start(role)


func _name(id: int) -> String:
	var n: String = g.save.name.strip_edges().left(10)
	return n if n != "" else "RIDER %d" % (id + 1)


static func now() -> float: return Time.get_ticks_usec() / 1e6
func time() -> float: return now() + offset
func _ui() -> void: g.mp_lobby()
func _send(peer: int, m: Array) -> void: link.send(peer, JSON.stringify(m))


func _player(peer: int) -> Dictionary:
	for p: Dictionary in players: if int(p.get("peer", -2)) == peer: return p
	return {}


func _peer_of(id: int) -> int:
	for p: Dictionary in players: if int(p.id) == id: return int(p.get("peer", -2))
	return -2


# --------------------------------------------------------------- lobby
func scan() -> void:
	devices.clear()
	link.scan()
	_ui()


func join(address: String) -> void:
	status = "Connecting"
	link.join(address)
	_ui()


func _lobby() -> void:
	var list := players.map(func(p: Dictionary) -> Dictionary: return {"id": p.id, "name": p.name, "bike": p.bike})
	for p: Dictionary in players: if p.peer >= 0: _send(p.peer, ["lob", list, level, p.id])
	_ui()


# Host: build the roster and tell everyone to load the level.
func start() -> void:
	if not host or players.size() < 2 or stage == "loading": return
	stage = "loading"
	_load_t = now()
	var roster := players.map(func(p: Dictionary) -> Dictionary: return {"id": p.id, "human": true, "name": p.name, "bike": p.bike, "skin": p.skin})
	var k := 0
	while roster.size() < GRID:
		roster.append({"id": MAX_PLAYERS + k, "human": false, "rival": k % Cfg.RIVALS.size()})
		k += 1
	for p: Dictionary in players:
		p.ready = false
		if p.peer >= 0: _send(p.peer, ["load", level, roster])
	g.mp_load({"roster": roster, "myId": 0, "host": true, "level": level}, func() -> void: players[0].ready = true)


func _go() -> void:
	var t0 := time() + 0.7
	stage = "race"
	_send_t = 0.0
	for p: Dictionary in players: if p.peer >= 0: _send(p.peer, ["go", t0])
	g.mp_go(t0)


# ---------------------------------------------------------------- race
# The blow lands on a rider another phone owns: route it there.
func send_hit(by_id: int, to_id: int, h: Hit, snatch: String) -> void:
	var m := ["hit", by_id, to_id, snappedf(h.dmg, 0.1), h.side, h.push, int(h.kick), h.weapon, int(h.lethal), snatch]
	if host:
		var peer := _peer_of(to_id)
		if peer >= 0: _send(peer, m)
	else: _send(0, m)


func send_credit(to_id: int, victim_id: int, dead: bool) -> void:
	var m := ["cr", to_id, victim_id, int(dead)]
	if host:
		var peer := _peer_of(to_id)
		if peer >= 0: _send(peer, m)
	else: _send(0, m)


static func _str(v: Variant) -> String: return v if v is String else ""


func _hit(m: Array) -> void:
	if g.race == null or m.size() < 10: return
	var h := Hit.new()
	h.dmg = float(m[3])
	h.side = int(m[4])
	h.push = float(m[5])
	h.kick = int(m[6]) != 0
	h.weapon = _str(m[7]) if Cfg.WEAPONS.has(_str(m[7])) else ""
	h.lethal = int(m[8]) != 0
	g.race.mp_hit(int(m[1]), int(m[2]), h, _str(m[9]) if Cfg.WEAPONS.has(_str(m[9])) else "")


func _on_host(peer: int, m: Array) -> void:
	var k: String = _str(m[0])
	var pl := _player(peer)
	if k == "hi":
		if not pl.is_empty(): return
		if stage != "lobby" or players.size() >= MAX_PLAYERS:
			_send(peer, ["no", "That race has already started" if stage != "lobby" else "That race is full"])
			return
		var id := 1
		while players.any(func(p: Dictionary) -> bool: return p.id == id): id += 1
		var nm := _str(m[1]).left(10)
		players.append({"id": id, "peer": peer, "name": nm if nm != "" else "RIDER %d" % (id + 1), "bike": clampi(int(m[2]), 0, Cfg.BIKES.size() - 1), "skin": SKINS[id], "ready": false})
		_lobby()
	elif k == "p": _send(peer, ["q", m[1], time()])
	elif pl.is_empty(): return
	elif k == "rdy": pl.ready = true
	elif k == "st":
		var b: Biker = g.race.by_id.get(int(pl.id)) if g.race != null else null
		if b != null and b.remote and m[2] is Array and int(m[2][0]) == int(pl.id): b.apply_net(m[2], float(m[1]))
	elif k == "hit":
		if int(m[1]) != int(pl.id): return
		var p2 := _peer_of(int(m[2]))
		if p2 >= 0: _send(p2, m)
		else: _hit(m)
	elif k == "cr":
		if int(m[1]) == 0:
			if g.race != null: g.race.mp_credit(int(m[2]), int(m[3]) != 0)
		else:
			var p2 := _peer_of(int(m[1]))
			if p2 >= 0: _send(p2, m)
	elif k == "bye": _gone(peer)


func _on_client(m: Array) -> void:
	var k: String = _str(m[0])
	if k == "lob":
		players = m[1]
		level = clampi(int(m[2]), 0, Cfg.TRACKS.size() - 1)
		my_id = int(m[3])
		stage = "lobby"
		status = ""
		_ui()
	elif k == "q":
		var t := now()
		var r := t - float(m[1])
		if r <= rtt * 1.5:
			rtt = minf(rtt, r)
			offset = float(m[2]) + r / 2.0 - t
	elif k == "load":
		stage = "loading"
		level = clampi(int(m[1]), 0, Cfg.TRACKS.size() - 1)
		g.mp_load({"roster": m[2], "myId": my_id, "host": false, "level": level}, func() -> void: _send(0, ["rdy"]))
	elif k == "go":
		stage = "race"
		_send_t = 0.0
		g.mp_go(float(m[1]))
	elif k == "sn":
		if g.race != null and stage == "race":
			for r: Array in m[2]:
				var b: Biker = g.race.by_id.get(int(r[0]))
				if b != null and b.remote: b.apply_net(r, float(m[1]))
	elif k == "hit": _hit(m)
	elif k == "cr":
		if g.race != null: g.race.mp_credit(int(m[2]), int(m[3]) != 0)
	elif k == "no" or k == "end": _ended(_str(m[1]))


func _gone(peer: int) -> void:
	var pl := _player(peer)
	if pl.is_empty(): return
	players.erase(pl)
	link.drop(peer)
	var b: Biker = g.race.by_id.get(int(pl.id)) if g.race != null and stage == "race" else null
	if b != null:
		b.out = true
		g.say(str(pl.name).to_upper() + " LEFT THE RACE", "warn")
	if stage == "lobby": _lobby()


func _ended(text: String) -> void:
	if closed: return
	closed = true
	link.close()
	g.mp_ended(text if text != "" else "The race was closed")


func update() -> void:
	if closed: return
	var t := now()
	for q: Array in link.poll():                   # [kind, peer, text]
		var kind: String = q[0]
		var peer: int = q[1]
		var text: String = q[2]
		if kind == "msg":
			var m: Variant = JSON.parse_string(text)
			if not m is Array or m.is_empty(): continue
			if host: _on_host(peer, m)
			else: _on_client(m)
		elif kind == "open":
			if not host:
				linked = true
				status = "Joined, waiting for the host"
				_send(0, ["hi", _name(1), g.sel_bike])
				_ping_t = 0.0
				_ui()
		elif kind == "close":
			if host: _gone(peer)
			else:
				_ended("The host left the race" if linked else "Could not reach the host")
				return
		elif kind == "device":
			var d := text.split("|")
			if d.size() >= 3 and not devices.any(func(e: Dictionary) -> bool: return e.address == d[0]):
				devices.append({"address": d[0], "name": d[1] if d[1] != "" else d[0], "paired": d[2] == "1"})
				_ui()
		elif kind == "state":
			status = STATUS.get(text, text)
			_ui()
		elif kind == "error":
			status = text
			_ui()
		if closed: return
	var live: bool = g.race != null and g.race.mp.get("live", false)
	if not host:
		# keep the clock offset fresh; ping faster before the race than during it
		if linked and t - _ping_t > (2.0 if stage == "race" else 0.4):
			_ping_t = t
			rtt *= 1.02
			_send(0, ["p", t])
		if stage == "race" and live and t - _send_t > STATE:
			_send_t = t
			_send(0, ["st", time(), g.race.player.rec()])
		return
	if stage == "loading" and players[0].ready and (players.all(func(p: Dictionary) -> bool: return p.ready) or t - _load_t > 40.0):
		for p: Dictionary in players.filter(func(q: Dictionary) -> bool: return not q.ready): _gone(p.peer)       # too slow to load: race without them
		_go()
	if stage == "race" and live and t - _send_t > SNAP:
		_send_t = t
		var st := time()
		var recs: Array = g.race.bikers.map(func(b: Biker) -> Array: return b.rec())
		for p: Dictionary in players:
			if p.peer >= 0: _send(p.peer, ["sn", st, recs.filter(func(r: Array) -> bool: return int(r[0]) != int(p.id))])


func close() -> void:
	if closed: return
	closed = true
	if host: _send(-1, ["end", "The host closed the race"])
	elif linked: _send(0, ["bye"])
	link.close()
