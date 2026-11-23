class_name TrafficCar
extends RigidBody3D
## A city car, auto-rickshaw, bus or truck that drives the road graph on the
## left, honks, brakes for obstacles, and bounces off when bumped. After a hit
## it shakes it off and carries on, so the streets stay lively and forgiving.

var net: RoadNet
var kind := "hatch"
var weight_factor := 1.0
var cruise := 11.0
var _from := -1
var _to := -1
var _stun := 0.0
var _honk_cd := 0.0
var _wheels: Array = []
var _spin := 0.0
var _blocked_time := 0.0
var _event_wait := 0.0
var _tipped := 0.0
var _upright_to := Vector3.INF   # applied in _integrate_forces so physics keeps it
var lane_offset := 2.2
var engine: EngineSound
static var hazards: RoadHazards = null   # shared: traffic slows for speed breakers
static var peds: PedestrianManager = null   # shared: traffic stops for people crossing
static var events: CityEvents = null        # shared: traffic queues behind processions and stops at closures
static var make_way_for: Vehicle = null      # rush mode: traffic squeezes to the kerb for this car
static var horn_from: Vehicle = null         # musical air horn: traffic ahead makes way for a few seconds
static var horn_until := 0

const KINDS := {
	"auto": {"body": "auto", "mass": 380.0, "speed": 9.0, "weight": 0.45, "colors": {"body": "#3d8b3d", "top": "#f2c230", "trim": "#1d1a24"}, "r": 0.24},
	"hatch": {"body": "hatch", "mass": 950.0, "speed": 12.0, "weight": 0.9, "colors": {}, "r": 0.3},
	"sedan": {"body": "sedan", "mass": 1200.0, "speed": 13.0, "weight": 1.0, "colors": {}, "r": 0.33},
	"suv": {"body": "suv", "mass": 1700.0, "speed": 13.0, "weight": 1.2, "colors": {}, "r": 0.36},
	"van": {"body": "van", "mass": 1100.0, "speed": 11.0, "weight": 1.0, "colors": {}, "r": 0.28},
	"pickup": {"body": "pickup", "mass": 1300.0, "speed": 10.0, "weight": 1.1, "colors": {}, "r": 0.3},
	"bike": {"body": "bike", "mass": 220.0, "speed": 12.5, "weight": 0.3, "colors": {}, "r": 0.3},
	"bus": {"body": "bus", "mass": 9000.0, "speed": 9.5, "weight": 2.2, "colors": {"body": "#c4473e", "top": "#f1e3c6", "trim": "#dedad0"}, "r": 0.5},
	"truck": {"body": "truck", "mass": 7000.0, "speed": 8.5, "weight": 2.0, "colors": {"body": "#e07a2e", "top": "#2f6fa0", "trim": "#dedad0"}, "r": 0.5},
}
const CAR_COLORS := ["#f4f1ea", "#9aa3ad", "#26232e", "#8a2f2f", "#2f4f7a", "#c9c2b0", "#5a6b4a", "#b3542f", "#c3c6cb", "#6e1f2a", "#e8e2d4", "#3e6fc4", "#7d7a78"]
const SHIRTS := ["#e8513a", "#3e6fc4", "#f4f1ea", "#4f9d4a", "#f2c230", "#9fb7d0", "#26232e", "#c9408f"]
const HELMETS := ["#26232e", "#e8513a", "#f4f1ea", "#3e6fc4", "#f2c230"]
const PICKUP_TARPS := ["#2f6fa0", "#3a7a3a", "#c4473e", "#f2c230"]
## Bus liveries (city red and cream, metro green, airport blue) and truck paint.
const BUS_LIVERIES := [{"body": "#c4473e", "top": "#f1e3c6"}, {"body": "#3a8a5a", "top": "#f1e3c6"}, {"body": "#2f6fa0", "top": "#f4f1ea"}]
const TRUCK_PAINT := [{"body": "#e07a2e", "top": "#2f6fa0"}, {"body": "#f2c230", "top": "#c4473e"}, {"body": "#3a7a3a", "top": "#e9d8a6"}, {"body": "#c9408f", "top": "#2f6fa0"}]


