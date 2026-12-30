# Renders every sound in the game to PCM: the same oscillators, filters and envelopes the original played live, written out once
# on a worker thread and cached.
class_name Synth

const RATE := 22050
const VERSION := 2


# Mono mixing buffer.
class Buf:
	extends RefCounted
	var d := PackedFloat32Array()
	var wrap := false                   # loops: tails that run past the end come back in at the start

	func _init(sec: float, w := false) -> void:
		d.resize(int(sec * RATE))
		wrap = w

	func wav(loop := false) -> PackedByteArray:
		var b := PackedByteArray()
		b.resize(d.size() * 2)
		for i in d.size(): b.encode_s16(i * 2, int(clampf(d[i], -1.0, 1.0) * 32000.0))
		return b


static func tone(b: Buf, type: int, f0: float, f1: float, dur: float, peak: float, at := 0.0) -> void:      # 0 sine, 1 saw, 2 square, 3 triangle
	var n := int((dur + 0.005) * RATE)
	var o := int(at * RATE)
	var len := b.d.size()
	var ph := 0.0
	var f := f0
	var k := pow(maxf(20.0, f1) / f0, 1.0 / (dur * RATE))
	var att := int(0.005 * RATE)
	var e := 0.0001
	var up := pow(peak / 0.0001, 1.0 / att)
	var dn := pow(0.0001 / peak, 1.0 / (n - att))
	for i in n:
		var v: float
		match type:
			0: v = sin(ph * TAU)
			1: v = 2.0 * ph - 1.0
			2: v = 1.0 if ph < 0.5 else -1.0
			_: v = 4.0 * absf(ph - 0.5) - 1.0
		var j := o + i
		if j >= len:
			if not b.wrap: return
			j %= len
		b.d[j] += v * e
		e *= up if i < att else dn
		ph += f / RATE
		ph -= floorf(ph)
		f *= k


# Filtered noise with a sliding cutoff. ft: 0 low, 1 high, 2 band.
static func noise(b: Buf, ft: int, f0: float, f1: float, dur: float, peak: float, q := 1.0, at := 0.0, seed_ := 1) -> void:
	var n := int((dur + 0.004) * RATE)
	var o := int(at * RATE)
	var len := b.d.size()
	var att := int(0.004 * RATE)
	var e := 0.0001
	var up := pow(peak / 0.0001, 1.0 / att)
	var dn := pow(0.0001 / peak, 1.0 / (n - att))
	var r := Rng.new(seed_ * 977 + int(f0))
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var c := PackedFloat32Array([0, 0, 0, 0, 0])
	var s := r.a
	for i in n:
		if i % 32 == 0: c = _biquad(ft, f0 * pow(maxf(30.0, f1) / f0, float(i) / n), q)
		s = (s * 1103515245 + 12345) & 0x7fffffff
		var x := s / 1073741824.0 - 1.0
		var y := c[0] * x + c[1] * x1 + c[2] * x2 - c[3] * y1 - c[4] * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		var j := o + i
		if j >= len:
			if not b.wrap: return
			j %= len
		b.d[j] += y * e
		e *= up if i < att else dn


static func _biquad(ft: int, f: float, q: float) -> PackedFloat32Array:
	var w := TAU * minf(f, RATE * 0.45) / RATE
	var cs := cos(w)
	var al := sin(w) / (2.0 * q)
	var a0 := 1.0 + al
	match ft:
		0: return PackedFloat32Array([(1.0 - cs) * 0.5 / a0, (1.0 - cs) / a0, (1.0 - cs) * 0.5 / a0, -2.0 * cs / a0, (1.0 - al) / a0])
		1: return PackedFloat32Array([(1.0 + cs) * 0.5 / a0, -(1.0 + cs) / a0, (1.0 + cs) * 0.5 / a0, -2.0 * cs / a0, (1.0 - al) / a0])
	return PackedFloat32Array([al / a0, 0.0, -al / a0, -2.0 * cs / a0, (1.0 - al) / a0])


