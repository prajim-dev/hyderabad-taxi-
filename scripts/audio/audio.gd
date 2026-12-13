extends Node
## Audio director: buses, cached synthesised sounds, music cues and district ambience.
## Drop a CC0 .ogg/.wav named like a sound (e.g. horn.ogg, amb_bazaar.ogg) into
## res://assets/audio/ and it replaces the synthesised version automatically.

const OVERRIDE_DIR := "res://assets/audio/"

var _cache := {}
var _pending := {}         # sounds being made on a worker right now (name -> task id)
var _mutex := Mutex.new()
var _warm_task := -1
var _stop_warm := false
var _amb_wanted := ""            # ambience asked for while its loop is still being made
var _music_wanted := ""          # same for music
var _sfx_players: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _amb_a: AudioStreamPlayer
var _amb_b: AudioStreamPlayer
var _amb_kind := ""
var _music_cue := ""
var _music_volume := -6.0
var _oneshot_timer := 3.0
var ambience_enabled := false
var listener_pos := Vector3.ZERO

## Random one-shots per ambience: [sound, min gap s, max gap s, volume dB]
const ONESHOTS := {
	"bazaar": [["horn_auto", 2.0, 6.0, -8.0], ["horn_far", 3.0, 8.0, -12.0], ["vendor", 4.0, 10.0, -10.0], ["pigeons", 8.0, 20.0, -10.0], ["bell", 25.0, 50.0, -18.0], ["moo", 30.0, 70.0, -20.0],
		["chatter", 5.0, 12.0, -14.0], ["laugh", 14.0, 30.0, -18.0], ["kid_laugh", 20.0, 45.0, -19.0]],
	"lake": [["bird", 3.0, 9.0, -14.0], ["horn_far", 6.0, 14.0, -16.0], ["vendor", 10.0, 25.0, -16.0], ["chatter", 8.0, 18.0, -18.0], ["kid_laugh", 18.0, 40.0, -20.0]],
	"railway": [["train_horn", 18.0, 40.0, -10.0], ["rail_clack", 2.0, 5.0, -16.0], ["horn_bus", 8.0, 16.0, -12.0], ["horn_far", 3.0, 7.0, -12.0]],
	"upscale": [["bird", 2.0, 6.0, -12.0], ["horn_far", 10.0, 20.0, -18.0]],
	"tech": [["horn_far", 3.0, 8.0, -12.0], ["horn_bus", 10.0, 20.0, -14.0], ["whoosh", 4.0, 9.0, -16.0], ["chatter", 12.0, 25.0, -19.0]],
	"open_roads": [["whoosh", 3.0, 8.0, -12.0], ["bird", 6.0, 14.0, -16.0]],
	"fort": [["drum", 6.0, 16.0, -12.0], ["bird", 3.0, 8.0, -12.0], ["bell", 20.0, 40.0, -20.0], ["moo", 35.0, 80.0, -22.0], ["chatter", 10.0, 22.0, -18.0]],
	"night": [["horn_far", 8.0, 18.0, -18.0]],
}

## Every one-shot Synth.make() knows: all are made on the worker at boot.
const EFFECTS := ["click", "chime", "beep", "go", "cash", "win", "lose", "horn", "horn_auto", "horn_bus",
	"horn_far", "crash", "bump", "scrape", "bell", "pigeons", "bird", "train_horn", "rail_clack", "vendor",
	"drum", "whoosh", "siren", "pickup", "dropoff", "fuel", "door_slam", "knock", "pothole", "breaker",
	"splash", "splat", "skid", "whistle", "air_horn", "order", "glass", "thunder", "moo", "bark", "bleat", "yelp",
	"gasp", "hey", "laugh", "kid_laugh", "cheer", "chatter"]