func setup(road_net: RoadNet, k: String, start_id: int, rng: RandomNumberGenerator) -> void:
	net = road_net
	kind = k
	var info: Dictionary = KINDS[k]
	var colors: Dictionary = info.colors.duplicate()
	if colors.is_empty():
		var c: String = CAR_COLORS[rng.randi() % CAR_COLORS.size()]
		colors = {"body": c, "top": c, "trim": "#cfcfcf"}
		if k == "bike":
			colors = {"body": c, "top": SHIRTS[rng.randi() % SHIRTS.size()], "trim": HELMETS[rng.randi() % HELMETS.size()]}
		elif k == "pickup":
			colors = {"body": c, "top": PICKUP_TARPS[rng.randi() % PICKUP_TARPS.size()], "trim": "#7d7a78"}
	if k == "bus":
		colors = BUS_LIVERIES[rng.randi() % BUS_LIVERIES.size()].duplicate()
		colors["trim"] = "#dedad0"
	elif k == "truck":
		colors = TRUCK_PAINT[rng.randi() % TRUCK_PAINT.size()].duplicate()
		colors["trim"] = "#dedad0"
	mass = info.mass
	weight_factor = info.weight
	cruise = float(info.speed) * rng.randf_range(0.85, 1.15)
	lane_offset = 3.2 if k == "bus" or k == "truck" else (1.6 if k == "bike" else 2.2)
	var vis := CarBuilder.build(info.body, colors, info.r, 2.5, 1.5)
	add_child(vis)
	_wheels = vis.get_meta("wheels")
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	match k:
		"bus": box.size = Vector3(2.5, 2.8, 10.6)
		"truck": box.size = Vector3(2.4, 2.6, 7.0)
		"auto": box.size = Vector3(1.3, 1.6, 2.5)
		"bike": box.size = Vector3(0.7, 1.5, 1.8)
		"suv": box.size = Vector3(1.9, 1.6, 4.2)
		"van": box.size = Vector3(1.6, 1.6, 3.8)
		_: box.size = Vector3(1.7, 1.2, 3.8)
	cs.shape = box
	cs.position = Vector3(0, box.size.y * 0.5 + 0.2, 0)
	add_child(cs)
	contact_monitor = true
	max_contacts_reported = 2
	angular_damp = 2.0
	linear_damp = 0.3
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.3, 0)
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.3
	physics_material_override.friction = 0.5
	body_entered.connect(_on_hit)
	_from = start_id
	_pick_next(rng)
	var p := _lane_point()
	var dir := _dir()
	global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), p + Vector3(0, 0.25, 0))
	reset_physics_interpolation()


func _dir() -> Vector3:
	if _to < 0:
		return Vector3.FORWARD
	var d := net.points[_to] - net.points[_from]
	d.y = 0
	return d.normalized() if d.length() > 0.01 else Vector3.FORWARD


func _lane_point() -> Vector3:
	var d := _dir()
	var left := Vector3(d.z, 0, -d.x)
	return net.points[_from] + left * lane_offset


func _pick_next(rng: RandomNumberGenerator = null) -> void:
	var nbs := net.neighbours(_from)
	if nbs.is_empty():
		_to = -1
		return
	var choices := []
	for nb in nbs:
		if int(nb) != _to:
			choices.append(int(nb))
	# don't turn into a road a procession or a convoy has shut, if there's another way
	var open := choices.filter(func(n): return not net.is_closed(n))
	if not open.is_empty():
		choices = open
	var prev := _to
	if choices.is_empty():
		_to = int(nbs[0])
	else:
		_to = choices[(rng.randi() if rng else randi()) % choices.size()]
	if prev == _to:
		pass


func set_engine(on: bool) -> void:
	if on and engine == null:
		engine = EngineSound.new()
		engine.kind = EngineSound.kind_for_body(String(KINDS[kind].body))
		engine.volume_db = 2.0 if kind in ["bus", "truck", "auto"] else -2.0
		add_child(engine)
	elif not on and engine != null:
		engine.queue_free()
		engine = null


func _process(_delta: float) -> void:
	if engine:
		# fake a gearbox: revs climb through each "gear" and drop back
		var v := linear_velocity.length()
		var band := 5.5 if kind != "bike" else 7.0
		var g := floorf(v / band)
		var lo: float = EngineSound.LOW_RPM.get(engine.kind, 960.0)
		engine.rpm = lo + (fmod(v, band) / band) * lo * 2.2 + g * lo * 0.25
		engine.throttle_load = 0.8 if v < cruise * 0.9 else 0.35
		engine.speed = v