# Steady filtered noise whose end meets its start.
static func bed(sec: float, ft: int, f: float, q: float, gain: float) -> Buf:
	var b := Buf.new(sec)
	var n := b.d.size()
	var r := Rng.new(int(f) + ft)
	var src := PackedFloat32Array()
	for i in n: src.append(r.f() * 2.0 - 1.0)
	var c := _biquad(ft, f, q)
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	for pass_ in 2:                       # once round to settle the filter, once for keeps
		for i in n:
			var x := src[i]
			var y := c[0] * x + c[1] * x1 + c[2] * x2 - c[3] * y1 - c[4] * y2
			x2 = x1
			x1 = x
			y2 = y1
			y1 = y
			if pass_: b.d[i] = y * gain
	return b


# One second of engine at 100 Hz firing: two detuned saws and a sub-octave square through a low-pass and soft clipping.
static func engine(cut: float) -> Buf:
	var b := Buf.new(1.0)
	var n := b.d.size()
	var c := _biquad(0, cut, 1.6)
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	for pass_ in 2:
		for i in n:
			var t := float(i) / RATE
			var x := 0.5 * (2.0 * fmod(t * 100.0, 1.0) - 1.0) + 0.3 * (2.0 * fmod(t * 151.0, 1.0) - 1.0) + (0.22 if fmod(t * 50.0, 1.0) < 0.5 else -0.22)
			x *= 1.0 + 0.18 * sin(TAU * 25.0 * t)      # uneven firing: the lumpy bit of the note
			var y := c[0] * x + c[1] * x1 + c[2] * x2 - c[3] * y1 - c[4] * y2
			x2 = x1
			x1 = x
			y2 = y1
			y1 = y
			if pass_: b.d[i] = tanh(y * 2.6) * 0.8
	return b


static func siren() -> Buf:
	var sec := TAU / 5.2
	var b := Buf.new(sec)
	var n := b.d.size()
	var ph := 0.0
	var f := 735.0
	var c := _biquad(2, 1100.0, 0.8)
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	for pass_ in 2:
		for i in n:
			f += ((960.0 if i < n / 2 else 735.0) - f) / (0.06 * RATE)
			ph = fmod(ph + f / RATE, 1.0)
			var x := 1.0 if ph < 0.5 else -1.0
			var y := c[0] * x + c[1] * x1 + c[2] * x2 - c[3] * y1 - c[4] * y2
			x2 = x1
			x1 = x
			y2 = y1
			y1 = y
			if pass_: b.d[i] = y
	for i in 200:                         # hide the phase jump at the seam
		b.d[n - 200 + i] *= 1.0 - i / 200.0
		b.d[i] *= i / 200.0
	return b


# The synthwave loop: bass ostinato, kick, hats, snare and a pluck arpeggio. 126 bpm, four bars.
static func music() -> Buf:
	var spb := 60.0 / 126.0 / 4.0
	var b := Buf.new(spb * 64.0, true)
	for s in 64:
		var at := s * spb
		var root: float = [55.0, 43.65, 65.41, 49.0][s / 16]
		if s % 2 == 0:
			var f := root * (2.0 if s % 8 == 6 else 1.0)
			tone(b, 1, f, f, spb * 1.7, 0.2, at)
		if s % 4 == 0: tone(b, 0, 150, 42, 0.16, 0.6, at)
		if s % 4 == 2: noise(b, 1, 7000, 7000, 0.04, 0.12, 1.0, at, s)
		if s % 8 == 4: noise(b, 2, 1800, 900, 0.12, 0.22, 1.0, at, s)
		if s % 2 == 1 or s % 16 > 11:
			var f: float = root * 4.0 * [1.0, 1.5, 2.0, 3.0, 2.4, 2.0, 1.5, 3.0][s % 8]
			tone(b, 3, f, f, spb * 1.2, 0.07, at)
	return b


