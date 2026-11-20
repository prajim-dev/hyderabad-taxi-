class_name Synth
## Procedural sound generator. Every sound in the first build is synthesised
## here, so the game ships with no external audio and no licence questions.
## CC0 recordings can replace any sound later: see Audio.override_dir.

const RATE := 22050


static func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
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
static func ambience_loop(kind: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var a := _buf(6.0)
	match kind:
		"bazaar":
			_add_murmur(a, rng, 0.55, 650.0)
			_add_traffic(a, rng, 0.45)
		"lake":
			_add_water(a, rng, 0.6)
			_add_wind(a, rng, 0.3)
		"railway":
			_add_murmur(a, rng, 0.4, 500.0)
			_add_hum(a, 50.0, 0.12)
			_add_traffic(a, rng, 0.35)
		"upscale":
			_add_wind(a, rng, 0.2)
			_add_traffic(a, rng, 0.2)
		"tech":
			_add_hum(a, 120.0, 0.1)
			_add_traffic(a, rng, 0.5)
			_add_murmur(a, rng, 0.2, 900.0)
		"open_roads":
			_add_wind(a, rng, 0.5)
			_add_traffic(a, rng, 0.25)
		"fort":
			_add_wind(a, rng, 0.55)
		"night":
			_add_crickets(a, rng, 0.3)
			_add_traffic(a, rng, 0.15)
		_:
			_add_traffic(a, rng, 0.4)
	return _wav(_normalise(_seam(a), 0.45), true)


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
		var f := rng.randf_range(2500.0, 6000.0)
		for i in range(s0, mini(a.size(), s0 + 4000)):
			var t := float(i - s0) / RATE
			a[i] += sin(TAU * f * t) * _env(t, 0.001, 0.05) * 0.4
	return _wav(_normalise(a, 0.6))