func _physics_process(delta: float) -> void:
	_honk_cd = maxf(0.0, _honk_cd - delta)
	# tipped over by a hard knock: after a moment, set it back on its wheels
	# in its lane, so crashes stay forgiving and the streets never jam
	if global_transform.basis.y.y < 0.5:
		_tipped += delta
		if _tipped > 2.0:
			_tipped = 0.0
			if _to >= 0:
				var a := net.points[_from]
				var seg := net.points[_to] - a
				var f := clampf((global_position - a).dot(seg) / maxf(seg.length_squared(), 0.01), 0.0, 1.0)
				var dd := _dir()
				_upright_to = a + seg * f + Vector3(dd.z, 0, -dd.x) * lane_offset + Vector3(0, 0.6, 0)
			else:
				# at a dead end there is no lane to put it back in: right it where it lies
				var p := global_position
				_upright_to = Vector3(p.x, maxf(p.y, 0.0) + 0.6, p.z)
			# a resting body skips _integrate_forces, so wake it for the reset
			sleeping = false
	else:
		_tipped = 0.0
	if _stun > 0.0:
		_stun -= delta
		return
	if _to < 0:
		return
	var target := net.points[_to]
	var d := _dir()
	var left := Vector3(d.z, 0, -d.x)
	var offset := lane_offset
	var squeeze := false
	var pusher: Vehicle = make_way_for
	if pusher == null and horn_from and Time.get_ticks_msec() < horn_until:
		pusher = horn_from
	if pusher and is_instance_valid(pusher):
		var to_p := pusher.global_position - global_position
		# the rushing taxi is close behind (or coming head-on): hug the kerb and ease off
		if to_p.length() < 45.0 and absf(to_p.y) < 4.0:
			squeeze = true
			offset = lane_offset + 1.6
	var aim := target + left * offset
	var to_aim := aim - global_position
	to_aim.y = 0
	if to_aim.length() < 6.0:
		_from = _to
		_pick_next()
		return
	var want := cruise
	if hazards and hazards.breaker_ahead(global_position, d, 12.0):
		want = minf(want, 3.5)
	if squeeze:
		want *= 0.6
	if peds and peds.blocking(global_position, d, 11.0):
		want = 0.0
		if _honk_cd <= 0.0 and randf() < 0.02:
			_honk_cd = randf_range(3.0, 6.0)
			Audio.play_at("horn_auto" if kind == "auto" else "horn", self, -8.0, randf_range(0.95, 1.1))
	if events and events.blocking(global_position, d, 14.0):
		want = 0.0
		_event_wait += delta
		if _event_wait > 18.0:
			# tired of waiting: turn round and find another way
			_event_wait = 0.0
			var tmp2 := _from
			_from = _to
			_to = tmp2
		elif _honk_cd <= 0.0 and randf() < 0.01:
			_honk_cd = randf_range(4.0, 8.0)
			Audio.play_at("horn_auto" if kind == "auto" else "horn", self, -10.0, randf_range(0.95, 1.1))
	else:
		_event_wait = 0.0
	# look ahead for anything in the way
	var fwd := -global_transform.basis.z
	var space := get_world_3d().direct_space_state
	var origin := global_position + Vector3(0, 0.9, 0) + fwd * 3.0
	var q := PhysicsRayQueryParameters3D.create(origin, origin + fwd * 14.0)
	q.exclude = [get_rid()]
	q.collision_mask = 2
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var dist: float = origin.distance_to(hit.position)
		want = cruise * clampf((dist - 3.0) / 11.0, 0.0, 1.0)
		if dist < 9.0 and _honk_cd <= 0.0 and hit.collider is Vehicle:
			_honk_cd = randf_range(2.5, 6.0)
			Audio.play_at("horn_bus" if kind == "bus" else ("horn_auto" if kind == "auto" else "horn"), self, -4.0, randf_range(0.9, 1.1))
		_blocked_time += delta
	else:
		_blocked_time = 0.0
	if _blocked_time > 8.0:
		# give up and turn around so nothing stays stuck forever
		_blocked_time = 0.0
		var tmp := _from
		_from = _to
		_to = tmp
	var dir := to_aim.normalized()
	var v := linear_velocity
	var horizontal := Vector3(v.x, 0, v.z)
	var desired := dir * want
	var change := (desired - horizontal) * minf(1.0, delta * 2.0)
	linear_velocity = Vector3(horizontal.x + change.x, v.y, horizontal.z + change.z)
	# turn to face the direction of travel
	var cur := -global_transform.basis.z
	cur.y = 0
	var yaw_err := cur.normalized().signed_angle_to(dir, Vector3.UP)
	angular_velocity = Vector3(angular_velocity.x * 0.5, yaw_err * 3.0, angular_velocity.z * 0.5)
	_spin += horizontal.length() * delta / 0.3
	for w in _wheels:
		w.get_node("Spin").rotation.x = -_spin


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _upright_to == Vector3.INF:
		return
	var d := _dir()
	state.transform = Transform3D(Basis.looking_at(d if d.length() > 0.1 else Vector3.FORWARD, Vector3.UP), _upright_to)
	state.linear_velocity = Vector3.ZERO
	state.angular_velocity = Vector3.ZERO
	_upright_to = Vector3.INF


func _on_hit(body: Node) -> void:
	if body is Vehicle:
		_stun = 2.5
		if _honk_cd <= 0.0:
			_honk_cd = 2.0
			Audio.play_at("horn_auto" if kind == "auto" else "horn", self, -2.0, 0.95)
