# Moves lines of text between the host (peer 0 from a client's side) and up to three clients (peers 1 to 3 from the host's).
class_name Link
extends RefCounted


func start(_role: String) -> void: pass
func scan() -> void: pass
func join(_address: String) -> void: pass
func send(_peer: int, _line: String) -> void: pass
func poll() -> Array: return []           # [[kind, peer, text]]: open, close, msg, device, state, error
func drop(_peer: int) -> void: pass
func close() -> void: pass


# Bluetooth, through the RiotLink Android plugin (android/plugin).
class Bt:
	extends Link
	var n: Object = Engine.get_singleton("RiotLink") if Engine.has_singleton("RiotLink") else null

	func start(role: String) -> void:
		if role == "host": n.btHost()
		else: n.btScan()

	func scan() -> void: n.btScan()
	func join(a: String) -> void: n.btConnect(a)
	func send(peer: int, line: String) -> void: n.btSend(peer, line)

	func poll() -> Array:
		var s: String = n.btPoll()
		if s == "": return []
		var out := []
		for l in s.split("\n"):
			var i := l.find("|")
			var j := l.find("|", i + 1)
			if i > 0 and j > 0: out.append([l.left(i), int(l.substr(i + 1, j - i - 1)), l.substr(j + 1)])
		return out

	func close() -> void: n.btClose()


# Two or more sessions in one process, for tests. Lines can be held back to imitate a slow link.
class Loop:
	extends Link
	static var hosts: Array = []
	var q := []
	var peers := {}
	var up: Loop = null
	var id := 0
	var delay := 0.0

	func start(role: String) -> void:
		if role == "host":
			hosts.append(self)
			q.append([0.0, "state", -1, "hosting"])
			return
		if hosts.is_empty(): return
		up = hosts[-1]
		id = 1
		while up.peers.has(id): id += 1
		up.peers[id] = self
		up.q.append([0.0, "open", id, "Test %d" % id])
		q.append([0.0, "open", 0, "Host"])

	func _put(to: Loop, kind: String, peer: int, text: String) -> void: to.q.append([Time.get_ticks_usec() / 1e6 + delay, kind, peer, text])

	func send(peer: int, line: String) -> void:
		if up != null: _put(up, "msg", id, line)
		else:
			for k: int in peers: if peer < 0 or k == peer: _put(peers[k], "msg", 0, line)

	func poll() -> Array:
		var t := Time.get_ticks_usec() / 1e6
		var out := []
		while not q.is_empty() and q[0][0] <= t:
			var e: Array = q.pop_front()
			out.append([e[1], e[2], e[3]])
		return out

	func drop(peer: int) -> void: peers.erase(peer)

	func close() -> void:
		if up != null:
			_put(up, "close", id, "")
			up.peers.erase(id)
			up = null
		else:
			for k: int in peers: _put(peers[k], "close", 0, "")
			hosts.erase(self)
