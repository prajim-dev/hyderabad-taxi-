class_name Synth
## Procedural sound generator. Every sound in the first build is synthesised
## here, so the game ships with no external audio and no licence questions.
## CC0 recordings can replace any sound later: see Audio.override_dir.

const RATE := 22050


static func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	samples = _soften(samples, loop)
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


## Every sound passes through here before it is stored: a gentle low-pass takes
## the hiss and grain off the top, a soft saturator rounds any peaks instead of
## clipping them, and one-shots get a few milliseconds of fade so nothing clicks.
static func _soften(a: PackedFloat32Array, loop: bool) -> PackedFloat32Array:
	var n := a.size()
	if n == 0:
		return a
	# a Butterworth low-pass at 4.2 kHz, run twice (24 dB per octave): smooth,
	# but bells, chimes and horns keep their shine
	var w0 := TAU * 4200.0 / RATE
	var al := sin(w0) / (2.0 * 0.7071)
	var cw := cos(w0)
	var a0 := 1.0 + al
	var b0 := (1.0 - cw) * 0.5 / a0
	var b1 := (1.0 - cw) / a0
	var a1 := -2.0 * cw / a0
	var a2 := (1.0 - al) / a0
	for pass_i in 2:
		var x1 := 0.0
		var x2 := 0.0
		var y1 := 0.0
		var y2 := 0.0
		if loop:
			# prime the filter with the loop's tail so the seam stays clean
			for i in range(maxi(0, n - 256), n):
				var y := b0 * a[i] + b1 * x1 + b0 * x2 - a1 * y1 - a2 * y2
				x2 = x1
				x1 = a[i]
				y2 = y1
				y1 = y
		for i in n:
			var x := a[i]
			var y := b0 * x + b1 * x1 + b0 * x2 - a1 * y1 - a2 * y2
			x2 = x1
			x1 = x
			y2 = y1
			y1 = y
			a[i] = y
	for i in n:
		a[i] = tanh(a[i] * 1.1) * 0.9
	if not loop:
		var f := mini(int(0.004 * RATE), n / 4)
		for i in f:
			var g := float(i) / f
			a[i] *= g
			a[n - 1 - i] *= g
	return a


static func _buf(seconds: float) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(int(seconds * RATE))
	return a


static func _env(t: float, attack: float, decay: float) -> float:
	if t < attack:
		return t / maxf(attack, 0.0001)
	return exp(-(t - attack) / maxf(decay, 0.0001))


## Seamless loop: crossfade the tail into the head.
static func _seam(a: PackedFloat32Array, fade := 0.25) -> PackedFloat32Array:
	var n := int(fade * RATE)
	var size := a.size()
	if size <= n * 2:
		return a
	for i in n:
		var k := float(i) / n
		a[i] = a[i] * k + a[size - n + i] * (1.0 - k)
	a.resize(size - n)
	return a


static func _normalise(a: PackedFloat32Array, peak := 0.8) -> PackedFloat32Array:
	var m := 0.0001
	for v in a:
		m = maxf(m, absf(v))
	var g := peak / m
	for i in a.size():
		a[i] *= g
	return a


# ------------------------------------------------------------------ one-shots

static func make(name: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	match name:
		"click":
			return _tone([1200.0], 0.05, 0.002, 0.02, 0.4)
		"chime":
			return _tone([880.0, 1320.0, 1760.0], 0.6, 0.005, 0.25, 0.7)
		"beep":
			return _tone([660.0], 0.25, 0.005, 0.12, 0.6)
		"go":
			return _tone([990.0, 1980.0], 0.6, 0.005, 0.3, 0.8)
		"cash":
			return _cash(rng)
		"win":
			return _arp([523.0, 659.0, 784.0, 1047.0, 1319.0], 0.11, 0.9)
		"lose":
			return _arp([392.0, 349.0, 311.0, 262.0], 0.18, 0.7)
		"horn":
			return _horn([415.0, 523.0], 0.55)
		"horn_auto":
			return _bulb_horn(rng)
		"horn_bus":
			return _horn([196.0, 247.0], 0.9)
		"horn_far":
			return _horn([440.0, 554.0], 0.35, 0.25)
		"crash":
			return _crash(rng, 0.7, 380.0)
		"bump":
			return _crash(rng, 0.25, 600.0)
		"scrape":
			return _scrape(rng)
		"bell":
			return _bell(rng)
		"pigeons":
			return _flutter(rng)
		"bird":
			return _chirp(rng)
		"train_horn":
			return _horn([262.0, 330.0, 392.0], 1.6, 0.6)
		"rail_clack":
			return _crash(rng, 0.12, 2200.0)
		"vendor":
			return _vendor_call(rng)
		"drum":
			return _drum(rng)
		"whoosh":
			return _whoosh(rng)
		"siren":
			return _siren()
		"pickup":
			return _arp([660.0, 880.0], 0.09, 0.6)
		"dropoff":
			return _arp([880.0, 660.0, 990.0], 0.09, 0.6)
		"fuel":
			return _fuel_pump(rng)
		"door_slam":
			return _crash(rng, 0.22, 320.0)
		"knock":
			return _crash(rng, 0.16, 1400.0)
		"pothole":
			return _thud(rng, [0.0], 52.0, 0.9)
		"breaker":
			return _thud(rng, [0.0, 0.16], 60.0, 0.8)
		"splash":
			return _splash(rng, 0.7, 1300.0)
		"splat":
			return _splash(rng, 0.22, 700.0)
		"skid":
			return _skid(rng)
		"whistle":
			return _whistle()
		"air_horn":
			return _arp([523.0, 659.0, 784.0, 659.0, 523.0], 0.16, 0.9)
		"order":
			return _arp([784.0, 988.0, 1175.0], 0.07, 0.5)
		"glass":
			return _glass(rng)
		"thunder":
			return _thunder(rng)
		"moo":
			return _moo()
		"bark":
			return _bark(rng)
		"bleat":
			return _bleat()
		"yelp":
			return _yelp()
		"gasp":
			return _gasp(rng)
		"hey":
			return _hey(rng)
		"laugh":
			return _laugh(rng, 230.0)
		"kid_laugh":
			return _laugh(rng, 390.0)
		"cheer":
			return _crowd(rng, 1.6, true)
		"chatter":
			return _crowd(rng, 2.6, false)
	return _tone([440.0], 0.2, 0.01, 0.1, 0.5)


static func _tone(freqs: Array, dur: float, att: float, dec: float, amp: float) -> AudioStreamWAV:
	var a := _buf(dur)
	for i in a.size():
		var t := float(i) / RATE
		var v := 0.0
		for f in freqs:
			v += sin(TAU * float(f) * t)
		a[i] = v / freqs.size() * _env(t, att, dec) * amp
	return _wav(a)


static func _arp(freqs: Array, step: float, amp: float) -> AudioStreamWAV:
	var a := _buf(step * freqs.size() + 0.6)
	for n in freqs.size():
		var start := int(n * step * RATE)
		for i in range(start, a.size()):
			var t := float(i - start) / RATE
			var f: float = freqs[n]
			a[i] += (sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.0 * t)) * _env(t, 0.004, 0.35) * amp * 0.5
	return _wav(_normalise(a, amp))


