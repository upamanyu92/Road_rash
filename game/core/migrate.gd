# Brings a career over from the 1.x version of the game, a WebView app that kept its save in the browser's localStorage. That
# is a LevelDB database inside this app's own data folder, so after an update it is still there to be read. This reads just
# enough of the format to find one key: write-ahead logs and sorted tables, with snappy decompression.
class_name Migrate

const KEY := "redline-riot-v1"


# Godot cannot open the browser's folder itself; the plugin makes a copy that it can (RiotLink.oldSave).
static func run(s: SaveGame) -> bool:
	if s.migrated or not Engine.has_singleton("RiotLink"): return false
	var dir := str(Engine.get_singleton("RiotLink").oldSave())
	if dir == "": return false
	var ok := take(dir, s)
	for f in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
	if not ok: print("RIOT found the 1.x browser storage, but no save in it")
	return ok


static func take(dir: String, s: SaveGame) -> bool:
	var j := find(dir)
	var d: Variant = JSON.parse_string(j) if j != "" else null
	if not d is Dictionary: return false
	s.apply(d)
	s.migrated = true
	s.store()
	print("RIOT took over a 1.x save: %d levels cleared, $%d, sound %s" % [s.cleared, s.cash, "off" if s.muted else "on"])
	return true


# The newest value of KEY in the database, or "".
static func find(dir: String) -> String:
	var best := [-1, ""]                  # [sequence number, value]
	if not DirAccess.dir_exists_absolute(dir): return ""
	for f in DirAccess.get_files_at(dir):
		var b := PackedByteArray()
		if f.ends_with(".log") or f.ends_with(".ldb") or f.ends_with(".sst"): b = FileAccess.get_file_as_bytes(dir.path_join(f))
		if b.size() < 12: continue
		if f.ends_with(".log"): _log(b, best)
		else: _table(b, best)
	return best[1]


# localStorage keys look like "_file://\0\1name"; a leading byte says whether text is Latin-1 (1) or UTF-16 (0).
static func _offer(key: PackedByteArray, val: PackedByteArray, seq: int, live: bool, best: Array) -> void:
	if seq <= best[0] or not key.slice(1).get_string_from_ascii().begins_with("file://"): return
	var z := key.find(0)
	if z < 0 or _text(key.slice(z + 1)) != KEY: return
	best[0] = seq
	best[1] = _text(val) if live else ""


static func _text(b: PackedByteArray) -> String:
	if b.is_empty(): return ""
	return b.slice(1).get_string_from_utf16() if b[0] == 0 else _latin(b.slice(1))


static func _latin(b: PackedByteArray) -> String:
	var s := ""
	for c in b: s += char(c)
	return s


static func _varint(b: PackedByteArray, at: Array) -> int:
	var v := 0
	var sh := 0
	while at[0] < b.size() and sh < 63:
		var c := b[at[0]]
		at[0] += 1
		v |= (c & 127) << sh
		if c < 128: break
		sh += 7
	return v


# ----------------------------------------------------- write-ahead log
static func _log(b: PackedByteArray, best: Array) -> void:
	var at := 0
	var rec := PackedByteArray()
	while at + 7 <= b.size():
		var left := 32768 - at % 32768
		if left < 7:
			at += left
			continue
		var n := b.decode_u16(at + 4)
		var type := b[at + 6]
		at += 7
		if type == 0 or at + n > b.size(): break
		var part := b.slice(at, at + n)
		at += n
		if type == 1 or type == 2: rec = part
		else: rec.append_array(part)
		if type == 1 or type == 4: _batch(rec, best)


static func _batch(b: PackedByteArray, best: Array) -> void:
	if b.size() < 12: return
	var seq := b.decode_u64(0)
	var cnt := b.decode_u32(8)
	var at := [12]
	for i in cnt:
		if at[0] >= b.size(): return
		var live := b[at[0]] == 1
		at[0] += 1
		var kn := _varint(b, at)
		var k := b.slice(at[0], at[0] + kn)
		at[0] += kn
		var v := PackedByteArray()
		if live:
			var vn := _varint(b, at)
			v = b.slice(at[0], at[0] + vn)
			at[0] += vn
		_offer(k, v, seq + i, live, best)


# -------------------------------------------------------- sorted table
static func _table(b: PackedByteArray, best: Array) -> void:
	if b.size() < 48 or b.decode_u32(b.size() - 8) != 0x8b80fb57: return
	var at := [b.size() - 48]
	_varint(b, at)                        # the meta index: not needed
	_varint(b, at)
	var o := _varint(b, at)
	var n := _varint(b, at)
	for e: Array in _entries(_block(b, o, n)):
		var h := [0]
		var bo := _varint(e[1], h)
		var bn := _varint(e[1], h)
		for q: Array in _entries(_block(b, bo, bn)):
			var k: PackedByteArray = q[0]
			if k.size() < 8: continue
			var tag := k.decode_u64(k.size() - 8)
			_offer(k.slice(0, k.size() - 8), q[1], tag >> 8, (tag & 255) == 1, best)


static func _block(b: PackedByteArray, o: int, n: int) -> PackedByteArray:
	if o < 0 or n <= 0 or o + n >= b.size(): return PackedByteArray()
	var d := b.slice(o, o + n)
	return _snappy(d) if b[o + n] == 1 else d


static func _entries(b: PackedByteArray) -> Array:
	var out := []
	if b.size() < 4: return out
	var end := b.size() - 4 - 4 * b.decode_u32(b.size() - 4)
	var at := [0]
	var key := PackedByteArray()
	while at[0] < end:
		var same := _varint(b, at)
		var more := _varint(b, at)
		var vn := _varint(b, at)
		key = key.slice(0, same)
		key.append_array(b.slice(at[0], at[0] + more))
		at[0] += more
		out.append([key.duplicate(), b.slice(at[0], at[0] + vn)])
		at[0] += vn
	return out


static func _snappy(b: PackedByteArray) -> PackedByteArray:
	var at := [0]
	var want := _varint(b, at)
	var i: int = at[0]
	var out := PackedByteArray()
	if want > 64000000: return out
	while i < b.size() and out.size() < want:
		var t := b[i]
		i += 1
		if t & 3 == 0:                    # literal
			var n := t >> 2
			if n >= 60:
				var w := n - 59
				n = 0
				for k in w: n |= b[i + k] << (8 * k)
				i += w
			n += 1
			out.append_array(b.slice(i, i + n))
			i += n
			continue
		var len := 0
		var off := 0
		match t & 3:
			1:
				len = ((t >> 2) & 7) + 4
				off = (t >> 5) << 8 | b[i]
				i += 1
			2:
				len = (t >> 2) + 1
				off = b.decode_u16(i)
				i += 2
			3:
				len = (t >> 2) + 1
				off = b.decode_u32(i)
				i += 4
		if off <= 0 or off > out.size(): return out
		for k in len: out.append(out[out.size() - off])
	return out
