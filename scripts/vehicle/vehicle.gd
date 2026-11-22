class_name Vehicle
extends RigidBody3D
## Raycast car. Four suspension rays, tyre grip with a drift mode, an engine
## driven through real gear ratios, steering that tightens with speed, and
## forgiving stability help. Player, rival AI and story cars all use this.
## Inputs are plain properties so any driver (keyboard, touch, AI) can set them.

signal crashed(strength: float, other: Node)
signal gear_changed(gear: int)
signal totalled
signal hazard_hit(kind: String, kmh: float)

var throttle := 0.0
var brake := 0.0
var steer := 0.0
var handbrake := false
var nitro := false

var stats := {}
var vehicle_id := ""
var is_player := false
var power_scale := 1.0          # rivals: personality and rubber-banding
var damage_enabled := true
var damage_scale := 1.0         # races change this
var abs_tc := false
var hazards: RoadHazards = null  # road surface lookups (player and rivals)
const REVERSE_MAX_MS := 8.6          # about 31 km/h backwards
const MAX_SPEED_MS := 85.0          # 306 km/h: above any tuned car with nitro, stops physics flings
var surface_grip := 1.0         # set by the world: dirt verges, wet roads
var surface_roll := 0.0         # extra rolling resistance off the road
var grip_boost := 1.0           # story race mode "superpowers"
var steer_boost := 1.0          # rush mode: sharper steering at speed
var nitro_regen := 1.0          # rush mode: nitro refills faster

var gear := 1
var rpm := 900.0
var speed := 0.0                # forward m/s (signed)
var speed_kmh := 0.0
var on_ground := false
var drifting := false
var slip := 0.0                 # 0..1 for tyre squeal
var nitro_charge := 1.0

var visual: Node3D
var engine: EngineSound
var engine_audio := true       # traffic-free test rigs can switch it off
var _wheel_pivots: Array = []
var _wheel_local: Array[Vector3] = []
var _wheel_contact: Array[bool] = []
var _wheel_ground: Array[Vector3] = []   # last contact point per wheel (for skid marks)
var _wheel_compression: Array[float] = []
var _wheel_spin := 0.0
var _steer_smooth := 0.0
var _prev_velocity := Vector3.ZERO
## Bodies the car touched in the last physics step, read straight from the
## solver. get_colliding_bodies() can miss an animal or cart that was moved
## by setting its position, which made a real bump look like a ghost stop.
var touching: Array[Node] = []
var _flipped_time := 0.0
var _crash_cooldown := 0.0
var _drive_front := false
var _pending_xf := Transform3D.IDENTITY
var _has_pending := false
var _wheel_hazard: Array[int] = []
var _hazard_cd := {}


func setup(id: String, parts := {}, player := false) -> void:
	vehicle_id = id
	is_player = player
	stats = apply_parts(DataDB.vehicle(id).duplicate(true), parts)
	if player:
		apply_cosmetics(stats, id)
	abs_tc = parts.get("electronics", "") == "elec_abs_tc"
	mass = float(stats.mass)
	_drive_front = stats.get("body", "") == "hatch"
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	can_sleep = false
	# Godot's default damping adds a hidden speed-proportional drag that capped
	# cars near 60 km/h. Replace it: drag and rolling resistance are modelled below.
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.6
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, float(stats.wheel_radius) + 0.15, 0.05)
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.4
	physics_material_override.bounce = 0.25   # crashes bounce, they don't crumple
	_build()
	body_entered.connect(_on_body_entered)


## The player's paint job and garage add-ons: colours, extra stats, and the
## list of extras CarBuilder bolts on.
static func apply_cosmetics(s: Dictionary, vehicle_id: String) -> void:
	var paint := DataDB.paint(GameState.paint_for(vehicle_id))
	if not paint.is_empty():
		var cols: Dictionary = s.get("colors", {}).duplicate()
		cols["body"] = paint.body
		cols["top"] = paint.top
		s["colors"] = cols
	s["livery"] = GameState.livery_for(vehicle_id)
	s["plate"] = true
	var extras: Array = GameState.addons_for(vehicle_id)
	s["extras"] = extras.duplicate()
	for id in extras:
		var a := DataDB.addon(id)
		for k in a.get("mul", {}):
			if s.has(k):
				s[k] = float(s[k]) * float(a.mul[k])