static func _horn(freqs: Array, dur: float, amp := 0.7) -> AudioStreamWAV:
	var a := _buf(dur)
	for i in a.size():
		var t := float(i) / RATE
		var v := 0.0
		for f in freqs:
			var ph := fmod(float(f) * t, 1.0)
			v += (1.0 if ph < 0.5 else -1.0) * 0.5 + sin(TAU * float(f) * t) * 0.5
		var e := minf(t / 0.02, 1.0) * minf((dur - t) / 0.05, 1.0)
		a[i] = v / freqs.size() * e * amp
	return _wav(_lowpass(a, 2500.0))


static func _bulb_horn(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# The squeezy "pom-pom" of an auto-rickshaw.
	var a := _buf(0.55)
	for n in 2:
		var start := int(n * 0.24 * RATE)
		for i in range(start, mini(a.size(), start + int(0.2 * RATE))):
			var t := float(i - start) / RATE
			var f := 520.0 - t * 300.0
			a[i] += (sin(TAU * f * t) + 0.5 * sin(TAU * f * 2.01 * t) + rng.randf_range(-0.08, 0.08)) * _env(t, 0.01, 0.12)
	return _wav(_normalise(a, 0.6))


static func _crash(rng: RandomNumberGenerator, dur: float, cutoff: float) -> AudioStreamWAV:
	var a := _buf(dur)
	for i in a.size():
		var t := float(i) / RATE
		a[i] = (rng.randf_range(-1, 1) + sin(TAU * 60.0 * t) * 0.8) * _env(t, 0.002, dur * 0.3)
	a = _lowpass(a, cutoff)
	# a few metallic rattles
	for k in 6:
		var s := int(rng.randf_range(0.02, dur * 0.7) * RATE)
		var f := rng.randf_range(900, 2400)
		for i in range(s, mini(a.size(), s + 1200)):
			var t := float(i - s) / RATE
			a[i] += sin(TAU * f * t) * _env(t, 0.001, 0.02) * 0.3
	return _wav(_normalise(a, 0.9))


static func _scrape(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var a := _buf(0.5)
	for i in a.size():
		var t := float(i) / RATE
		a[i] = rng.randf_range(-1, 1) * (0.6 + 0.4 * sin(TAU * 31.0 * t)) * minf(t / 0.03, 1.0) * minf((0.5 - t) / 0.1, 1.0)
	return _wav(_normalise(_bandpass(a, 1800.0, 0.6), 0.5))


static func _bell(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var a := _buf(2.5)
	var base := rng.randf_range(600, 900)
	var partials := [1.0, 2.76, 5.4, 8.93]
	for i in a.size():
		var t := float(i) / RATE
		var v := 0.0
		for p in partials.size():
			v += sin(TAU * base * float(partials[p]) * t) * exp(-t * (1.2 + p * 1.5)) / (p + 1)
		a[i] = v
	return _wav(_normalise(a, 0.5))


static func _flutter(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var a := _buf(1.2)
	var flap := 0.0
	while flap < 1.0:
		var s := int(flap * RATE)
		for i in range(s, mini(a.size(), s + 500)):
			a[i] += rng.randf_range(-1, 1) * _env(float(i - s) / RATE, 0.002, 0.008)
		flap += rng.randf_range(0.04, 0.09)
	return _wav(_normalise(_bandpass(a, 900.0, 0.8), 0.5))


static func _chirp(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var a := _buf(0.6)
	var notes := rng.randi_range(2, 4)
	for n in notes:
		var s := int(n * 0.13 * RATE)
		var f0 := rng.randf_range(2600, 4200)
		for i in range(s, mini(a.size(), s + int(0.09 * RATE))):
			var t := float(i - s) / RATE
			a[i] += sin(TAU * (f0 + t * 9000.0) * t) * _env(t, 0.005, 0.03)
	return _wav(_normalise(a, 0.35))


static func _vendor_call(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# A wordless, voice-like sung call (formant-filtered buzz), like a distant hawker.
	var a := _buf(1.4)
	var f0 := rng.randf_range(160, 240)
	for i in a.size():
		var t := float(i) / RATE
		var f := f0 * (1.0 + 0.25 * sin(TAU * 0.8 * t) + (0.2 if t > 0.7 else 0.0))
		var ph := fmod(f * t, 1.0)
		a[i] = (ph * 2.0 - 1.0) * minf(t / 0.08, 1.0) * minf((1.4 - t) / 0.2, 1.0)
	a = _bandpass(a, 800.0, 0.9)
	return _wav(_normalise(a, 0.3))


static func _drum(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# Dhol-like hit: pitched membrane with a falling pitch, plus a slap.
	var a := _buf(0.6)
	for i in a.size():
		var t := float(i) / RATE
		var f := 110.0 * (1.0 + 1.5 * exp(-t * 30.0))
		a[i] = sin(TAU * f * t) * exp(-t * 7.0) + rng.randf_range(-1, 1) * exp(-t * 60.0) * 0.3
	return _wav(_normalise(a, 0.7))


static func _whoosh(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var a := _buf(0.8)
	for i in a.size():
		var t := float(i) / RATE
		a[i] = rng.randf_range(-1, 1) * sin(PI * t / 0.8)
	return _wav(_normalise(_bandpass(a, 700.0, 0.5), 0.5))


static func _siren() -> AudioStreamWAV:
	var a := _buf(2.0)
	var ph := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var f := 700.0 + 350.0 * sin(TAU * 0.5 * t)
		ph += f / RATE
		a[i] = sin(TAU * ph) * 0.5
	return _wav(a, true)


static func _cash(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var a := _buf(0.7)
	for i in a.size():
		var t := float(i) / RATE
		a[i] = (sin(TAU * 2093.0 * t) + sin(TAU * 2637.0 * t) * 0.6) * _env(t, 0.003, 0.18) * 0.5
		if t < 0.05:
			a[i] += rng.randf_range(-1, 1) * 0.3 * (1.0 - t / 0.05)
	return _wav(_normalise(a, 0.6))


static func _fuel_pump(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var a := _buf(1.2)
	for i in a.size():
		var t := float(i) / RATE
		a[i] = (sin(TAU * 120.0 * t) * 0.4 + rng.randf_range(-1, 1) * 0.3) * minf(t / 0.1, 1.0) * minf((1.2 - t) / 0.2, 1.0)
	return _wav(_normalise(_lowpass(a, 900.0), 0.4))


# ------------------------------------------------------------------ loops

## Ambience beds for each district style. Short loops; random one-shots layered on top by Audio.
## The music in each place's background: [raga, root Hz, voice, notes per loop].
## Roots match the street tunes for the same places, so ambience and music
## sit in the same key when both play.
const AMB_TUNE := {
	"bazaar": ["bhairav", 146.83, "harmonium", 6], "lake": ["yaman", 130.81, "santoor", 9],
	"railway": ["bilawal", 174.61, "sitar", 5], "upscale": ["yaman", 164.81, "santoor", 7],
	"tech": ["bhupali", 110.0, "santoor", 10], "open_roads": ["bhupali", 116.54, "sitar", 5],
	"fort": ["marwa", 130.81, "shehnai", 4], "night": ["malkauns", 123.47, "santoor", 6],
	"rain": ["kafi", 138.59, "santoor", 5],
}
const AMB_SECONDS := 12.0


## A place's background: the sounds of the street, kept low, over a soft
## tanpura drone and a few unhurried notes of the local raga, so driving
## through a district sounds like a place with its own music, not just noise.
static func ambience_loop(kind: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var a := _buf(AMB_SECONDS)
	match kind:
		"bazaar":
			_add_murmur(a, rng, 0.32, 650.0)
			_add_traffic(a, rng, 0.25)
		"lake":
			_add_water(a, rng, 0.35)
			_add_wind(a, rng, 0.15)
		"railway":
			_add_murmur(a, rng, 0.24, 500.0)
			_add_hum(a, 50.0, 0.06)
			_add_traffic(a, rng, 0.2)
		"upscale":
			_add_wind(a, rng, 0.12)
			_add_traffic(a, rng, 0.12)
		"tech":
			_add_traffic(a, rng, 0.28)
			_add_murmur(a, rng, 0.12, 900.0)
		"open_roads":
			_add_wind(a, rng, 0.3)
			_add_traffic(a, rng, 0.15)
		"fort":
			_add_wind(a, rng, 0.32)
		"rain":
			_add_rain(a, rng, 0.7)
		"night":
			_add_crickets(a, rng, 0.3)
			_add_traffic(a, rng, 0.1)
		_:
			_add_traffic(a, rng, 0.3)
	if AMB_TUNE.has(kind):
		var tune: Array = AMB_TUNE[kind]
		var music := _buf(AMB_SECONDS)
		_add_tanpura(music, float(tune[1]))
		_add_phrase(music, rng, RAGAS[tune[0]], float(tune[1]) * 2.0, String(tune[2]), int(tune[3]))
		var gain := 0.35 if kind == "rain" else 0.6
		for i in a.size():
			a[i] += music[i] * gain
	return _wav(_normalise(_seam(a), 0.45), true)


## A soft tanpura: Pa, Sa, Sa, low Sa plucked in turn, each ringing with
## the buzzing overtones that make the drone shimmer.
static func _add_tanpura(a: PackedFloat32Array, root: float) -> void:
	var strings := [root * 0.75, root, root, root * 0.5]
	var step := 1.5
	var t0 := 0.0
	var k := 0
	while t0 < AMB_SECONDS - 0.4:
		var f: float = strings[k % 4]
		var at := int(t0 * RATE)
		var n := int(3.2 * RATE)
		for i in n:
			var t := float(i) / RATE
			var x := TAU * f * t
			var v := sin(x) + 0.55 * sin(2.0 * x) + 0.4 * sin(3.0 * x) + 0.22 * sin(4.0 * x) + 0.12 * sin(5.0 * x)
			# wraps round: a string plucked near the end rings on into the start
			a[(at + i) % a.size()] += v * exp(-t * 0.9) * clampf(t / 0.02, 0.0, 1.0) * 0.05
		t0 += step
		k += 1


## A few unhurried notes of the raga, moving mostly by step, the way someone
## practising on a balcony would. Notes stay clear of the loop's seam.
static func _add_phrase(a: PackedFloat32Array, rng: RandomNumberGenerator, scale: Array, sa: float, voice: String, count: int) -> void:
	var deg := 0
	var t := rng.randf_range(0.4, 1.2)
	var gap := (AMB_SECONDS - 2.4) / float(count)
	for i in count:
		deg = clampi(deg + [-2, -1, -1, 1, 1, 2, 0][rng.randi() % 7], -2, scale.size() + 2)
		var oct := floori(float(deg) / scale.size())
		var idx := posmod(deg, scale.size())
		var f := sa * pow(2.0, float(oct) + float(scale[idx]) / 12.0)
		var dur := gap * rng.randf_range(0.5, 0.9) if voice in ["harmonium", "shehnai"] else 0.4
		var at := int(t * RATE)
		if at < a.size():
			_note(a, at, dur, f, voice)
		t += gap * rng.randf_range(0.8, 1.15)
		if t > AMB_SECONDS - 1.4:
			break
	# end the phrase on Sa: it resolves before the loop comes round
	if t < AMB_SECONDS - 1.4:
		_note(a, int(t * RATE), 0.6 if voice in ["harmonium", "shehnai"] else 0.4, sa, voice)


static func _add_murmur(a: PackedFloat32Array, rng: RandomNumberGenerator, amp: float, centre: float) -> void:
	var n := _buf(float(a.size()) / RATE)
	for i in n.size():
		var t := float(i) / RATE
		n[i] = rng.randf_range(-1, 1) * (0.6 + 0.4 * sin(TAU * 3.1 * t) * sin(TAU * 0.7 * t))
	n = _bandpass(n, centre, 0.7)
	for i in a.size():
		a[i] += n[i] * amp


static func _add_traffic(a: PackedFloat32Array, rng: RandomNumberGenerator, amp: float) -> void:
	var n := _buf(float(a.size()) / RATE)
	for i in n.size():
		var t := float(i) / RATE
		n[i] = rng.randf_range(-1, 1) * (0.5 + 0.5 * sin(TAU * 0.23 * t + 1.0))
	n = _lowpass(_lowpass(n, 260.0), 260.0)
	for i in a.size():
		a[i] += n[i] * amp * 3.0


static func _add_water(a: PackedFloat32Array, rng: RandomNumberGenerator, amp: float) -> void:
	var n := _buf(float(a.size()) / RATE)
	for i in n.size():
		var t := float(i) / RATE
		n[i] = rng.randf_range(-1, 1) * pow(0.5 + 0.5 * sin(TAU * 0.35 * t + sin(TAU * 0.11 * t) * 2.0), 2.0)
	n = _bandpass(n, 450.0, 0.6)
	for i in a.size():
		a[i] += n[i] * amp


## Soft, steady rain: a warm wash of filtered noise with a slow swell, plus
## sparse droplets on the roof. Kept low and round, never a hiss.
static func _add_rain(a: PackedFloat32Array, rng: RandomNumberGenerator, amp: float) -> void:
	var n := _buf(float(a.size()) / RATE)
	for i in n.size():
		var t := float(i) / RATE
		n[i] = rng.randf_range(-1, 1) * (0.8 + 0.2 * sin(TAU * 0.13 * t))
	n = _lowpass(_lowpass(n, 1600.0), 1600.0)
	for i in a.size():
		a[i] += n[i] * amp * 2.2
	# droplets: tiny damped knocks
	var drops := int(float(a.size()) / RATE * 26.0)
	for k in drops:
		var at := rng.randi() % a.size()
		var f := rng.randf_range(900.0, 1800.0)
		var dl := int(RATE * 0.03)
		for j in dl:
			if at + j >= a.size():
				break
			var tt := float(j) / RATE
			a[at + j] += sin(TAU * f * tt) * exp(-tt * 140.0) * amp * 0.18


static func _add_wind(a: PackedFloat32Array, rng: RandomNumberGenerator, amp: float) -> void:
	var n := _buf(float(a.size()) / RATE)
	for i in n.size():
		var t := float(i) / RATE
		n[i] = rng.randf_range(-1, 1) * (0.5 + 0.5 * sin(TAU * 0.17 * t))
	n = _lowpass(n, 500.0)
	for i in a.size():
		a[i] += n[i] * amp * 2.0


static func _add_hum(a: PackedFloat32Array, f: float, amp: float) -> void:
	for i in a.size():
		var t := float(i) / RATE
		a[i] += (sin(TAU * f * t) + 0.5 * sin(TAU * f * 2.0 * t)) * amp


static func _add_crickets(a: PackedFloat32Array, rng: RandomNumberGenerator, amp: float) -> void:
	var f := rng.randf_range(4200, 5200)
	for i in a.size():
		var t := float(i) / RATE
		var gate := 1.0 if fmod(t * 14.0, 1.0) < 0.4 and fmod(t * 0.9, 1.0) < 0.6 else 0.0
		a[i] += sin(TAU * f * t) * gate * amp * 0.3


## A tanpura-style drone (Pa Sa Sa Sa) for menus and story scenes.
static func drone(root := 130.81, seconds := 8.0) -> AudioStreamWAV:
	var a := _buf(seconds)
	var pattern := [1.5, 2.0, 2.0, 1.0]
	var step := seconds / 4.0
	for n in 4:
		var f: float = root * float(pattern[n])
		var s := int(n * step * RATE)
		for i in a.size():
			var t := float((i - s + a.size()) % a.size()) / RATE
			var e := exp(-t * 0.35)
			var v := 0.0
			for h in 5:
				v += sin(TAU * f * (h + 1) * t + h) / (h + 1) * (1.0 + 0.3 * sin(TAU * 0.5 * t * h))
			a[i] += v * e * 0.3
	return _wav(_normalise(a, 0.45), true)


## Simple rhythm loop for races: a dhol-like pattern over a bass pulse.
static func race_loop(bpm := 120.0) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var beat := 60.0 / bpm
	var a := _buf(beat * 8.0)
	var hits := [[0.0, 1.0, 90.0], [1.5, 0.6, 140.0], [2.0, 0.9, 90.0], [3.0, 0.5, 220.0], [3.5, 0.6, 140.0],
		[4.0, 1.0, 90.0], [5.5, 0.6, 140.0], [6.0, 0.9, 90.0], [6.5, 0.4, 220.0], [7.0, 0.5, 220.0], [7.5, 0.5, 220.0]]
	for h in hits:
		var s := int(float(h[0]) * beat * RATE)
		for i in range(s, mini(a.size(), s + int(0.4 * RATE))):
			var t := float(i - s) / RATE
			var f: float = float(h[2]) * (1.0 + exp(-t * 35.0))
			a[i] += (sin(TAU * f * t) * exp(-t * 9.0) + rng.randf_range(-1, 1) * exp(-t * 80.0) * 0.4) * float(h[1])
	for i in a.size():
		var t := float(i) / RATE
		a[i] += sin(TAU * 55.0 * t) * 0.15 * (0.5 + 0.5 * sin(TAU * t / beat))
	return _wav(_normalise(a, 0.5), true)


# ------------------------------------------------------------------ filters

static func _lowpass(a: PackedFloat32Array, cutoff: float) -> PackedFloat32Array:
	var rc := 1.0 / (TAU * cutoff)
	var dt := 1.0 / RATE
	var k := dt / (rc + dt)
	var y := 0.0
	for i in a.size():
		y += k * (a[i] - y)
		a[i] = y
	return a


static func _bandpass(a: PackedFloat32Array, centre: float, q: float) -> PackedFloat32Array:
	# State-variable filter.
	var f := 2.0 * sin(PI * centre / RATE)
	var damp := 1.0 / maxf(q, 0.1)
	var low := 0.0
	var band := 0.0
	for i in a.size():
		low += f * band
		var high := a[i] - low - damp * band
		band += f * high
		a[i] = band
	return a


## Low suspension thuds (potholes, speed breakers): a body thump plus a clank.
static func _thud(rng: RandomNumberGenerator, at: Array, f: float, amp: float) -> AudioStreamWAV:
	var a := _buf(0.5)
	for start in at:
		var s0 := int(float(start) * RATE)
		for i in range(s0, a.size()):
			var t := float(i - s0) / RATE
			a[i] += (sin(TAU * f * t * (1.0 - t)) * 0.9 + rng.randf_range(-0.4, 0.4)) * _env(t, 0.002, 0.09) * amp
	a = _lowpass(a, 420.0)
	return _wav(_normalise(a, 0.85))


## Thunder: a soft crack, then a long rolling rumble that swells and fades.
static func _thunder(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var a := _buf(3.6)
	for i in a.size():
		a[i] = rng.randf_range(-1, 1)
	var low := _lowpass(_lowpass(_lowpass(a.duplicate(), 110.0), 110.0), 160.0)
	var crack := _lowpass(_lowpass(a.duplicate(), 700.0), 700.0)
	var out := _buf(3.6)
	for i in out.size():
		var t := float(i) / RATE
		var roll := (0.6 + 0.4 * sin(TAU * 1.7 * t + sin(TAU * 0.6 * t) * 2.0)) * _env(t, 0.25, 2.4)
		out[i] = low[i] * roll * 9.0 + crack[i] * _env(t, 0.005, 0.18) * 1.2
	return _wav(_normalise(out, 0.7))


## A cow's low "mmmoooo": a gliding hum through a nasal vowel, soft at both ends.
static func _moo() -> AudioStreamWAV:
	var a := _buf(1.4)
	var ph := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var f := 118.0 + 26.0 * sin(clampf(t / 1.2, 0.0, 1.0) * PI) - t * 12.0
		ph += TAU * f / RATE
		var v := sin(ph) * 0.6 + sin(ph * 2.0) * 0.3 + sin(ph * 3.0) * 0.18 + sin(ph * 4.0) * 0.08
		var open := clampf(t / 0.35, 0.0, 1.0)   # "mm" opens into "oo"
		a[i] = v * (0.4 + 0.6 * open) * _env(t, 0.12, 0.7) * (1.0 - smoothstep(1.1, 1.4, t))
	return _wav(_normalise(_lowpass(a, 900.0), 0.6))


## Two quick barks from a street dog: a voiced burst with a noisy edge.
static func _bark(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var a := _buf(0.75)
	var ph := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var tb := t if t < 0.3 else t - 0.36
		if tb < 0.0 or tb > 0.22:
			continue
		var f := 420.0 + 260.0 * sin(clampf(tb / 0.18, 0.0, 1.0) * PI) - tb * 600.0
		ph += TAU * f / RATE
		var v := sin(ph) * 0.55 + sin(ph * 2.0) * 0.3 + sin(ph * 3.0) * 0.15 + rng.randf_range(-1, 1) * 0.22
		a[i] = v * _env(tb, 0.012, 0.13)
	return _wav(_normalise(_bandpass(a, 900.0, 0.7), 0.6))


## A goat's wavering "maa-aa".
static func _bleat() -> AudioStreamWAV:
	var a := _buf(0.9)
	var ph := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var f := 330.0 + 30.0 * sin(TAU * 11.0 * t) - t * 40.0     # the bleat's tremble
		ph += TAU * f / RATE
		var v := sin(ph) * 0.5 + sin(ph * 2.0) * 0.35 + sin(ph * 3.0) * 0.22 + sin(ph * 5.0) * 0.1
		a[i] = v * _env(t, 0.05, 0.55) * (1.0 - smoothstep(0.75, 0.9, t))
	return _wav(_normalise(_lowpass(a, 2200.0), 0.55))


## A startled dog's yelp: a short high falling cry.
static func _yelp() -> AudioStreamWAV:
	var a := _buf(0.45)
	var ph := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var f := 1100.0 - t * 1400.0
		ph += TAU * f / RATE
		a[i] = (sin(ph) * 0.6 + sin(ph * 2.0) * 0.25) * _env(t, 0.01, 0.25)
	return _wav(_normalise(_lowpass(a, 2600.0), 0.5))


static func _splash(rng: RandomNumberGenerator, dur: float, centre: float) -> AudioStreamWAV:
	var a := _buf(dur)
	for i in a.size():
		var t := float(i) / RATE
		a[i] = rng.randf_range(-1, 1) * _env(t, 0.01, dur * 0.35) * (1.0 + 0.5 * sin(TAU * 13.0 * t))
	return _wav(_normalise(_bandpass(a, centre, 0.9), 0.7))


static func _skid(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var a := _buf(0.9)
	for i in a.size():
		var t := float(i) / RATE
		a[i] = (rng.randf_range(-1, 1) * 0.5 + sin(TAU * (950.0 + 60.0 * sin(TAU * 7.0 * t)) * t)) * minf(t / 0.05, 1.0) * minf((0.9 - t) / 0.2, 1.0)
	return _wav(_normalise(_bandpass(a, 1000.0, 0.5), 0.45))


## Traffic police whistle: a shrill trill.
static func _whistle() -> AudioStreamWAV:
	var a := _buf(0.7)
	for i in a.size():
		var t := float(i) / RATE
		var trill := 0.6 + 0.4 * sin(TAU * 28.0 * t)
		a[i] = sin(TAU * 2900.0 * t) * trill * minf(t / 0.02, 1.0) * minf((0.7 - t) / 0.08, 1.0)
	return _wav(_normalise(a, 0.5))


static func _glass(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var a := _buf(0.6)
	for k in 14:
		var s0 := int(rng.randf_range(0.0, 0.35) * RATE)
		var f := rng.randf_range(1800.0, 4000.0)
		for i in range(s0, mini(a.size(), s0 + 4000)):
			var t := float(i - s0) / RATE
			a[i] += sin(TAU * f * t) * _env(t, 0.001, 0.05) * 0.4
	return _wav(_normalise(a, 0.6))


# ------------------------------------------------------------------ human sounds

## Vowel formants (Hz) for a small formant voice: no recordings, but a gasp,
## a shout or a laugh sounds like a person rather than a beep.
const VOWELS := {"a": [800.0, 1200.0, 2500.0], "e": [450.0, 1900.0, 2600.0], "o": [500.0, 850.0, 2400.0],
	"u": [350.0, 700.0, 2400.0], "i": [300.0, 2200.0, 2900.0]}


## One voiced syllable added into `a`: a glottal buzz with jitter and breath,
## shaped by three vowel formants, sliding in pitch from f0a to f0b.
static func _syllable(a: PackedFloat32Array, at: int, dur: float, f0a: float, f0b: float, vowel: String, breath: float, amp: float, rng: RandomNumberGenerator) -> void:
	var n := mini(int(dur * RATE), a.size() - at)
	if n <= 0:
		return
	var src := PackedFloat32Array()
	src.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		var f0 := lerpf(f0a, f0b, k) * (1.0 + rng.randf_range(-0.012, 0.012))
		ph = fmod(ph + f0 / RATE, 1.0)
		var buzz := (1.0 - 2.0 * ph) * 0.7 + sin(TAU * ph) * 0.3
		src[i] = buzz * (1.0 - breath) + rng.randf_range(-1.0, 1.0) * breath
	var fm: Array = VOWELS.get(vowel, VOWELS.a)
	var out := PackedFloat32Array()
	out.resize(n)
	var weights := [1.0, 0.55, 0.22]
	for j in 3:
		var band := _bandpass(src.duplicate(), float(fm[j]), 6.0)
		for i in n:
			out[i] += band[i] * float(weights[j])
	for i in n:
		var t := float(i) / RATE
		var env := minf(t / 0.025, 1.0) * minf((dur - t) / 0.06, 1.0)
		a[at + i] += out[i] * env * amp


## A sharp intake of breath, for near misses.
static func _gasp(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var a := _buf(0.45)
	_syllable(a, 0, 0.4, 260.0, 300.0, "a", 0.92, 1.0, rng)
	return _wav(_normalise(a, 0.5))


## "Ae!": a short call to get the driver's attention.
static func _hey(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var a := _buf(0.42)
	_syllable(a, 0, 0.36, 240.0, 190.0, "e", 0.18, 1.0, rng)
	return _wav(_normalise(a, 0.55))


## A short laugh: four or five "ha"s falling in pitch.
static func _laugh(rng: RandomNumberGenerator, f0: float) -> AudioStreamWAV:
	var count := rng.randi_range(4, 5)
	var a := _buf(count * 0.17 + 0.2)
	for k in count:
		var p := f0 * (1.0 - k * 0.04)
		_syllable(a, int(k * 0.17 * RATE), 0.12, p * 1.05, p * 0.95, "a", 0.38, 1.0 - k * 0.12, rng)
	return _wav(_normalise(a, 0.5))


## A crowd: many voices at once. cheer = a rising "aaay" with claps;
## otherwise a soft murmur of talk for bazaars and stalls.
static func _crowd(rng: RandomNumberGenerator, dur: float, cheer: bool) -> AudioStreamWAV:
	var a := _buf(dur)
	var vowels := VOWELS.keys()
	if cheer:
		for v in 12:
			var f0 := rng.randf_range(130.0, 320.0)
			var st := rng.randf_range(0.0, 0.25)
			_syllable(a, int(st * RATE), dur - st - 0.1, f0, f0 * rng.randf_range(1.05, 1.25), ["a", "e", "o"][v % 3], 0.3, rng.randf_range(0.4, 0.8), rng)
		for c in 18:
			_noise_hit(a, int(rng.randf_range(0.1, dur - 0.1) * RATE), rng, 0.04, 0.3)
	else:
		for v in 46:
			var f0 := rng.randf_range(110.0, 290.0)
			var st := rng.randf_range(0.0, dur - 0.2)
			_syllable(a, int(st * RATE), rng.randf_range(0.08, 0.18), f0, f0 * rng.randf_range(0.9, 1.1), String(vowels[rng.randi() % vowels.size()]), 0.25, rng.randf_range(0.3, 0.7), rng)
		a = _lowpass(a, 1800.0)
	return _wav(_normalise(a, 0.4 if cheer else 0.3))


# ------------------------------------------------------------------ area music

## Raga scales as semitones above Sa.
const RAGAS := {
	"bhairav": [0, 1, 4, 5, 7, 8, 11], "yaman": [0, 2, 4, 6, 7, 9, 11], "bilawal": [0, 2, 4, 5, 7, 9, 11],
	"kafi": [0, 2, 3, 5, 7, 9, 10], "bhupali": [0, 2, 4, 7, 9], "marwa": [0, 1, 4, 6, 7, 9, 11],
	"malkauns": [0, 3, 5, 8, 10], "todi": [0, 1, 3, 6, 7, 8, 11],
}
## Tabla thekas: strokes per beat. dha = both drums, ge = bass, na/ta/tin = treble, "" = rest.
const THEKAS := {
	"keherwa": ["dha", "ge", "na", "tin", "na", "ka", "dhi", "na"],
	"dadra": ["dha", "dhi", "na", "dha", "tin", "na"],
}
## Each place in Hyderabad gets its own street tune.
const STREET := {
	# "riddim": a laid-back reggae groove under the local instruments (one-drop
	# kick, offbeat skank chords, a round dub bass), so every place sways
	"qawwali": {"raga": "bhairav", "root": 146.83, "bpm": 84.0, "taal": "keherwa", "lead": "harmonium", "claps": true, "riddim": true},
	"lake": {"raga": "yaman", "root": 130.81, "bpm": 76.0, "taal": "keherwa", "lead": "sitar", "riddim": true},
	"band": {"raga": "bilawal", "root": 174.61, "bpm": 92.0, "taal": "keherwa", "lead": "brass", "snare": true, "riddim": true},
	"ghazal": {"raga": "kafi", "root": 138.59, "bpm": 72.0, "taal": "keherwa", "lead": "santoor", "riddim": true},
	"electro": {"raga": "bhupali", "root": 110.0, "bpm": 90.0, "taal": "keherwa", "lead": "sitar", "pulse": true, "riddim": true},
	"campus": {"raga": "bhupali", "root": 123.47, "bpm": 88.0, "taal": "keherwa", "lead": "santoor", "riddim": true},
	"shehnai": {"raga": "marwa", "root": 130.81, "bpm": 70.0, "taal": "dadra", "lead": "shehnai", "nagara": true},
	# events and moods, played over the place's tune when they matter more
	"night": {"raga": "malkauns", "root": 123.47, "bpm": 68.0, "taal": "keherwa", "lead": "santoor", "riddim": true},
	"highway": {"raga": "bhupali", "root": 116.54, "bpm": 126.0, "taal": "keherwa", "lead": "sitar", "pulse": true, "snare": true},
	"chase": {"raga": "todi", "root": 138.59, "bpm": 152.0, "taal": "keherwa", "lead": "shehnai", "pulse": true, "snare": true, "nagara": true},
	"rush": {"raga": "bhupali", "root": 146.83, "bpm": 138.0, "taal": "keherwa", "lead": "brass", "pulse": true, "claps": true},
	# festival processions: teenmaar on the dappu frame drums with a shehnai over it
	"teenmaar": {"raga": "bhupali", "root": 146.83, "bpm": 132.0, "taal": "keherwa", "lead": "shehnai", "dappu": true, "claps": true},
}


## A short looping street tune: tanpura drone, a tabla theka and a raga
## melody on a lead voice that suits the place (qawwali harmonium in the Old
## City, sitar by the lake, a wedding brass band in Secunderabad, ghazal
## santoor in the hills, Indo-electronic in HITEC City, shehnai at the fort).
static func street_loop(kind: String) -> AudioStreamWAV:
	var cfg: Dictionary = STREET.get(kind, STREET.lake)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var beat := 60.0 / float(cfg.bpm)
	var theka: Array = THEKAS[cfg.taal]
	var beats := theka.size() * (2 if theka.size() == 8 else 3)
	var a := _buf(beat * beats + 0.3)
	var root := float(cfg.root)
	var scale: Array = RAGAS[cfg.raga]
	# drone: Sa and Pa, soft and slowly breathing
	for i in a.size():
		var t := float(i) / RATE
		a[i] += (sin(TAU * root * 0.5 * t) + 0.6 * sin(TAU * root * 0.75 * t) + 0.3 * sin(TAU * root * t)) * 0.05 * (0.8 + 0.2 * sin(TAU * t / (beat * 4.0)))
	# tabla (lighter under a riddim, where it plays the fills between the drops)
	var tk := 0.5 if cfg.get("riddim", false) else 1.0
	for b in beats:
		var stroke: String = theka[b % theka.size()]
		var at := int(b * beat * RATE)
		if stroke in ["dha", "ge", "dhi"] and not (cfg.get("riddim", false) and b % 4 == 0):
			_hit(a, at, 0.35, func(t): return sin(TAU * (70.0 + 40.0 * exp(-t * 18.0)) * t) * exp(-t * 7.0) * 0.55 * tk)
		if stroke in ["dha", "na", "tin", "dhi", "ka"]:
			var f := root * 2.0 if stroke != "ka" else root * 3.0
			var amp := (0.32 if stroke != "ka" else 0.18) * tk
			_hit(a, at, 0.3, func(t): return (sin(TAU * f * t) + 0.4 * sin(TAU * f * 2.01 * t)) * exp(-t * 14.0) * amp)
		if cfg.get("claps", false) and b % 4 == 2:
			_noise_hit(a, at, rng, 0.08, 0.35)
		if cfg.get("snare", false) and b % 2 == 1:
			_noise_hit(a, at, rng, 0.12, 0.25)
		if cfg.get("nagara", false) and b % theka.size() == 0:
			_hit(a, at, 0.8, func(t): return sin(TAU * (55.0 + 25.0 * exp(-t * 10.0)) * t) * exp(-t * 3.5) * 0.7)
		if cfg.get("dappu", false):
			# teenmaar: eight quick slaps per bar, accented 3 + 3 + 2
			for q in 2:
				var slot := (b % 4) * 2 + q
				var at3 := at + int(q * beat * 0.5 * RATE)
				var accent := slot in [0, 3, 6]
				_hit(a, at3, 0.18, func(t): return sin(TAU * (210.0 + 90.0 * exp(-t * 40.0)) * t) * exp(-t * 26.0) * (0.34 if accent else 0.16))
				if accent:
					_noise_hit(a, at3, rng, 0.05, 0.18)
		if cfg.get("pulse", false):
			for half in 2:
				var at2 := at + int(half * beat * 0.5 * RATE)
				_hit(a, at2, beat * 0.45, func(t): return sin(TAU * root * 0.5 * t) * exp(-t * 9.0) * 0.28)
	if cfg.get("riddim", false):
		_riddim(a, beats, beat, root, scale, rng)
	# melody: a wandering phrase in the raga, ending back on Sa
	var deg := 0
	var t_beat := 0.0
	var lead: String = cfg.lead
	while t_beat < beats - 1:
		var dur: float = [0.5, 0.5, 1.0, 1.0, 1.5, 2.0][rng.randi() % 6] if lead in ["shehnai", "harmonium", "brass"] else [0.5, 0.5, 0.5, 1.0][rng.randi() % 4]
		deg = clampi(deg + [-2, -1, -1, 1, 1, 2, 0][rng.randi() % 7], -2, scale.size() + 2)
		if t_beat + dur >= beats - 1:
			deg = 0
		var oct := floori(float(deg) / scale.size())
		var semis: int = int(scale[posmod(deg, scale.size())]) + 12 * oct
		var f := root * 2.0 * pow(2.0, semis / 12.0)
		if rng.randf() > 0.12:
			_note(a, int(t_beat * beat * RATE), dur * beat, f, lead)
		t_beat += dur
	return _wav(_normalise(_seam(a, 0.3), 0.5), true)


## The reggae layer, in 4/4 bars: a one-drop (kick and rimshot together on
## beat 3, nothing on 1), a hi-hat that swings, skank chords on every offbeat
## (short and muted, organ and guitar together), and a round dub bass that
## leaves the downbeat empty and walks the raga's notes.
static func _riddim(a: PackedFloat32Array, beats: int, beat: float, root: float, scale: Array, rng: RandomNumberGenerator) -> void:
	var swing := beat * 0.56   # the "and" lands a little late: the lazy feel
	var bars := beats / 4
	for bar in bars:
		# two chords per four bars, alternating home and the raga's fourth or fifth
		var home := bar % 2 == 0
		var deg := 0 if home else (3 if scale.size() > 5 else 2)
		var chord := [deg, deg + 2, deg + 4]
		for q in 4:
			var b := bar * 4 + q
			var at := int(b * beat * RATE)
			# one drop
			if q == 2:
				_hit(a, at, 0.4, func(t): return sin(TAU * (62.0 + 50.0 * exp(-t * 30.0)) * t) * exp(-t * 11.0) * 0.32)
				_noise_hit(a, at, rng, 0.05, 0.22)
				_hit(a, at, 0.06, func(t): return sin(TAU * 1650.0 * t) * exp(-t * 70.0) * 0.12)
			# hats: straight on the beat, swung on the and
			_noise_hit(a, at, rng, 0.02, 0.06)
			_noise_hit(a, at + int(swing * RATE), rng, 0.02, 0.05)
			# skank on the and of every beat
			var sk := at + int(swing * RATE)
			for c in chord:
				var oct := floori(float(c) / scale.size())
				var semis: int = int(scale[posmod(c, scale.size())]) + 12 * oct
				var f := root * 2.0 * pow(2.0, semis / 12.0)
				_hit(a, sk, 0.14, func(t): return (sin(TAU * f * t) + 0.5 * sin(TAU * f * 2.0 * t) + 0.25 * sin(TAU * f * 3.0 * t)) * minf(t / 0.004, 1.0) * exp(-t * 24.0) * 0.12)
		# dub bass: rest on 1, then root on the and of 1, fifth on 3, a passing note
		var steps := [[0.6, 0, 1.2], [2.0, 4, 0.9], [3.1, 1, 0.45], [3.6, 0, 0.35]]
		if not home:
			steps = [[0.6, deg, 1.2], [2.0, deg + 2, 0.9], [3.3, deg - 1, 0.6]]
		for st in steps:
			var at2 := int((bar * 4 + float(st[0])) * beat * RATE)
			var d: int = st[1]
			var oct2 := floori(float(d) / scale.size())
			var semis2: int = int(scale[posmod(d, scale.size())]) + 12 * oct2
			var fb := root * 0.5 * pow(2.0, semis2 / 12.0)
			var len2: float = float(st[2]) * beat
			# warm harmonics so the bass still reads on phone and laptop speakers
			_hit(a, at2, len2, func(t): return (sin(TAU * fb * t) * 0.6 + 0.5 * sin(TAU * fb * 2.0 * t) + 0.25 * sin(TAU * fb * 3.0 * t)) * minf(t / 0.01, 1.0) * minf((len2 - t) / 0.05, 1.0) * 0.2)


static func _hit(a: PackedFloat32Array, at: int, dur: float, f: Callable) -> void:
	var n := mini(int(dur * RATE), a.size() - at)
	for i in n:
		a[at + i] += f.call(float(i) / RATE)


static func _noise_hit(a: PackedFloat32Array, at: int, rng: RandomNumberGenerator, dur: float, amp: float) -> void:
	var n := mini(int(dur * RATE), a.size() - at)
	var prev := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		var hp := w - prev      # crude high-pass: claps and snares are bright
		prev = w
		a[at + i] += hp * exp(-t * 30.0) * amp


## One melody note on a lead voice.
static func _note(a: PackedFloat32Array, at: int, dur: float, f: float, voice: String) -> void:
	var len := dur + (0.6 if voice in ["sitar", "santoor"] else 0.08)
	var n := mini(int(len * RATE), a.size() - at)
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		match voice:
			"sitar":
				# bright pluck with a slight upward meend and the buzzing jawari
				var ff := f * (1.0 + 0.012 * (1.0 - exp(-t * 6.0)))
				var s := sin(TAU * ff * t)
				v = (s + 0.5 * sin(TAU * ff * 2.0 * t) + 0.3 * signf(s) * 0.4) * exp(-t * 3.0) * 0.22
			"santoor":
				v = (sin(TAU * f * t) + 0.35 * sin(TAU * f * 3.0 * t)) * exp(-t * 6.0) * 0.22
				if t > 0.09:
					var t2 := t - 0.09
					v += sin(TAU * f * t2) * exp(-t2 * 6.0) * 0.12
			"harmonium":
				var g := clampf(t / 0.03, 0.0, 1.0) * clampf((dur - t) / 0.06, 0.0, 1.0)
				v = (sin(TAU * f * t) + 0.5 * sin(TAU * f * 2.0 * t) + 0.33 * sin(TAU * f * 3.0 * t) + 0.25 * sin(TAU * f * 1.003 * t)) * g * 0.14
			"brass":
				var g2 := clampf(t / 0.02, 0.0, 1.0) * clampf((dur * 0.8 - t) / 0.05, 0.0, 1.0)
				var ph := fmod(f * t, 1.0)
				v = ((ph * 2.0 - 1.0) * 0.6 + sin(TAU * f * t) * 0.4) * g2 * 0.16
			"shehnai":
				var vib := 1.0 + 0.006 * sin(TAU * 5.5 * t)
				var g3 := clampf(t / 0.06, 0.0, 1.0) * clampf((dur - t) / 0.08, 0.0, 1.0)
				var x := TAU * f * vib * t
				v = (sin(x) + 0.6 * sin(3.0 * x) + 0.35 * sin(5.0 * x) + 0.2 * sin(7.0 * x)) * g3 * 0.12
		a[at + i] += v


# ------------------------------------------------------------------ engines

## Engine voices: [firing Hz at the low layer, at the high layer, exhaust
## resonance in cycles per firing (low, high), rasp noise, roughness].
const ENGINES := {
	"petrol": [32.0, 118.0, 5.5, 3.2, 0.12, 0.06],   # four-cylinder taxis and cars
	"auto": [42.0, 95.0, 4.0, 2.6, 0.3, 0.18],      # two-stroke auto-rickshaw putt-putt
	"diesel": [22.0, 64.0, 7.0, 4.5, 0.18, 0.1],    # buses and trucks
	"bike": [48.0, 160.0, 3.5, 2.2, 0.18, 0.08],     # 125 cc motorbikes
}


## One second-long, seamless engine loop. Each firing is a decaying pulse that
## rings the exhaust at a resonance, with a little noise for rasp and a random
## wobble per cycle so it never sounds like a pure tone. The game plays a low
## and a high layer and pitches and crossfades them with the revs.
static func engine_loop(kind: String, layer: String) -> AudioStreamWAV:
	var e: Array = ENGINES.get(kind, ENGINES.petrol)
	var high := layer == "high"
	var f: float = e[1] if high else e[0]
	var ratio: float = e[3] if high else e[2]
	var rasp: float = e[4]
	var rough: float = e[5]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind + layer)
	var cycles := int(round(f * 1.0))
	var per := int(round(RATE / f))
	var a := PackedFloat32Array()
	a.resize(cycles * per)
	var noise_lp := 0.0
	for c in cycles:
		var amp := 1.0 + rng.randf_range(-rough, rough)
		var ring := ratio * (1.0 + rng.randf_range(-0.04, 0.04))
		var decay := 5.0 if high else 7.0
		for j in per:
			var p := float(j) / per
			var env := exp(-p * decay)
			var v := sin(TAU * p * ring) * env
			# a second, lower body mode for weight
			v += 0.5 * sin(TAU * p * ring * 0.5 + 0.3) * exp(-p * decay * 0.6)
			noise_lp += 0.25 * (rng.randf_range(-1.0, 1.0) - noise_lp)
			v += noise_lp * rasp * exp(-p * 3.0)
			a[c * per + j] = v * amp
	a = _lowpass(a, 2000.0 if high else 1100.0)
	return _wav(_normalise(a, 0.65), true)


## Tyre squeal: a narrow band of noise around 1 kHz with a wavering pitch.
static func squeal_loop() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var a := _buf(1.2)
	for i in a.size():
		a[i] = rng.randf_range(-1.0, 1.0)
	a = _bandpass(a, 1150.0, 14.0)
	for i in a.size():
		var t := float(i) / RATE
		a[i] *= 0.8 + 0.2 * sin(TAU * 5.0 * t)
	return _wav(_normalise(_seam(a, 0.2), 0.45), true)


## Road and wind roar that rises with speed.
static func road_loop() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var a := _buf(2.2)
	for i in a.size():
		a[i] = rng.randf_range(-1.0, 1.0)
	a = _lowpass(a, 420.0)
	return _wav(_normalise(_seam(a, 0.3), 0.6), true)