static func render(name_: String) -> Buf:
	var b: Buf
	match name_:
		"punch0", "punch1":
			var heavy := name_ == "punch1"
			b = Buf.new(0.16)
			tone(b, 0, 170 if heavy else 210, 55, 0.14, 0.7)
			noise(b, 0, 2200, 300, 0.09, 0.7 if heavy else 0.45)
			if heavy: tone(b, 2, 900, 300, 0.05, 0.12)
		"whoosh":
			b = Buf.new(0.18)
			noise(b, 2, 500, 1900, 0.16, 0.36, 1.5)
		"pass":
			b = Buf.new(0.42)
			noise(b, 2, 1400, 320, 0.4, 0.5, 1.2)
		"horn":
			b = Buf.new(0.52)
			tone(b, 1, 415, 410, 0.5, 0.2)
			tone(b, 1, 494, 490, 0.5, 0.17)
		"crash":
			b = Buf.new(0.95)
			noise(b, 0, 5000, 200, 0.9, 0.9)
			tone(b, 0, 120, 35, 0.4, 0.8)
			var r := Rng.new(5)
			for i in 6: tone(b, 2, 500 + r.f() * 2600, 200 + r.f() * 900, 0.2 + r.f() * 0.3, 0.07, r.f() * 0.25)
		"thud":
			b = Buf.new(0.2)
			tone(b, 0, 110, 40, 0.18, 0.7)
			noise(b, 0, 900, 150, 0.12, 0.4)
		"nitro":
			b = Buf.new(0.72)
			noise(b, 2, 300, 3200, 0.7, 0.55, 2)
			tone(b, 1, 110, 420, 0.6, 0.12)
		"beep0", "beep1":
			var hi := name_ == "beep1"
			b = Buf.new(0.52 if hi else 0.2)
			tone(b, 2, 1040 if hi else 520, 1040 if hi else 520, 0.5 if hi else 0.18, 0.2)
		"click":
			b = Buf.new(0.05)
			tone(b, 2, 1500, 900, 0.04, 0.12)
		"deny":
			b = Buf.new(0.14)
			tone(b, 2, 220, 160, 0.12, 0.16)
		"slash":
			b = Buf.new(0.22)
			noise(b, 1, 5200, 2600, 0.12, 0.4)
			tone(b, 3, 2900, 1500, 0.2, 0.2)
			tone(b, 0, 150, 60, 0.12, 0.5)
		"chain":
			b = Buf.new(0.4)
			var r := Rng.new(41)
			for i in 9: tone(b, 3, 2400 + r.f() * 3600, 1800 + r.f() * 2000, 0.05 + r.f() * 0.07, 0.14, r.f() * 0.26)
			noise(b, 1, 5200, 3200, 0.22, 0.16)
		"cash":
			b = Buf.new(0.3)
			for i in 3: tone(b, 3, [660, 880, 1320][i], [660, 880, 1320][i], 0.12, 0.28, i * 0.07)
		"win", "lose":
			var f: Array = [392, 523, 659, 784, 1046] if name_ == "win" else [392, 349, 311, 262]
			b = Buf.new(f.size() * 0.15 + 0.2)
			for i in f.size(): tone(b, 1, f[i], f[i], 0.3, 0.18, i * 0.15)
		"thunder":
			b = Buf.new(2.9)
			noise(b, 0, 900, 60, 2.6, 0.95, 0.7, 0.25)
			noise(b, 0, 2400, 200, 0.5, 0.6, 0.7, 0.2)
		"engine0": b = engine(620)
		"engine1": b = engine(2600)
		"wind": b = bed(1.6, 2, 500, 0.6, 1.0)
		"skid": b = bed(0.9, 2, 1800, 2.5, 1.0)
		"scrape": b = bed(0.9, 1, 2600, 1.0, 0.7)
		"rain": b = bed(1.4, 1, 3200, 0.4, 0.7)
		"crowd": b = bed(1.7, 2, 1050, 0.45, 1.0)
		"siren": b = siren()
		"music": b = music()
	return b
