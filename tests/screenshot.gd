extends Node
## Visual check: renders the intro, menu and city and saves PNGs to user://shots.
## Run with a real renderer, e.g. under xvfb:
##   xvfb-run godot --path . --rendering-driver opengl3 res://tests/screenshot.tscn

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	var intro: Node = load("res://scenes/menus/intro.tscn").instantiate()
	add_child(intro)
	intro.set("_frames", 10)   # past the intro's warm-up frames, so the clock is live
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
	# the main menu over the Charminar street
	var menu: Node = load("res://scenes/menus/main_menu.tscn").instantiate()
	add_child(menu)
	await _wait(1.0)
	await _shot("03b_main_menu")
	menu.queue_free()
	await _wait(0.2)
	var world: Node = load("res://scenes/city/world.tscn").instantiate()
	add_child(world)
	while not world.get("ready_to_play"):
		await get_tree().process_frame
	await _wait(0.8)
	await _shot("04_story_scene")
	# two people talking: Rafiq answers, Iqbal listens on the right
	for i in 6:
		world.dialogue._advance()
	await _wait(0.4)
	await _shot("04b_story_two_people")
	while Story.is_busy():
		world.dialogue._end()
		await get_tree().process_frame
	var car: Vehicle = world.car
	await _wait(1.5)
	await _shot("05_taxi_old_city")
	# a cow and a hand cart on an Old City street
	for i in 30:
		world.life._recycle()
	for kind in ["cow", "cart", "dog", "goat"]:
		var an: Array = world.life.animals.filter(func(x): return x.kind == kind)
		if an.is_empty():
			continue
		var b: Node3D = an[0].body
		var f: Vector3 = an[0].dir
		car.place(b.global_position - f * 11.0 + Vector3(0, 0.8, 0), f)
		await get_tree().physics_frame
		world.cam.snap()
		await _wait(1.0)
		await _shot("19_" + kind)
	# city events: a Ganesh procession, a Bonalu procession, a baraat, a VIP convoy
	GameState.time_of_day = 17.5
	world.events.enabled = false
	for kind in ["ganesh", "bonalu", "baraat", "vip"]:
		world.events.stop()
		var eid: int = world.city.net.nearest(car.global_position + Vector3(120, 0, 0), 300.0)
		if not world.events.start(kind, eid):
			continue
		var ev: Dictionary = world.events.ev
		var s_look: float = float(ev.head) + 9.0 if ev.type != "convoy" else 4.0
		var t: Vector3 = world.events.tangent(s_look)
		if ev.type == "convoy":
			ev.phase_t = 0.0
			await _wait(0.2)
			ev.head = 38.0
			s_look = 70.0
			t = world.events.tangent(s_look)
		car.place(world.events.at(s_look) + Vector3(t.z, 0, -t.x) * 3.0 + Vector3(0, 0.8, 0), -t)
		await get_tree().physics_frame
		world.cam.snap()
		await _wait(1.2)
		await _shot("21_event_" + kind)
	world.events.stop()
	# visit some districts
	var places := [["tank_bund", "06_tank_bund"], ["hitec_city", "07_hitec_city"], ["golconda", "08_golconda"], ["madhapur", "09_madhapur"], ["secunderabad", "10_secunderabad"], ["ameerpet", "12_ameerpet"], ["abids_koti", "13_abids_koti"], ["dilsukhnagar", "14_dilsukhnagar"], ["airport_road", "15_airport_road"], ["begumpet", "16_begumpet"], ["kukatpally", "17_kukatpally"], ["uppal", "24_uppal"], ["lb_nagar", "25_lb_nagar"], ["mehdipatnam", "26_mehdipatnam"], ["falaknuma", "28_falaknuma", "falaknuma_palace"], ["osmania", "29_osmania", "osmania_arts"], ["kondapur", "30_kondapur", "botanical_garden"], ["attapur", "31_attapur", "mir_alam_tank"]]
	for p in places:
		var d := DataDB.district(p[0])
		var c := Vector3(float(d.center[0]) * 2.0, 0, float(d.center[1]) * 2.0)
		var id: int = world.city.net.nearest(c + Vector3(40, 0, 60), 300.0)
		var pos: Vector3 = world.city.net.points[id]
		var nb: Vector3 = world.city.net.points[world.city.net.neighbours(id)[0]]
		var facing: Vector3 = (nb - pos).normalized()
		if p.size() > 2:
			# face the area's landmark from the nearest road
			var lm: Vector3 = world.city.landmarks[p[2]]
			id = world.city.net.nearest(lm, 400.0)
			pos = world.city.net.points[id]
			facing = Vector3(lm.x - pos.x, 0, lm.z - pos.z).normalized()
		car.place(pos + Vector3(0, 0.8, 0), facing)
		await get_tree().physics_frame
		world.cam.snap()
		await _wait(2.0)
		await _shot(p[1])
	# a monsoon shower in full swing
	GameState.time_of_day = 16.0
	world.weather.force(1.0, 2.0)
	world.weather.rain = 1.0
	world.weather.wet = 1.0
	car.linear_velocity = -car.global_transform.basis.z * 14.0
	await _wait(1.2)
	await _shot("18_monsoon")
	world.weather.force(0.0)
	world.weather.rain = 0.0
	world.weather.wet = 0.0
	GameState.time_of_day = 21.0
	await _wait(1.0)
	await _shot("11_night")
	# night light trails: the taxi and the traffic round it streak red and gold
	var tb_id: int = world.city.net.nearest(Vector3(230, 0, -110) * world.city.S, 300.0)
	var tb_nb: Array = world.city.net.neighbours(tb_id)
	var tb_dir := Vector3.FORWARD
	if not tb_nb.is_empty():
		tb_dir = (world.city.net.points[tb_nb[0]] - world.city.net.points[tb_id]).normalized()
	car.place(world.city.net.points[tb_id] + Vector3(0, 0.8, 0), tb_dir)
	await get_tree().physics_frame
	world.cam.snap()
	world.cam.orbit_yaw = 0.9
	for i in 100:
		car.linear_velocity = -car.global_transform.basis.z * 20.0
		await get_tree().physics_frame
	await _shot("32_night_trails")
	# the flow state: the city goes dreamy
	world.flow.meter = 1.0
	world.flow.step(0.01)
	for i in 110:
		car.linear_velocity = -car.global_transform.basis.z * 24.0
		await get_tree().physics_frame
	await _shot("33_flow")
	world.cam.orbit_yaw = 0.0
	world.flow.meter = 0.0
	world.flow.step(0.01)
	world.flow.k = 0.0
	car.linear_velocity = Vector3.ZERO
	# a Ramzan night in the Old City: string lights and star lanterns
	world.events.stop()
	GameState.day = 2
	GameState.time_of_day = 21.0
	var oc := DataDB.district("old_city")
	var oc_id: int = world.city.net.nearest(Vector3(float(oc.center[0]), 0, float(oc.center[1])) * world.city.S + Vector3(60, 0, 40), 300.0)
	var oc_nb: Array = world.city.net.neighbours(oc_id)
	var oc_dir := Vector3.FORWARD
	if not oc_nb.is_empty():
		oc_dir = (world.city.net.points[oc_nb[0]] - world.city.net.points[oc_id]).normalized()
	car.place(world.city.net.points[oc_id] + Vector3(0, 0.8, 0), oc_dir)
	world._ramzan_t = 0.0
	world._update_ramzan(1.0)
	await get_tree().physics_frame
	world.cam.snap()
	await _wait(1.5)
	await _shot("23_ramzan_night")
	GameState.day = 1
	world._ramzan_t = 0.0
	world._update_ramzan(1.0)
	# a battered taxi: scrapes, dents and a smoking bonnet, headlights on
	GameState.condition = 22.0
	world.cam.orbit_yaw = 2.3
	await _wait(1.5)
	await _shot("20_damaged_night")
	# the explorable city map, zoomed in a little, with a waypoint pin
	world.hud.open_map()
	world.hud.bigmap.zoom_by(1.6)
	world.hud.bigmap.pick_at(world.hud.bigmap.map.size * 0.5 + Vector2(120, -60))
	await _wait(0.4)
	await _shot("22_city_map")
	world.hud.bigmap.close()
	# the People page with everyone met, scrolled to show a few portraits
	for id in DataDB.story.get("characters", {}):
		GameState.set_flag("met:" + id)
	world._menu_people()
	await _wait(0.3)
	await _shot("24_people")
	world.menu._scroll.scroll_vertical = 1500
	await _wait(0.3)
	await _shot("25_people_more")
	world.menu.close()
	# the garage shop from the pause menu, previewing a part
	GameState.cash = 60000
	world._open_garage(false)
	await _wait(0.5)
	world.garage._select(world.garage.rows("performance")[0])
	await _wait(0.6)
	await _shot("26_garage")
	world.garage.show_tab("paint")
	world.garage._select(world.garage.rows("paint")[3])
	await _wait(0.6)
	await _shot("27_garage_paint")
	world.garage.close_screen()
	print("shots saved to ", ProjectSettings.globalize_path("user://shots"))
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://shots/%s.png" % name)
	print("shot ", name)
