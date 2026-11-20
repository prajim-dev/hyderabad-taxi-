extends Node
## Measures each car on a flat test pad: 0-50, 0-100, top speed in 25 s and
## braking distance from 100 km/h. Prints a table; exit code 0 always (the
## functional tests check the limits). Run:
##   godot --headless --path . res://tests/vehicle_bench.tscn

func _ready() -> void:
	Engine.max_fps = 0
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	ground.add_child(cs)
	add_child(ground)
	GameState.reset_new_game("medium")
	for vid in ["ambassador_classic", "hatchback_cab", "sedan_cab", "rival_sport"]:
		for parts in [{}, {"engine": "engine_ecu", "transmission": "trans_race", "tyres": "tyre_race", "brakes": "brake_race"}]:
			var r := await bench(vid, parts)
			print("%-20s %-6s 0-50 %5.1fs  0-100 %5.1fs  top %3d km/h (cap %3d)  brake 100-0 %5.1f m" % [vid, "mods" if parts.size() > 0 else "stock", r.t50, r.t100, int(r.top), int(r.cap), r.brake])
	get_tree().quit()


func bench(vid: String, parts: Dictionary) -> Dictionary:
	var car := Vehicle.new()
	car.collision_layer = 2
	car.collision_mask = 1
	add_child(car)
	car.setup(vid, parts, false)
	car.place(Vector3(0, 0.8, 0), Vector3.FORWARD)
	for i in 30:
		await get_tree().physics_frame
	var t := 0.0
	var t50 := -1.0
	var t100 := -1.0
	car.throttle = 1.0
	while t < 25.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if t50 < 0.0 and car.speed_kmh >= 50.0:
			t50 = t
		if t100 < 0.0 and car.speed_kmh >= 100.0:
			t100 = t
	var top := car.speed_kmh
	# brake test from 100
	var dist := -1.0
	if top >= 100.0:
		while car.speed_kmh > 100.0:
			car.throttle = 0.0
			await get_tree().physics_frame
		car.throttle = 0.0
		car.brake = 1.0
		var p0 := car.global_position
		var n := 0
		while car.speed_kmh > 1.0 and n < 900:
			await get_tree().physics_frame
			n += 1
		dist = car.global_position.distance_to(p0)
	var cap := float(car.stats.max_speed_kmh)
	car.queue_free()
	await get_tree().physics_frame
	return {"t50": t50, "t100": t100, "top": top, "cap": cap, "brake": dist}
