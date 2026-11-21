class_name EngineSound
extends Node3D
## A car's running sound: two engine loops (low and high revs) pitched and
## crossfaded by rpm and loaded by the throttle, plus tyre squeal and road
## roar for the player. The loops are made on the audio warm-up thread; this
## node waits quietly until they are ready, so it never synthesises in play.

var kind := "petrol"
var rpm := 900.0
var throttle_load := 0.0          # 0 coasting .. 1 full throttle
var slip := 0.0          # 0..1 tyre squeal
var speed := 0.0         # m/s, for road roar
var full := false        # the player's car: positional off, with squeal and roar
var volume_db := 0.0
var _low: Node
var _high: Node
var _squeal: Node
var _road: Node
var _ready_ok := false

const LOW_RPM := {"petrol": 960.0, "auto": 1260.0, "diesel": 660.0, "bike": 1440.0}
const HIGH_RPM := {"petrol": 3540.0, "auto": 2850.0, "diesel": 1920.0, "bike": 4800.0}


static func kind_for_body(body: String) -> String:
	match body:
		"auto":
			return "auto"
		"bus", "truck":
			return "diesel"
		"bike":
			return "bike"
	return "petrol"


func _make_player(stream_name: String) -> Node:
	var p: Node
	if full:
		var a := AudioStreamPlayer.new()
		a.bus = "SFX"
		p = a
	else:
		var a3 := AudioStreamPlayer3D.new()
		a3.bus = "SFX"
		a3.unit_size = 9.0
		a3.max_distance = 70.0
		p = a3
	p.stream = Audio.stream(stream_name)
	p.volume_db = -60.0
	add_child(p)
	p.play()
	return p


func _try_start() -> void:
	var names := ["eng_%s_low" % kind, "eng_%s_high" % kind]
	if full:
		names += ["tyre_squeal", "road_roar"]
	for n in names:
		if not Audio.is_cached(n):
			return
	_low = _make_player(names[0])
	_high = _make_player(names[1])
	if full:
		_squeal = _make_player("tyre_squeal")
		_road = _make_player("road_roar")
	_ready_ok = true


func _process(delta: float) -> void:
	if not _ready_ok:
		_try_start()
		if not _ready_ok:
			return
	var lo: float = LOW_RPM.get(kind, 960.0)
	var hi: float = HIGH_RPM.get(kind, 3540.0)
	# 0 at idle, 1 at the high layer's rpm, and beyond
	var x := clampf((rpm - lo) / (hi - lo), 0.0, 1.0)
	var mix := smoothstep(0.15, 0.85, x)
	var loud := lerpf(-9.0, 0.0, clampf(throttle_load * 0.7 + x * 0.5, 0.0, 1.0))
	_apply(_low, rpm / lo, loud + linear_to_db(maxf(1.0 - mix, 0.001)) + volume_db, delta)
	_apply(_high, rpm / hi, loud + linear_to_db(maxf(mix, 0.001)) - 2.0 + volume_db, delta)
	if _squeal:
		_apply(_squeal, 0.9 + slip * 0.25, linear_to_db(maxf(slip, 0.001)) - 6.0 + volume_db, delta)
	if _road:
		var sp := clampf(speed / 30.0, 0.0, 1.0)
		_apply(_road, 0.7 + sp * 0.6, linear_to_db(maxf(sp, 0.001)) - 10.0 + volume_db, delta)


func _apply(p: Node, pitch: float, db: float, delta: float) -> void:
	if p == null:
		return
	p.pitch_scale = clampf(lerpf(p.pitch_scale, pitch, clampf(delta * 12.0, 0.0, 1.0)), 0.4, 3.0)
	p.volume_db = lerpf(p.volume_db, maxf(db, -60.0), clampf(delta * 10.0, 0.0, 1.0))


func quiet() -> void:
	for p in [_low, _high, _squeal, _road]:
		if p:
			p.volume_db = -60.0
