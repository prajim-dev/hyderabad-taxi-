extends Node
## Close-up look at the taxi from several sides (visual debugging).
##   xvfb-run godot --path . --rendering-driver opengl3 res://tests/car_closeup.tscn

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots/car")
	var world: Node = load("res://scenes/city/world.tscn").instantiate()
	add_child(world)
	while not world.get("ready_to_play"):
		await get_tree().process_frame
	while Story.is_busy():
		world.dialogue._end()
		await get_tree().process_frame
	var car: Vehicle = world.car
	GameState.time_of_day = 11.0
	world.cam.orbit_yaw = -PI * 0.5
	await _wait(1.0)
	GameState.condition = 22.0
	for k in 6:
		await _wait(0.25)
		await _shot("seq%d" % k)
	GameState.condition = 100.0
	await _wait(0.5)
	for cond in [100.0, 22.0]:
		GameState.condition = cond
		for i in 4:
			world.cam.orbit_yaw = -PI + i * PI * 0.5
			await _wait(1.2)
			await _shot("c%d_yaw%d" % [int(cond), i])
	GameState.condition = 22.0
	world.cam.orbit_yaw = -PI * 0.5
	await _wait(1.0)
	for q in [0, 2]:
		world.cam.set_post_quality(q)
		await _wait(0.3)
		await _shot("smoke_post%d" % q)
	world.look._smoke.visible = false
	await _wait(0.3)
	await _shot("smoke_hidden")
	world.look._smoke.visible = true
	# driving fast, nitro on
	GameState.condition = 100.0
	world.cam.orbit_yaw = 0.0
	for k in 90:
		car.throttle = 1.0
		car.nitro = k > 30
		await get_tree().physics_frame
	await _shot("drive_fast")
	car.nitro = false
	for k in 30:
		car.throttle = 0.0
		car.brake = 1.0
		await get_tree().physics_frame
	await _shot("braking")
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://shots/car/%s.png" % name)
	print("shot ", name)
