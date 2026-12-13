class_name AIDriver
extends Node
## Drives a Vehicle along a path of points. Slows for corners, keeps to the
## line, and has a personality: reckless rivals brake late and bump, clean ones
## keep their distance, aggressive ones lean into the player.

var car: Vehicle
var path := PackedVector3Array()
var index := 0
var loop := false
var personality := "clean"
var skill := 0.85                  # 0..1
var chase_target: Node3D = null    # pursuit/combat: steer toward this instead
var finished := false
var progress := 0.0                # path points passed, for race positions
var _stuck := 0.0


func _physics_process(delta: float) -> void:
	if car == null or path.size() < 2 or finished:
		if car:
			car.throttle = 0.0
			car.brake = 1.0
		return
	var pos := car.global_position
	# advance along the path
	# at most one lap of the path per frame: a looped path that fits inside
	# 12 m would otherwise spin here forever and freeze the game
	var steps := 0
	while index < path.size() and steps < path.size() and Vector2(path[index].x - pos.x, path[index].z - pos.z).length() < 12.0:
		steps += 1
		index += 1
		progress += 1.0
		if index >= path.size():
			if loop:
				index = 0
			else:
				finished = true
				return
	var look_i := mini(index + 1, path.size() - 1)
	var aim := path[index].lerp(path[look_i], 0.4)
	if chase_target and is_instance_valid(chase_target) and pos.distance_to(chase_target.global_position) < 60.0:
		aim = chase_target.global_position
	var to := aim - pos
	to.y = 0
	var fwd := -car.global_transform.basis.z
	fwd.y = 0
	var ang := fwd.normalized().signed_angle_to(to.normalized(), Vector3.UP)
	car.steer = clampf(-ang * 2.2, -1.0, 1.0)
	# corner speed: look further ahead and measure the bend
	var far_i := mini(index + 3, path.size() - 1)
	var bend := 0.0
	if far_i > index:
		var d1 := (path[look_i] - path[index]).normalized()
		var d2 := (path[far_i] - path[look_i]).normalized()
		bend = acos(clampf(d1.dot(d2), -1.0, 1.0))
	var max_v := float(car.stats.max_speed_kmh) / 3.6
	var corner_v := lerpf(max_v, 9.0, clampf(bend / 1.2, 0.0, 1.0))
	if personality == "reckless":
		corner_v *= 1.15
	elif personality == "clean":
		corner_v *= 0.95
	var want := minf(max_v * (0.75 + skill * 0.25), corner_v)
	var v := car.speed
	if v < want:
		car.throttle = 1.0
		car.brake = 0.0
	elif v > want + 3.0:
		car.throttle = 0.0
		car.brake = clampf((v - want) / 8.0, 0.2, 1.0)
	else:
		car.throttle = 0.4
		car.brake = 0.0
	car.handbrake = bend > 1.0 and v > 14.0 and personality != "clean"
	car.nitro = personality == "aggressive" and bend < 0.15 and v > 15.0
	# unstick
	if absf(v) < 1.0 and car.throttle > 0.5:
		_stuck += delta
		if _stuck > 3.0:
			_stuck = 0.0
			var p := path[index]
			var nxt := path[mini(index + 1, path.size() - 1)]
			var dir := (nxt - p)
			dir.y = 0
			car.place(p + Vector3(0, 1.0, 0), dir.normalized() if dir.length() > 0.1 else Vector3.FORWARD)
	else:
		_stuck = 0.0