static func apply_parts(base: Dictionary, parts: Dictionary) -> Dictionary:
	var s := base
	for seg in parts:
		for p in DataDB.upgrades.get(seg, []):
			if p is Dictionary and p.get("id", "") == parts[seg]:
				for k in p.get("mul", {}):
					if s.has(k):
						s[k] = float(s[k]) * float(p.mul[k])
				for k in p.get("add", {}):
					if s.has(k):
						s[k] = float(s[k]) + float(p.add[k])
	return s


func _build() -> void:
	for c in get_children():
		c.queue_free()
	var r := float(stats.wheel_radius)
	var wb := float(stats.wheelbase)
	var tr := float(stats.track)
	visual = CarBuilder.build(stats.get("body", "sedan"), stats.get("colors", {}), r, wb, tr)
	if stats.has("extras"):
		CarBuilder.add_extras(visual, stats.extras, stats.get("body", "sedan"), r, wb, tr)
	if stats.has("livery"):
		CarBuilder.add_livery(visual, String(stats.livery), stats.get("colors", {}), stats.get("body", "sedan"), r, wb, tr)
	if stats.get("plate", false):
		CarBuilder.add_plates(visual, stats.get("body", "sedan"), r, wb, tr)
	add_child(visual)
	if engine_audio:
		engine = EngineSound.new()
		engine.name = "EngineSound"
		engine.kind = EngineSound.kind_for_body(String(stats.get("body", "sedan")))
		engine.full = is_player
		engine.volume_db = -4.0 if is_player else -8.0
		add_child(engine)
	_wheel_pivots = visual.get_meta("wheels")
	_wheel_local.clear()
	_wheel_contact.clear()
	_wheel_ground.clear()
	_wheel_compression.clear()
	for w in _wheel_pivots:
		_wheel_local.append(w.position)
		_wheel_contact.append(false)
		_wheel_ground.append(Vector3.ZERO)
		_wheel_compression.append(0.0)
		_wheel_hazard.append(-1)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var L := wb + 1.3
	var W := tr + 0.2
	var body: String = stats.get("body", "sedan")
	if body == "bus":
		L = 10.6
		W = 2.5
	elif body == "auto":
		L = 2.5
		W = 1.35
	box.size = Vector3(W, 0.95, L)
	cs.shape = box
	cs.position = Vector3(0, r + 0.62, 0)
	add_child(cs)


# ------------------------------------------------------------------ physics

func _process(_delta: float) -> void:
	if engine:
		# the engine note: revs from the gearbox, rising a little under load at a standstill
		var rev := rpm
		if absf(speed) < 2.0:
			rev = lerpf(rpm, 2400.0, clampf(throttle, 0.0, 1.0) * 0.6)
		engine.rpm = rev
		engine.throttle_load = clampf(throttle, 0.0, 1.0) if (not is_player or GameState.fuel > 0.0) else 0.0
		var lat_g := absf(angular_velocity.y) * absf(speed) / 9.81
		var squeal := maxf(slip, clampf((lat_g - 0.55) * 1.5, 0.0, 0.8))
		if handbrake and speed_kmh > 15.0:
			squeal = maxf(squeal, 0.7)
		engine.slip = clampf(squeal, 0.0, 1.0) if on_ground else 0.0
		engine.speed = absf(speed)


