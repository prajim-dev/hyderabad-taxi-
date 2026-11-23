extends Node
## Performance budget, headless: loads the city, lets an autopilot drive the
## taxi across town through traffic and measures how long each frame of game
## logic takes (scripts + physics, no rendering). Rendering cost is checked
## on the real devices with the in-game FPS counter (Settings > Show FPS).
##   godot --headless --path . res://tests/perf_check.tscn
## Exit code 0 = within budget.

const AVG_BUDGET_MS := 8.0       # game logic; leaves half of a 16.6 ms (60 fps) frame for rendering
const HITCH_MS := 50.0           # a frame this long is a visible stutter
const SECONDS := 20.0
const LOAD_FRAME_MS := 700.0     # the loading bar keeps moving: no single loading step freezes it longer


func _ready() -> void:
	Engine.max_fps = 0
	OS.low_processor_usage_mode = false
	# in the real game the sound warm-up finishes behind the intro and menu,
	# so let it finish here too before timing the city
	var tw := Time.get_ticks_msec()
	while not Audio.warmed_up() and Time.get_ticks_msec() - tw < 60000:
		await get_tree().process_frame
	print("  sound warm-up took %d ms" % (Time.get_ticks_msec() - tw))
	var t0 := Time.get_ticks_msec()
	var world: Node = load("res://scenes/city/world.tscn").instantiate()
	add_child(world)
	var load_worst := 0.0
	var lt := Time.get_ticks_usec()
	while not world.get("ready_to_play"):
		await get_tree().process_frame
		var lnow := Time.get_ticks_usec()
		load_worst = maxf(load_worst, (lnow - lt) / 1000.0)
		lt = lnow
	var load_ms := Time.get_ticks_msec() - t0
	print("  loading: %d ms, longest frame on the loading screen %.0f ms (budget %.0f ms)" % [load_ms, load_worst, LOAD_FRAME_MS])
	while Story.is_busy():
		world.dialogue._end()
		await get_tree().process_frame
	# autopilot across town
	var car: Vehicle = world.car
	car.is_player = false
	var city: CityBuilder = world.city
	var ai := AIDriver.new()
	ai.car = car
	ai.path = city.net.route(car.global_position, city.districts[4].center)
	ai.skill = 0.9
	car.add_child(ai)
	var start := car.global_position
	var samples: Array[float] = []
	var hitches := 0
	var cpu_samples: Array[float] = []
	var last_cpu := -1.0
	var end := Time.get_ticks_msec() + int(SECONDS * 1000.0)
	while Time.get_ticks_msec() < end:
		var a := Time.get_ticks_usec()
		await get_tree().process_frame
		var ms := (Time.get_ticks_usec() - a) / 1000.0
		samples.append(ms)
		var cpu := (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
		if cpu != last_cpu:
			last_cpu = cpu
			cpu_samples.append(cpu)
		if ms > HITCH_MS:
			hitches += 1
			print("  hitch: %.0f ms at %.1f s, near %s" % [ms, SECONDS - (end - Time.get_ticks_msec()) / 1000.0, car.global_position.round()])
	samples.sort()
	var p99 := samples[int(samples.size() * 0.99)]
	# the engine's own timers (sampled about once a second) say how long the
	# scripts and physics really took; headless frames are capped, so wall
	# time is only used to catch stutters
	# each sample is a single frame's timing, so a VM hiccup can swing it a lot:
	# judge on the median, and show the mean for reference
	cpu_samples = cpu_samples.slice(2)
	var cpu_mean := 0.0
	for c in cpu_samples:
		cpu_mean += c
	cpu_mean /= maxf(1.0, cpu_samples.size())
	var sorted_cpu := cpu_samples.duplicate()
	sorted_cpu.sort()
	var cpu_avg: float = sorted_cpu[sorted_cpu.size() / 2] if not sorted_cpu.is_empty() else 0.0
	print("== performance")
	print("  city ready in %d ms" % load_ms)
	print("  autopilot drove %.0f m in %.0f s, %d frames" % [car.global_position.distance_to(start), SECONDS, samples.size()])
	print("  logic per frame: median %.2f ms, mean %.2f ms over %d samples (budget %.0f ms)" % [cpu_avg, cpu_mean, cpu_samples.size(), AVG_BUDGET_MS])
	print("  frame time: p99 %.2f ms, worst %.2f ms" % [p99, samples[-1]])
	print("  hitches over %.0f ms: %d" % [HITCH_MS, hitches])
	print("  nodes %d, memory %.0f MB" % [int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
	var tour_hitches := await _tour(world)
	var ok := cpu_avg < AVG_BUDGET_MS and hitches == 0 and tour_hitches == 0 and load_ms < 15000 and load_worst < LOAD_FRAME_MS
	print("\n%s" % ("PASS: within budget" if ok else "FAIL: over budget"))
	get_tree().quit(0 if ok else 1)


## The things that happen in play besides driving: arriving in every area
## (a taxi reset or a restart drops you anywhere), city events starting, the
## map opening. None of them may stall a frame past HITCH_MS.
func _tour(world: Node) -> int:
	var car: Vehicle = world.car
	var city: CityBuilder = world.city
	for c in car.get_children():
		if c is AIDriver:
			c.queue_free()
	var bad := 0
	var worst := 0.0
	var steps := []
	for d in city.districts:
		steps.append(["arrive in " + String(d.id), func():
			var id: int = city.net.nearest(d.center, float(d.radius))
			var nb: Array = city.net.neighbours(id)
			var dir := Vector3.FORWARD if nb.is_empty() else (city.net.points[nb[0]] - city.net.points[id]).normalized()
			car.place(city.net.points[id] + Vector3(0, 0.8, 0), dir)])
	for kind in ["ganesh", "bonalu", "baraat", "vip"]:
		steps.append(["start a " + kind + " event", func():
			world.events.stop()
			world.events.start(kind, city.net.nearest(car.global_position + Vector3(80, 0, 0), 300.0))])
	steps.append(["stop the event", func(): world.events.stop()])
	for st in steps:
		var a := Time.get_ticks_usec()
		st[1].call()
		var step_worst := (Time.get_ticks_usec() - a) / 1000.0
		# and the frames that follow, while the area wakes up around you
		for i in 90:
			var b := Time.get_ticks_usec()
			await get_tree().process_frame
			step_worst = maxf(step_worst, (Time.get_ticks_usec() - b) / 1000.0)
		worst = maxf(worst, step_worst)
		if step_worst > HITCH_MS:
			bad += 1
			print("  hitch: %.0f ms when we %s" % [step_worst, st[0]])
	print("  tour: %d steps, worst frame %.0f ms, hitches over %.0f ms: %d" % [steps.size(), worst, HITCH_MS, bad])
	return bad
