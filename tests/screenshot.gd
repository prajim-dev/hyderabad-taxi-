extends Node
## Visual check: renders the intro, menu and city and saves PNGs to user://shots.
## Run with a real renderer, e.g. under xvfb:
##   xvfb-run godot --path . --rendering-driver opengl3 res://tests/screenshot.tscn

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	var intro: Node = load("res://scenes/menus/intro.tscn").instantiate()
	add_child(intro)
	intro.set("_t", 3.0)
	await _wait(0.3)
	await _shot("01_studio_card")
	intro.set("_t", 11.0)
	await _wait(0.3)
	await _shot("02_reveal_flight")
	intro.set("_t", 15.8)
	await _wait(0.3)
	await _shot("03_title")
	intro.set("_done", true)
	intro.queue_free()
	var world: Node = load("res://scenes/city/world.tscn").instantiate()
	add_child(world)
	while not world.get("ready_to_play"):
		await get_tree().process_frame
	await _wait(0.8)
	await _shot("04_story_scene")
	while Story.is_busy():
		world.dialogue._end()
		await get_tree().process_frame
	var car: Vehicle = world.car
	await _wait(1.5)
	await _shot("05_taxi_old_city")
	# visit some districts
	var places := [["tank_bund", "06_tank_bund"], ["hitec_city", "07_hitec_city"], ["golconda", "08_golconda"], ["madhapur", "09_madhapur"], ["secunderabad", "10_secunderabad"]]
	for p in places:
		var d := DataDB.district(p[0])
		var c := Vector3(float(d.center[0]) * 2.0, 0, float(d.center[1]) * 2.0)
		var id: int = world.city.net.nearest(c + Vector3(40, 0, 60), 300.0)
		var pos: Vector3 = world.city.net.points[id]
		var nb: Vector3 = world.city.net.points[world.city.net.neighbours(id)[0]]
		car.place(pos + Vector3(0, 0.8, 0), (nb - pos).normalized())
		print('placed ', car.global_position, ' valid ', is_instance_valid(car), ' in tree ', car.is_inside_tree())
		await get_tree().physics_frame
		print('after frame ', car.global_position)
		world.cam.snap()
		await _wait(2.0)
		print(p[0], " target ", pos, " car ", car.global_position, " paused ", get_tree().paused)
		await _shot(p[1])
	GameState.time_of_day = 21.0
	await _wait(1.0)
	await _shot("11_night")
	print("shots saved to ", ProjectSettings.globalize_path("user://shots"))
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://shots/%s.png" % name)
	print("shot ", name)