func _physics_process(delta: float) -> void:
	if stats.is_empty():
		return
	_crash_cooldown = maxf(0.0, _crash_cooldown - delta)
	if is_player:
		_read_player_input(delta)
	var xf := global_transform
	var up := xf.basis.y
	var fwd := -xf.basis.z
	var right := xf.basis.x
	var vel := linear_velocity
	speed = vel.dot(fwd)
	speed_kmh = absf(speed) * 3.6
	var max_speed := float(stats.max_speed_kmh) / 3.6 * power_scale
	var r := float(stats.wheel_radius)
	var rest := float(stats.suspension_rest)
	var stiff := float(stats.suspension_stiffness) / 40.0
	var damp_k := float(stats.suspension_damping) / 4.4
	var n := _wheel_local.size()
	var k := mass * 9.81 / (n * 0.45 * rest) * stiff
	var c := 2.0 * sqrt(k * mass / n) * 0.3 * damp_k
	var cond := 1.0
	if is_player:
		cond = clampf(GameState.condition / 100.0, 0.0, 1.0)
	# steering, quicker at low speed, gentler at high speed
	var steer_target := steer * deg_to_rad(float(stats.steer_angle)) * lerpf(1.0, 0.32 * steer_boost, clampf(absf(speed) / max_speed, 0.0, 1.0))
	if is_player and GameState.energy < 25.0:
		steer_target *= 0.85   # tired hands
	_steer_smooth = move_toward(_steer_smooth, steer_target, delta * 2.6 * steer_boost)
	# engine and gears
	var gears: Array = stats.gears
	var fd := float(stats.final_drive)
	var wheel_rpm := absf(speed) / r * 60.0 / TAU
	rpm = clampf(wheel_rpm * float(gears[gear - 1]) * fd, 850.0, 6800.0)
	if rpm > 6000.0 and gear < gears.size():
		gear += 1
		gear_changed.emit(gear)
	elif rpm < 2400.0 and gear > 1:
		var down_rpm := wheel_rpm * float(gears[gear - 2]) * fd
		if down_rpm < 5600.0:
			gear -= 1
			gear_changed.emit(gear)
	var torque_curve := 0.55 + 0.45 * sin(clampf((rpm - 800.0) / 6000.0, 0.0, 1.0) * PI)
	var drive := float(stats.engine_force) * power_scale * torque_curve * float(gears[gear - 1]) / float(gears[0]) * 1.35
	if is_player and cond < 0.3:
		drive *= 0.75   # smoking engine
	var fuel_ok := (not is_player) or GameState.fuel > 0.0
	var reversing := brake > 0.1 and speed < 1.0 and throttle < 0.1
	var accel_input := throttle
	if reversing:
		# a quicker reverse for getting out of tight spots, with its own soft
		# limit so backing up never turns into a second race
		accel_input = -brake * 0.68
		accel_input *= clampf((REVERSE_MAX_MS + speed) / (REVERSE_MAX_MS * 0.15), 0.0, 1.0)
	if not fuel_ok:
		accel_input = 0.0
	if nitro and nitro_charge > 0.0 and accel_input > 0.0:
		drive *= 1.45
		nitro_charge = maxf(0.0, nitro_charge - delta * 0.25)
	else:
		nitro_charge = minf(1.0, nitro_charge + delta * 0.03 * nitro_regen)
	# engine power limit: torque from the gears at low speed, power / speed at high speed
	var power := float(stats.engine_force) * float(stats.get("power_k", 18.0))
	drive = minf(drive, power / maxf(absf(speed), 1.0) * (1.45 if (nitro and nitro_charge > 0.0) else 1.0))
	# soft rev limiter at the car's top speed, which mods raise or lower
	var cap := max_speed * (1.12 if nitro else 1.0)
	if accel_input > 0.0:
		accel_input *= clampf((cap - speed) / (cap * 0.06), 0.0, 1.0)
	var contacts := 0
	slip = 0.0
	drifting = false
	var space := get_world_3d().direct_space_state
	for i in n:
		var local := _wheel_local[i]
		var front := local.z < 0.0
		var origin := xf * (local + Vector3(0, rest, 0))
		var q := PhysicsRayQueryParameters3D.create(origin, origin - up * (rest + r))
		q.exclude = [get_rid()]
		q.collision_mask = 1
		var hit := space.intersect_ray(q)
		var pivot: Node3D = _wheel_pivots[i]
		if hit.is_empty():
			_wheel_contact[i] = false
			pivot.position = local + Vector3(0, -rest * 0.4, 0)
			continue
		contacts += 1
		_wheel_contact[i] = true
		var dist: float = origin.distance_to(hit.position)
		var compression := clampf(rest + r - dist, 0.0, rest + r)
		var comp_vel := (compression - _wheel_compression[i]) / delta
		_wheel_compression[i] = compression
		var normal_force := maxf(0.0, k * compression + c * comp_vel)
		var contact: Vector3 = hit.position
		_wheel_ground[i] = contact
		var at := contact - global_position
		apply_force(up * normal_force, at)
		# road surface under this tyre
		var surf_grip := surface_grip * grip_boost
		var extra_roll := surface_roll
		if hazards:
			var hz := hazards.at(contact)
			var hid := int(hz.get("i", -1))
			if hid != _wheel_hazard[i]:
				_wheel_hazard[i] = hid
				if hid >= 0:
					_hazard_enter(String(hz.kind), at, up, fwd)
			if hz.get("kind", "") == "puddle":
				surf_grip *= 0.45 if speed_kmh > 55.0 else 0.8   # aquaplaning
				extra_roll += 0.06
		# tyre directions
		var wheel_fwd := fwd
		var wheel_right := right
		if front:
			wheel_fwd = fwd.rotated(up, -_steer_smooth)
			wheel_right = right.rotated(up, -_steer_smooth)
		var pv := linear_velocity + angular_velocity.cross(at)
		var lat_v := pv.dot(wheel_right)
		var lon_v := pv.dot(wheel_fwd)
		var grip := float(stats.grip) * (0.9 + 0.1 * cond)
		var rear := not front
		if handbrake and rear:
			grip = float(stats.drift_grip)
			drifting = absf(lat_v) > 2.0
		var mu := grip * 1.15
		var lat_force := -lat_v * mass / n * 9.0 * grip
		var max_lat := normal_force * mu
		if absf(lat_force) > max_lat:
			slip = maxf(slip, clampf((absf(lat_force) - max_lat) / max_lat, 0.0, 1.0))
			lat_force = clampf(lat_force, -max_lat, max_lat)
		var lon_force := 0.0
		var driven := front if _drive_front else rear
		if driven:
			lon_force += accel_input * drive * 0.5
			if absf(accel_input) < 0.05 and absf(lon_v) > 0.5:
				# engine braking when you lift off, stronger in low gears
				var eb := float(stats.engine_force) * 0.09 * float(gears[gear - 1]) / float(gears[0])
				lon_force -= signf(lon_v) * minf(eb, absf(lon_v) * mass / n / delta * 0.3)
		if brake > 0.0 and not reversing:
			var b := float(stats.brake_force) * 1.25 * brake / n * (1.0 if abs_tc else 0.95)
			lon_force -= signf(lon_v) * minf(b, absf(lon_v) * mass / n / delta * 0.5)
		if handbrake and rear:
			lon_force -= signf(lon_v) * minf(float(stats.brake_force) * 0.3, absf(lon_v) * mass / n / delta * 0.4)
		# rolling resistance: tyre Crr plus whatever the surface adds (dirt, puddles),
		# and a little drivetrain drag that grows with speed
		var roll_f := normal_force * (0.013 + extra_roll)
		lon_force -= signf(lon_v) * minf(roll_f, absf(lon_v) * mass / n / delta * 0.5) + lon_v * 3.0
		var max_lon := normal_force * mu * 1.1
		lon_force = clampf(lon_force, -max_lon, max_lon)
		apply_force(wheel_right * lat_force + wheel_fwd * lon_force, at)
		pivot.position = to_local(contact) + Vector3(0, r, 0)
		pivot.rotation.y = -_steer_smooth if front else 0.0
	on_ground = contacts >= 2
	# aerodynamic drag and a little downforce for stability
	# aerodynamic drag (0.5 * air density * Cd * area) and a little downforce
	apply_central_force(-vel * vel.length() * float(stats.get("drag", 0.55)) - up * vel.length_squared() * 1.2 * (1.0 if on_ground else 0.0))
	# stability help: damp sideways yaw and roll, more on Easy
	if on_ground:
		var assist := 0.6 if Settings.data.steering_assist else 0.25
		if GameState.difficulty == "easy":
			assist += 0.3
		if handbrake:
			assist *= 0.3
		var yaw := angular_velocity.dot(up)
		var wanted_yaw := -_steer_smooth * speed / maxf(float(stats.wheelbase), 1.0)
		apply_torque(up * (wanted_yaw - yaw) * mass * assist * 1.2)
		var roll := angular_velocity.dot(fwd)
		apply_torque(-fwd * roll * mass * 0.6)
	else:
		# in the air: keep the car level so jumps land on four wheels
		var level := up.cross(Vector3.UP)
		apply_torque(level * mass * 3.0 - angular_velocity * mass * 0.5)
	# wheel spin visual
	_wheel_spin += speed / r * delta
	for p in _wheel_pivots:
		var spin: Node3D = p.get_node("Spin")
		spin.rotation.x = -_wheel_spin
	_check_flip(delta)
	_detect_impact(delta)
	_prev_velocity = linear_velocity
	if is_player:
		_consume(delta)