const MUSIC := {
	"theme": ["drone", 130.81], "theme_soft": ["drone", 130.81], "memory": ["drone", 110.0],
	"garage": ["drone", 146.83], "cafe": ["drone", 146.83], "fort": ["drone", 98.0],
	"tense": ["drone", 103.83], "race_tension": ["race", 112.0], "race": ["race", 128.0],
	"tech_pulse": ["race", 120.0], "upscale": ["drone", 164.81], "outlaws": ["race", 136.0],
	"circuit": ["race", 124.0], "legend": ["drone", 123.47], "legend_rise": ["drone", 130.81],
	"final": ["race", 140.0], "ending": ["drone", 130.81], "victory_soft": ["drone", 155.56],
	# street tunes for free driving, one per kind of place (see Synth.STREET)
	"street_qawwali": ["street", "qawwali"], "street_lake": ["street", "lake"], "street_band": ["street", "band"],
	"street_ghazal": ["street", "ghazal"], "street_electro": ["street", "electro"], "street_campus": ["street", "campus"],
	"street_shehnai": ["street", "shehnai"],
	"street_night": ["street", "night"], "street_highway": ["street", "highway"],
	"street_chase": ["street", "chase"], "street_rush": ["street", "rush"],
	"street_teenmaar": ["street", "teenmaar"],
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX", "Ambience"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	_mastering()
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_players.append(p)
	_music = _player("Music")
	_amb_a = _player("Ambience")
	_amb_b = _player("Ambience")
	apply_volumes()
	Settings.changed.connect(apply_volumes)
	# Long loops (ambience, music) take a noticeable moment to synthesise in
	# GDScript, so make them on a worker thread at boot instead of hitching
	# the game the first time a district or story scene asks for one.
	_warm_task = WorkerThreadPool.add_task(_warm_up, true, "audio warm-up")


## A gentle mastering chain: effects lose their sharpest top end, everything
## goes through a soft compressor so sudden crashes don't jump out, and a
## limiter keeps the sum from ever clipping into distortion.
func _mastering() -> void:
	var sfx := AudioServer.get_bus_index("SFX")
	if AudioServer.get_bus_effect_count(sfx) == 0:
		var shelf := AudioEffectHighShelfFilter.new()
		shelf.cutoff_hz = 4500.0
		shelf.gain = 0.6
		AudioServer.add_bus_effect(sfx, shelf)
		var comp := AudioEffectCompressor.new()
		comp.threshold = -16.0
		comp.ratio = 3.0
		comp.attack_us = 8000.0
		comp.release_ms = 220.0
		AudioServer.add_bus_effect(sfx, comp)
	var amb := AudioServer.get_bus_index("Ambience")
	if AudioServer.get_bus_effect_count(amb) == 0:
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 6000.0
		AudioServer.add_bus_effect(amb, lp)
	if AudioServer.get_bus_effect_count(0) == 0:
		var mc := AudioEffectCompressor.new()
		mc.threshold = -12.0
		mc.ratio = 2.0
		mc.release_ms = 300.0
		AudioServer.add_bus_effect(0, mc)
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, lim)


func heavy_names() -> Array:
	# most urgent first: the title theme, then district ambience, then the
	# remaining music, then the short district one-shots
	var names := [_music_key("theme")]
	# engines first after the theme: the taxi is heard the moment you drive
	for k in Synth.ENGINES:
		names.append("eng_%s_low" % k)
		names.append("eng_%s_high" % k)
	names.append("tyre_squeal")
	names.append("road_roar")
	for n in ["crash", "bump", "glass", "scrape", "horn", "horn_auto", "horn_bus"]:
		names.append(n)
	for k in ONESHOTS:
		names.append("amb_" + k)
	names.append("amb_open_roads")
	names.append("amb_rain")
	names.append("thunder")
	for n in ["moo", "bark", "bleat", "yelp", "siren"]:
		names.append(n)
	for cue in MUSIC:
		names.append(_music_key(cue))
	for k in ONESHOTS:
		for o in ONESHOTS[k]:
			names.append(o[0])
	# every short effect as well: making one the first time it plays took
	# 5-50 ms here and several times that on a phone, a visible freeze
	for n in EFFECTS:
		names.append(n)
	var out := []
	for n in names:
		if not n in out:
			out.append(n)
	return out


func _music_key(cue: String) -> String:
	var m: Array = MUSIC[cue]
	return "%s_%s" % [m[0], str(m[1])]


