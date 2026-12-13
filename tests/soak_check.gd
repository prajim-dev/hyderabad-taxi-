extends Node
## Long-drive soak test, headless: an autopilot drives the taxi from one area
## to the next for many minutes of game time (the PC freeze came after about
## ten minutes of driving). It fails if any frame stalls, if the game stops
## advancing, or if objects, nodes or memory keep growing.
##   godot --headless --path . res://tests/soak_check.tscn [-- --minutes=12]
## Exit code 0 = pass.

const STALL_MS := 2000.0        # one frame this long is a freeze
const SAMPLE_S := 30.0          # game seconds between monitor samples

var minutes := 12.0
var time_scale := 3.0          # game seconds per real second
var start_hour := -1.0
var condition := -1.0
var _watch_frame := 0
var _watch_stop := false
var _watch: Thread


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--minutes="):
			minutes = float(a.substr(10))
		elif a.begins_with("--scale="):
			time_scale = float(a.substr(8))
		elif a.begins_with("--hour="):
			start_hour = float(a.substr(7))
		elif a.begins_with("--condition="):
			condition = float(a.substr(12))
	Engine.max_fps = 0
	Engine.max_physics_steps_per_frame = 16
	OS.low_processor_usage_mode = false
	# a watchdog on its own thread: if the main thread stops finishing frames
	# for 60 s, say where it was and quit, instead of hanging CI
	_watch = Thread.new()
	_watch.start(_watchdog)
	var tw := Time.get_ticks_msec()
	while not Audio.warmed_up() and Time.get_ticks_msec() - tw < 90000:
		await get_tree().process_frame
	var world: Node = load("res://scenes/city/world.tscn").instantiate()
	add_child(world)
	while not world.get("ready_to_play"):
		await get_tree().process_frame
	while Story.is_busy():
		world.dialogue._end()
		await get_tree().process_frame
	var car: Vehicle = world.car
	car.is_player = false
	if start_hour >= 0.0:
		GameState.time_of_day = start_hour
	if condition >= 0.0:
		GameState.condition = condition
	var city: CityBuilder = world.city
	Engine.time_scale = time_scale
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ai: AIDriver = null
	var game_t := 0.0
	var next_sample := 0.0
	var samples := []
	var worst := 0.0
	var stalls := 0
	var stuck_t := 0.0
	var last_pos := car.global_position
	var driven := 0.0
	var legs := 0
	var dest := 0
	while game_t < minutes * 60.0:
		if ai == null or ai.finished or stuck_t > 25.0:
			if ai:
				ai.queue_free()
			dest = rng.randi_range(0, city.districts.size() - 1)
			if stuck_t > 25.0:
				# wedged: put the taxi back on a road, as the reset key does
				var id: int = city.net.nearest(car.global_position, 400.0)
				var nb: Array = city.net.neighbours(id)
				var dir := Vector3.FORWARD if nb.is_empty() else (city.net.points[nb[0]] - city.net.points[id]).normalized()
				car.place(city.net.points[id] + Vector3(0, 0.8, 0), dir)
			ai = AIDriver.new()
			ai.car = car
			ai.path = city.net.route(car.global_position, city.districts[dest].center)
			ai.skill = 0.9
			car.add_child(ai)
			stuck_t = 0.0
			legs += 1
		var a := Time.get_ticks_usec()
		await get_tree().physics_frame
		var ms := (Time.get_ticks_usec() - a) / 1000.0
		worst = maxf(worst, ms)
		if ms > STALL_MS:
			stalls += 1
			print("  STALL: %.0f ms at %.0f s near %s" % [ms, game_t, car.global_position.round()])
		var dt := get_physics_process_delta_time() * Engine.time_scale
		game_t += dt
		var moved := car.global_position.distance_to(last_pos)
		driven += moved
		last_pos = car.global_position
		stuck_t = stuck_t + dt if moved < 0.02 else 0.0
		if game_t >= next_sample:
			next_sample += SAMPLE_S
			var s := {
				"t": game_t,
				"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
				"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
				"orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
				"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
				"mem": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
				"vmem": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
				"bodies": Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
			}
			samples.append(s)
			print("  %4.0f s  %6.0f m driven  objects %6d  nodes %5d  orphans %4d  resources %5d  mem %6.1f MB  vmem %6.1f MB  active bodies %4d  worst frame %.0f ms" % [
				s.t, driven, s.objects, s.nodes, s.orphans, s.resources, s.mem, s.vmem, s.bodies, worst])
	Engine.time_scale = 1.0
	_watch_stop = true
	_watch.wait_to_finish()
	# growth: compare the second sample (city settled) with the last
	var ok := stalls == 0 and driven > minutes * 60.0 * 3.0
	if samples.size() >= 3:
		var a0: Dictionary = samples[1]
		var a1: Dictionary = samples[-1]
		for k in ["objects", "nodes", "orphans", "resources"]:
			var grow := float(a1[k]) - float(a0[k])
			var limit := maxf(400.0, float(a0[k]) * 0.10)
			if grow > limit:
				ok = false
				print("  FAIL: %s grew by %.0f (from %.0f to %.0f)" % [k, grow, a0[k], a1[k]])
		if float(a1.mem) - float(a0.mem) > 64.0:
			ok = false
			print("  FAIL: memory grew by %.0f MB" % (float(a1.mem) - float(a0.mem)))
	print("== soak: %.0f game min, %d legs, %.1f km, worst frame %.0f ms, stalls %d" % [minutes, legs, driven / 1000.0, worst, stalls])
	print("\n%s" % ("PASS: soak" if ok else "FAIL: soak"))
	get_tree().quit(0 if ok else 1)


func _process(_delta: float) -> void:
	_watch_frame += 1


func _watchdog() -> void:
	var last := -1
	var since := Time.get_ticks_msec()
	while not _watch_stop:
		OS.delay_msec(500)
		if _watch_frame != last:
			last = _watch_frame
			since = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - since > 60000:
			print("  FREEZE: the main thread has not finished a frame for 60 s (frame %d)" % last)
			print("FAIL: soak (freeze)")
			OS.kill(OS.get_process_id())