## A tyre has just rolled onto a pothole, speed breaker or puddle.
func _hazard_enter(kind: String, at: Vector3, up: Vector3, fwd: Vector3) -> void:
	var now := Time.get_ticks_msec()
	var kmh := speed_kmh
	if kind == "pothole":
		# the wheel drops and slams back: a sharp kick at that corner and a twitch
		var k := clampf(kmh / 50.0, 0.15, 1.4)
		apply_impulse(up * mass * 0.55 * k, at)
		apply_torque_impulse(up * mass * randf_range(-0.12, 0.12) * k)
		if is_player and damage_enabled and kmh > 35.0:
			GameState.condition = maxf(1.0, GameState.condition - (kmh - 35.0) * 0.035 * RideSafety.difficulty_scale())
	if now - int(_hazard_cd.get(kind, 0)) < 600:
		return   # one report per hazard, not one per wheel
	_hazard_cd[kind] = now
	if kind == "breaker" and is_player and damage_enabled and kmh > 45.0:
		GameState.condition = maxf(1.0, GameState.condition - (kmh - 45.0) * 0.05 * RideSafety.difficulty_scale())
	if kind == "puddle":
		apply_central_impulse(-fwd * mass * clampf(kmh / 200.0, 0.0, 0.25))
	hazard_hit.emit(kind, kmh)