func _warm_up() -> void:
	for n in heavy_names():
		if _stop_warm:
			return
		_mutex.lock()
		var have: bool = _cache.has(n)
		_mutex.unlock()
		if have:
			continue
		var s := _make(n)
		_mutex.lock()
		if not _cache.has(n):
			_cache[n] = s
		_mutex.unlock()


func _exit_tree() -> void:
	# the game is quitting: let the worker finish its current sound and stop
	if _warm_task != -1:
		_stop_warm = true
		WorkerThreadPool.wait_for_task_completion(_warm_task)
		_warm_task = -1
	_stop_warm = true
	# and wait for any late sounds still being made, so none outlives the game
	_mutex.lock()
	var ids: Array = _pending.values()
	_pending.clear()
	_mutex.unlock()
	for id in ids:
		if int(id) >= 0:
			WorkerThreadPool.wait_for_task_completion(int(id))


## True once every long loop has been made (tests wait on this).
func warmed_up() -> bool:
	return _warm_task == -1 or WorkerThreadPool.is_task_completed(_warm_task)


func is_cached(name: String) -> bool:
	_mutex.lock()
	var have: bool = _cache.has(name)
	_mutex.unlock()
	return have


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func apply_volumes() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Settings.data.master_volume, 0.001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(Settings.data.music_volume, 0.001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(Settings.data.sfx_volume, 0.001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Ambience"), linear_to_db(maxf(Settings.data.sfx_volume * 0.8, 0.001)))


## The stream for a sound if it is ready. If not, it is made on a worker
## and this play is skipped (null), so a sound never freezes a frame.
func stream_ready(name: String) -> AudioStream:
	_mutex.lock()
	var cached: AudioStream = _cache.get(name)
	var pending: bool = _pending.has(name)
	if cached == null and not pending and not _stop_warm:
		# reserve the slot under the lock; the task id is filled in below
		_pending[name] = -1
		_mutex.unlock()
		var id := WorkerThreadPool.add_task(_make_late.bind(name), false, "late sound")
		_mutex.lock()
		_pending[name] = id
	_mutex.unlock()
	return cached


func _make_late(name: String) -> void:
	var s := _make(name)
	_mutex.lock()
	if not _cache.has(name):
		_cache[name] = s
	_mutex.unlock()


func stream(name: String) -> AudioStream:
	_mutex.lock()
	var cached: AudioStream = _cache.get(name)
	_mutex.unlock()
	if cached != null:
		return cached
	var s := _make(name)
	_mutex.lock()
	_cache[name] = s
	_mutex.unlock()
	return s


func _make(name: String) -> AudioStream:
	var s: AudioStream = null
	for ext in [".ogg", ".wav"]:
		if ResourceLoader.exists(OVERRIDE_DIR + name + ext):
			s = load(OVERRIDE_DIR + name + ext)
			break
	if s == null:
		if name.begins_with("amb_"):
			s = Synth.ambience_loop(name.substr(4))
		elif name.begins_with("drone_"):
			s = Synth.drone(float(name.substr(6)))
		elif name.begins_with("street_"):
			s = Synth.street_loop(name.substr(7))
		elif name.begins_with("race_"):
			s = Synth.race_loop(float(name.substr(5)))
		elif name.begins_with("eng_"):
			var parts := name.split("_")
			s = Synth.engine_loop(parts[1], parts[2])
		elif name == "tyre_squeal":
			s = Synth.squeal_loop()
		elif name == "road_roar":
			s = Synth.road_loop()
		else:
			s = Synth.make(name)
	return s


## Per-sound trims so the harsh ones sit back in the mix: crashes, glass,
## whistles, sirens and horns are felt without making anyone jump.
const TRIM := {
	"crash": -6.0, "glass": -7.0, "scrape": -5.0, "whistle": -7.0, "siren": -5.0,
	"horn": -4.0, "horn_auto": -4.0, "horn_bus": -5.0, "air_horn": -5.0, "horn_far": -3.0,
	"whoosh": -4.0, "breaker": -3.0, "pothole": -3.0, "splash": -3.0, "bump": -3.0,
	"door_slam": -4.0, "skid": -4.0, "knock": -2.0, "splat": -3.0, "train_horn": -4.0, "thunder": -4.0,
	"bark": -4.0, "yelp": -5.0, "bleat": -3.0, "moo": -2.0,
}
const LOUDEST := -1.0   # no single effect is played hotter than this


static func level(name: String, volume_db: float) -> float:
	return minf(volume_db + float(TRIM.get(name, 0.0)), LOUDEST)


func play(name: String, volume_db := 0.0, pitch := 1.0) -> void:
	volume_db = level(name, volume_db)
	var st := stream_ready(name)
	if st == null:
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = st
			p.volume_db = volume_db
			p.pitch_scale = pitch
			p.play()
			return


## 3D sound at a world position, attached to `parent`.
func play_at(name: String, parent: Node3D, volume_db := 0.0, pitch := 1.0) -> void:
	if parent == null or not parent.is_inside_tree():
		play(name, volume_db, pitch)
		return
	var st := stream_ready(name)
	if st == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.bus = "SFX"
	p.stream = st
	p.volume_db = level(name, volume_db)
	p.max_db = 0.0
	p.pitch_scale = pitch
	p.unit_size = 12.0
	parent.add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func music(cue: String, volume_db := -6.0) -> void:
	_music_volume = volume_db
	if cue == _music_cue:
		return
	if cue == "" or not MUSIC.has(cue):
		_music_wanted = ""
	_music_cue = cue
	if cue == "" or not MUSIC.has(cue):
		var tw := create_tween()
		tw.tween_property(_music, "volume_db", -40.0, 1.0)
		tw.tween_callback(_music.stop)
		return
	var key := _music_key(cue)
	if not warmed_up() and not is_cached(key):
		_music_wanted = cue     # starts in _process once it is ready
		_music_cue = ""
		return
	_music_wanted = ""
	var tw2 := create_tween()
	if _music.playing:
		tw2.tween_property(_music, "volume_db", -40.0, 0.6)
	tw2.tween_callback(func():
		_music.stream = stream(key)
		_music.volume_db = -40.0
		_music.play())
	tw2.tween_property(_music, "volume_db", _music_volume, 1.2)


func music_cue() -> String:
	return _music_cue if _music_cue != "" else _music_wanted


func ambience(kind: String) -> void:
	if kind == _amb_kind:
		_amb_wanted = ""
		return
	if kind != "" and not warmed_up() and not is_cached("amb_" + kind):
		_amb_wanted = kind      # picked up in _process once the loop is ready
		return
	_amb_wanted = ""
	_amb_kind = kind
	# crossfade a -> b
	var old := _amb_a
	_amb_a = _amb_b
	_amb_b = old
	if kind != "":
		_amb_a.stream = stream("amb_" + kind)
		_amb_a.volume_db = -40.0
		_amb_a.play()
	var tw := create_tween().set_parallel()
	tw.tween_property(_amb_a, "volume_db", -6.0, 2.0)
	tw.tween_property(_amb_b, "volume_db", -40.0, 2.0)
	tw.chain().tween_callback(_amb_b.stop)


func _process(delta: float) -> void:
	Voice.tick()
	if _amb_wanted != "" and is_cached("amb_" + _amb_wanted):
		ambience(_amb_wanted)
	if _music_wanted != "" and is_cached(_music_key(_music_wanted)):
		music(_music_wanted, _music_volume)
	if not ambience_enabled or _amb_kind == "" or not ONESHOTS.has(_amb_kind):
		return
	_oneshot_timer -= delta
	if _oneshot_timer > 0.0:
		return
	var list: Array = ONESHOTS[_amb_kind]
	var pick: Array = list[randi() % list.size()]
	if not warmed_up() and not is_cached(pick[0]):
		_oneshot_timer = 1.0
		return
	play(pick[0], float(pick[3]) + randf_range(-3.0, 1.0), randf_range(0.9, 1.1))
	_oneshot_timer = randf_range(float(pick[1]), float(pick[2])) * 0.6