## Gamepad and touch steering: ignore stick drift under 0.15, rescale so the
## stick still reaches full lock, and soften the middle so small corrections
## stay small at speed. Keys (always 0 or 1) pass through unchanged.
static func shape_stick(x: float, dead := 0.15) -> float:
	var a := absf(x)
	if a <= dead:
		return 0.0
	var t := minf(1.0, (a - dead) / (1.0 - dead))
	return signf(x) * lerpf(t, t * t, 0.35)


func _read_player_input(_delta: float) -> void:
	throttle = Input.get_action_strength("accelerate")
	brake = Input.get_action_strength("brake")
	steer = shape_stick(Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left"))
	handbrake = Input.is_action_pressed("handbrake")
	nitro = Input.is_action_pressed("nitro")


func _consume(delta: float) -> void:
	var burn := float(stats.fuel_burn) * (0.06 + throttle * 0.94) * delta * 0.12
	GameState.fuel = maxf(0.0, GameState.fuel - burn)
	GameState.stats.distance_km += absf(speed) * delta / 1000.0


func _check_flip(delta: float) -> void:
	if global_transform.basis.y.y < 0.35 and linear_velocity.length() < 3.0:
		_flipped_time += delta
		if _flipped_time > 2.0:
			_flipped_time = 0.0
			upright()
	else:
		_flipped_time = 0.0


## Put the car back on its wheels where it is, facing the same way.
func upright() -> void:
	var fwd := -global_transform.basis.z
	fwd.y = 0
	if fwd.length() < 0.1:
		fwd = Vector3.FORWARD
	var p := global_position + Vector3(0, 1.2, 0)
	place(p, fwd.normalized())


func place(pos: Vector3, facing: Vector3) -> void:
	# Teleports go through _integrate_forces so the physics engine can't undo them.
	var b := Basis.looking_at(facing, Vector3.UP)
	_pending_xf = Transform3D(b, pos)
	_has_pending = true
	global_transform = _pending_xf
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_prev_velocity = Vector3.ZERO
	gear = 1
	reset_physics_interpolation()   # no smeared frame between the old and new spot


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _has_pending:
		_has_pending = false
		state.transform = _pending_xf
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
	# safety net: a solver glitch (a body teleported into the car) must never
	# fling it across the city. No car here goes faster than ~250 km/h.
	if state.linear_velocity.length() > MAX_SPEED_MS:
		state.linear_velocity = state.linear_velocity.limit_length(MAX_SPEED_MS)
	if state.angular_velocity.length() > 12.0:
		state.angular_velocity = state.angular_velocity.limit_length(12.0)
	touching.clear()
	for i in state.get_contact_count():
		var o: Object = state.get_contact_collider_object(i)
		if o is Node and not touching.has(o):
			touching.append(o)


func _detect_impact(_delta: float) -> void:
	var change := linear_velocity - _prev_velocity
	var dv := change.length()
	if dv > 4.0 and _crash_cooldown <= 0.0 and (get_contact_count() > 0 or not touching.is_empty()):
		var other: Node = null
		var bodies: Array = touching.filter(func(b): return is_instance_valid(b))
		for b in get_colliding_bodies():
			if not bodies.has(b):
				bodies.append(b)
		for b in bodies:
			if not String(b.name).begins_with("Ground"):
				other = b
				break
		if other == null:
			# only the ground: a landing off a kerb, a ramp or a bump is not a
			# crash. Count just the sideways jolt, as a scrape would feel.
			dv = Vector2(change.x, change.z).length()
			if dv <= 6.0:
				return
		_crash_cooldown = 0.35
		_impact(dv, other)


func _on_body_entered(_body: Node) -> void:
	pass   # impacts are measured from the velocity change in _detect_impact


func _impact(dv: float, other: Node) -> void:
	crashed.emit(dv, other)
	if not is_player or not damage_enabled:
		return
	var weight := 1.0
	if other is Vehicle:
		weight = clampf((other as Vehicle).mass / mass, 0.4, 2.0)
	elif other is TrafficCar:
		weight = clampf((other as TrafficCar).weight_factor, 0.4, 2.5)
	# Forgiving damage: the player takes about a third of a "real" hit.
	var diff_mult: float = {"easy": 0.6, "medium": 1.0, "hard": 1.4}.get(GameState.difficulty, 1.0)
	var dmg := (dv - 3.0) * weight / float(stats.toughness) * 0.35 * 2.2 * diff_mult * damage_scale
	dmg = clampf(dmg, 0.0, 35.0)
	if GameState.condition > 10.0:
		dmg = minf(dmg, GameState.condition - 5.0)   # one hit never totals a healthy car
	GameState.condition = maxf(0.0, GameState.condition - dmg)
	GameState.stats.crashes += 1
	if GameState.condition <= 0.0:
		totalled.emit()


## Ground contact points of the rear tyres that are on the road (for skid marks).
func rear_contacts() -> Array:
	var out := []
	for i in _wheel_local.size():
		if _wheel_local[i].z > 0.0 and i < _wheel_contact.size() and _wheel_contact[i]:
			out.append(_wheel_ground[i])
	return out
