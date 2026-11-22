extends Node3D
## The open world. Builds Hyderabad, puts Sameer's taxi on the road, and wires
## together the camera, HUD, traffic, passengers, races, service stops, story
## scenes, day and night, district soundscapes, damage and saving.

var city: CityBuilder
var car: Vehicle
var cam: ChaseCamera
var hud: HUD
var dialogue: DialogueUI
var menu: MenuPanel
var traffic: TrafficManager
var fares: FareManager
var races: RaceManager
var peds: PedestrianManager
var police: PoliceManager
var rush: RushMode
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var _cloud_drift := 0.0
var _hotspots_checked := false
var pads: Array[ServicePoint] = []
var _pad: ServicePoint = null
var _district_id := ""
var _route_timer := 0.0
var _waypoint = null          # Vector3 chosen from the pause menu
var _waypoint_name := ""
var _route_label := ""
var _route_color := Color("#7fd0ff")
var _gps_t := 0.0
var _hotspot_key := "-"
var gps: GpsLine
var skids: SkidMarks
var nitro_fx: NitroFX
var trails: LightTrails
var flow: FlowState
var ambient: AmbientLife
var weather: Weather
var life: StreetLife
var events: CityEvents
var ramzan: RamzanLights
var _ramzan_phase := "?"        # last Ramzan phase announced ("", "day", "iftar", "night")
var _ramzan_t := 0.0
var _base_peds := 0
var _event_remarked := false
var look: CarLook
var props: StreetProps
var hints: DriveHints
var _save_timer := 0.0
var _last_impact := 0.0
var _out_of_fuel := false
var _loading: CanvasLayer
var _load_step: Label
var _load_bar: ProgressBar
var ready_to_play := false
var _limit_t := 0.0

const HOURS_PER_SECOND := 1.0 / 60.0   # one game hour per real minute


func _ready() -> void:
	_show_loading()
	await get_tree().process_frame
	await get_tree().process_frame
	_build_environment()
	city = CityBuilder.new()
	city.name = "City"
	add_child(city)
	var t0 := Time.get_ticks_msec()
	city.progress.connect(_on_build_progress)
	await city.build({"scale": 2.0, "districts": [], "roads": [], "services": []} if DataDB.districts.is_empty() else _city_data(), float(Settings.preset.get("draw_distance", 300.0)), true)
	print("City built in %d ms: %d road points, %d services" % [Time.get_ticks_msec() - t0, city.net.points.size(), city.services.size()])
	_spawn_player()
	_spawn_services()
	cam = ChaseCamera.new()
	add_child(cam)
	cam.target = car
	cam.current = true
	cam.snap()
	hud = HUD.new()
	add_child(hud)
	hud.bind(car, city)
	dialogue = DialogueUI.new()
	add_child(dialogue)
	menu = MenuPanel.new()
	add_child(menu)
	menu.closed.connect(_on_menu_closed)
	if Settings.touch_ui():
		add_child(TouchControls.new())
	_load_step.text = "Calling the traffic"
	await get_tree().process_frame
	traffic = TrafficManager.new()
	add_child(traffic)
	TrafficCar.hazards = city.hazards
	traffic.setup(city.net, car, int(Settings.preset.get("traffic", 12)))
	peds = PedestrianManager.new()
	peds.name = "Pedestrians"
	add_child(peds)
	peds.setup(city, car, int(Settings.preset.get("pedestrians", 16)))
	peds.hit.connect(_on_ped_hit)
	TrafficCar.peds = peds
	_load_step.text = "Waking up the police"
	await get_tree().process_frame
	police = PoliceManager.new()
	police.name = "Police"
	add_child(police)
	police.setup(city, car)
	police.wanted_changed.connect(hud.set_wanted)
	police.busted.connect(_on_busted)
	police.officer_line.connect(hud.say)
	police.evaded.connect(_on_evaded)
	rush = RushMode.new()
	rush.name = "Rush"
	add_child(rush)
	rush.setup(car, traffic, peds)
	rush.changed.connect(hud.set_rush)
	rush.near_miss.connect(hud.rush_combo)
	fares = FareManager.new()
	add_child(fares)
	fares.setup(city, car)
	fares.fare_changed.connect(hud.set_fare)
	fares.passenger_line.connect(hud.say)
	fares.safety_event.connect(hud.safety_hit)
	fares.ride_summary.connect(hud.show_ride_summary)
	races = RaceManager.new()
	add_child(races)
	races.setup(city, car)
	races.challenge_offered.connect(_offer_challenge)
	races.race_started.connect(_on_race_started)
	races.race_updated.connect(hud.set_race)
	races.race_ended.connect(_on_race_ended)
	races.countdown.connect(hud.show_countdown)
	props = StreetProps.new()
	props.name = "StreetProps"
	add_child(props)
	props.setup(car, city.prop_spots)
	props.knocked.connect(_on_prop_knocked)
	_load_step.text = "Filling the streets"
	await get_tree().process_frame
	ambient = AmbientLife.new()
	ambient.name = "AmbientLife"
	add_child(ambient)
	ambient.setup(city, cam)
	skids = SkidMarks.new()
	skids.name = "SkidMarks"
	add_child(skids)
	skids.setup(car)
	nitro_fx = NitroFX.new()
	nitro_fx.name = "NitroFX"
	add_child(nitro_fx)
	nitro_fx.setup(car, cam)
	trails = LightTrails.new()
	trails.name = "LightTrails"
	add_child(trails)
	trails.setup(car, traffic, skids, cam)
	flow = FlowState.new()
	flow.name = "Flow"
	add_child(flow)
	flow.setup(car, rush)
	flow.changed.connect(hud.set_flow)
	_apply_dreamy_fx()
	look = CarLook.new()
	look.name = "CarLook"
	add_child(look)
	look.setup(car)
	life = StreetLife.new()
	life.name = "StreetLife"
	add_child(life)
	life.setup(city, car, hud)
	life.bumped.connect(func(kind, kmh, _at): fares.on_hazard(kind, kmh))
	life.commotion.connect(func(at): peds.alarm(at, 26.0))
	_load_step.text = "Hanging the lights"
	await get_tree().process_frame
	ramzan = RamzanLights.new()
	ramzan.name = "RamzanLights"
	add_child(ramzan)
	ramzan.build(city)
	events = CityEvents.new()
	events.name = "CityEvents"
	add_child(events)
	events.setup(city, car, traffic)
	TrafficCar.events = events
	events.started.connect(_on_event_started)
	events.ended.connect(_on_event_ended)
	events.line.connect(hud.say)
	events.offence.connect(func(reason, heat): police.add_heat(heat, reason))
	events.rude.connect(func(kmh, at): fares.on_hazard("crowd", kmh); peds.alarm(at, 20.0))
	events.blessed.connect(func(text): GameState.message.emit(text, "rep"))
	weather = Weather.new()
	weather.name = "Weather"
	add_child(weather)
	weather.setup(cam, car)
	weather.shower.connect(_on_shower)
	gps = GpsLine.new()
	gps.name = "GpsLine"
	add_child(gps)
	hints = DriveHints.new()
	hints.name = "Hints"
	add_child(hints)
	hints.setup(self)
	hints.hint.connect(hud.show_hint)
	Story.scene_requested.connect(dialogue.play)
	Story.mission_progress.connect(_on_mission_progress)
	Story.chapter_changed.connect(_on_chapter)
	car.crashed.connect(_on_crash)
	hud.bigmap.waypoint_set.connect(_on_map_waypoint)
	hud.bigmap.waypoint_cleared.connect(_on_map_waypoint_cleared)
	car.crashed.connect(police.on_player_crash)
	car.totalled.connect(_on_totalled)
	Audio.ambience_enabled = true
	SaveSystem.enabled = true
	# build every shader now, behind the loading screen, instead of freezing
	# the first time each kind of thing comes into view
	_load_step.text = "Warming up the paint"
	await ShaderWarmup.run(self, cam)
	_loading.queue_free()
	ready_to_play = true
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if not Settings.touch_ui() else Input.MOUSE_MODE_VISIBLE)
	if not GameState.has_flag("seen:new_game"):
		Story.fire("new_game")
	_update_district(true)


func _city_data() -> Dictionary:
	var f := FileAccess.get_file_as_string("res://data/city/hyderabad.json")
	return JSON.parse_string(f)


func _show_loading() -> void:
	_loading = CanvasLayer.new()
	_loading.layer = 90
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/backdrop.gdshader")
	mat.set_shader_parameter("sky_top", Color("#2a2448"))
	mat.set_shader_parameter("sky_low", Color("#e8916a"))
	bg.material = mat
	_loading.add_child(bg)
	var l := UIKit.label("Building Hyderabad…", 34, UIKit.PAPER)
	UIKit.place(l, Control.PRESET_CENTER, Vector2(-300, -20), Vector2(600, 50))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading.add_child(l)
	_load_step = UIKit.label("", 18, Color("#f6e7c3"))
	UIKit.place(_load_step, Control.PRESET_CENTER, Vector2(-300, 34), Vector2(600, 28))
	_load_step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading.add_child(_load_step)
	_load_bar = UIKit.bar(UIKit.SAFFRON, 420)
	UIKit.place(_load_bar, Control.PRESET_CENTER, Vector2(-210, 70), Vector2(420, 12))
	_loading.add_child(_load_bar)
	var tip := UIKit.label(_tip(), 18, Color("#f6e7c3"))
	UIKit.place(tip, Control.PRESET_CENTER_BOTTOM, Vector2(-450, -90), Vector2(900, 60))
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loading.add_child(tip)
	add_child(_loading)


func _on_build_progress(step: String, fraction: float) -> void:
	if _load_step:
		_load_step.text = step
	if _load_bar:
		_load_bar.value = fraction * 100.0


func _tip() -> String:
	var tips := [
		"Charminar was built in 1591, and the city grew around it.",
		"Irani chai and Osmania biscuits: the Old City's favourite breakfast.",
		"The Buddha statue in Hussain Sagar is carved from a single block of granite.",
		"At Golconda Fort, a clap at the gate can be heard at the very top.",
		"\"Nakko\" means no in Dakhni. \"Hau\" means yes.",
		"Stop on a glowing pad and press E to fuel up, eat or repair.",
		"Passengers who want a smooth ride tip more when you drive gently.",
		"Totalled the car? You'll wake up at the garage, the hospital or Imran's place.",
	]
	return tips[randi() % tips.size()]


# ------------------------------------------------------------------ environment

func _build_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.1
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color("#e7d6bd")
	env.fog_density = 0.0016
	env.fog_aerial_perspective = 0.4
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = bool(Settings.preset.get("shadows", true))
	sun.directional_shadow_max_distance = float(Settings.preset.get("shadow_dist", 120.0))
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.5
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 2.0
	# hard-edged filtering: the soft filters rotate their samples with per-pixel
	# noise that only TAA cleans up, and the Mobile renderer has no TAA, so it
	# showed as dotted grain on sunlit walls. The higher map resolution keeps
	# the hard edges clean instead.
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
	RenderingServer.directional_shadow_atlas_set_size(4096 if float(Settings.preset.get("shadow_dist", 120.0)) >= 150.0 else 2048, true)
	# no PCSS: its random samples speckle the walls with black grain when the
	# sun is low; the blur above keeps the edges soft instead
	sun.light_angular_distance = 0.0
	sun.light_energy = 1.2
	add_child(sun)
	_apply_time()


func _apply_time() -> void:
	var t := GameState.time_of_day
	var day := clampf(sin((t - 6.0) / 12.0 * PI), -1.0, 1.0)     # 1 at noon, <0 at night
	var dayf := clampf(day * 1.6 + 0.2, 0.0, 1.0)
	var golden := clampf(1.0 - absf(day) * 3.0, 0.0, 1.0) * (1.0 if t > 4.0 and t < 20.0 else 0.0)
	sun.rotation = Vector3(-maxf(0.08, absf(day)) * PI * 0.45 - 0.05, deg_to_rad(-35.0 + (t - 12.0) * 12.0), 0)
	sun.light_energy = lerpf(0.25, 1.25, dayf)
	sun.light_color = Color(1.0, 0.95, 0.88).lerp(Color(1.0, 0.62, 0.38), golden)
	if day < 0.0:
		sun.light_color = Color(0.55, 0.62, 0.9)
	var top := Color("#1e2350").lerp(Color("#4a86c6"), dayf).lerp(Color("#4a3a6a"), golden * 0.5)
	var horizon := Color("#4a4068").lerp(Color("#e9dcc6"), dayf).lerp(Color("#f08a4a"), golden * 0.7)
	var night := clampf(1.0 - dayf * 1.4, 0.0, 1.0)
	_cloud_drift += get_process_delta_time() * 0.004
	sky_mat.set_shader_parameter("top_color", top)
	sky_mat.set_shader_parameter("horizon_color", horizon)
	sky_mat.set_shader_parameter("ground_color", Color("#1d1a24").lerp(Color("#8a7d68"), dayf))
	sky_mat.set_shader_parameter("night", night)
	sky_mat.set_shader_parameter("drift", _cloud_drift)
	env.ambient_light_energy = lerpf(0.6, 1.0, dayf)
	env.fog_light_color = horizon
	RenderingServer.global_shader_parameter_set("night", night)
	if look:
		look.night = night
	if trails:
		trails.night = night


# ------------------------------------------------------------------ player and services

func _spawn_player() -> void:
	car = Vehicle.new()
	car.name = "PlayerTaxi"
	car.collision_layer = 2
	car.collision_mask = 1 | 2
	add_child(car)
	car.setup(GameState.current_vehicle, GameState.parts_for(GameState.current_vehicle), true)
	var home := city.nearest_service("home", Vector3.ZERO)
	# start on the road beside home, facing along it, not out on the pad
	var pos: Vector3 = home.get("road", home.get("pos", Vector3.ZERO))
	var facing: Vector3 = home.get("facing", Vector3.FORWARD)
	if GameState.position != Vector3.ZERO:
		pos = GameState.position
		var nid := city.net.nearest(pos, 200.0)
		if nid >= 0 and city.net.neighbours(nid).size() > 0:
			facing = (city.net.points[city.net.neighbours(nid)[0]] - city.net.points[nid])
			facing.y = 0
			facing = facing.normalized()
	car.place(pos + Vector3(0, 0.8, 0), facing)
	car.hazards = city.hazards
	car.hazard_hit.connect(_on_hazard)


func _spawn_services() -> void:
	for s in city.services:
		var sp := ServicePoint.new()
		add_child(sp)
		sp.setup(s)
		sp.entered_pad.connect(_on_pad_entered)
		sp.exited_pad.connect(_on_pad_exited)
		pads.append(sp)


# ------------------------------------------------------------------ loop

func _process(delta: float) -> void:
	if not ready_to_play:
		return
	if get_tree().paused:
		return
	# the flow state's dreamlike look, on the camera, the trails and the HUD
	if flow:
		cam.dream = flow.k
		trails.flow = flow.k
		hud.set_flow_meter(flow.meter, flow.active)
	# time and the driver's energy
	GameState.time_of_day += delta * HOURS_PER_SECOND
	if GameState.time_of_day >= 24.0:
		GameState.time_of_day -= 24.0
		GameState.day += 1
	# a chai or filter coffee keeps Sameer sharp for a while: tiredness creeps in at half speed
	var alert := GameState.alert_until > GameState.time_of_day and GameState.alert_until - GameState.time_of_day < 6.0
	GameState.energy = maxf(0.0, GameState.energy - delta * HOURS_PER_SECOND * (1.0 if alert else 2.0))
	_apply_time()
	weather.step(delta, delta * HOURS_PER_SECOND)
	weather.shade(sun, env, sky_mat)
	look.wet = weather.wet
	cam.set_haze(clampf((25.0 - GameState.energy) / 25.0, 0.0, 1.0))
	_save_timer += delta
	if _save_timer > 1.0:
		_save_timer = 0.0
		GameState.position = car.global_position
		_update_district(false)
		_low_resource_hints()
		_check_hotspots()
		_update_events()
		_update_ramzan(1.0)
		_update_area_music()
	_limit_t -= delta
	if _limit_t <= 0.0:
		_limit_t = 0.25
		var info := city.net.road_info(car.global_position)
		var lim := int(info.get("limit", 50))
		hud.set_limit(lim, car.speed_kmh > lim * 1.1 + 3.0)
		# dirt verges and kerbs: less grip, more drag, a rumble
		var off := not info.is_empty() and float(info.dist) > float(info.half_width) + 1.5 and car.global_position.y < 1.0
		car.surface_grip = (0.8 if off else 1.0) * Weather.grip_factor(weather.wet)
		car.surface_roll = 0.05 if off else 0.0
	_update_rush()
	_update_prompt()
	_update_route(delta)
	_update_markers()
	_check_lake()
	# race focus: keep the next checkpoint or the rival in frame
	var focus = races.current_target()
	cam.focus_point = focus
	cam.focus_weight = 1.0 if focus != null else 0.0


func _unhandled_input(e: InputEvent) -> void:
	if not ready_to_play or dialogue.visible or menu.visible:
		return
	if e.is_action_pressed("pause"):
		_open_pause()
	elif e.is_action_pressed("interact"):
		_interact()
	elif e.is_action_pressed("horn"):
		life.on_horn(car.global_position)
		events.on_horn(car.global_position)
		if GameState.has_addon("air_horn"):
			Audio.play_at("air_horn", car, 0.0)
			TrafficCar.horn_from = car
			TrafficCar.horn_until = Time.get_ticks_msec() + 3000
		else:
			Audio.play_at("horn", car, 0.0)
	elif e.is_action_pressed("reset_car"):
		_reset_to_road()
	elif e is InputEventMouseButton and e.pressed and not Settings.touch_ui():
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and ready_to_play:
		GameState.position = car.global_position


func _update_district(force: bool) -> void:
	var d := city.district_at(car.global_position)
	var id: String = d.get("id", "")
	if id == _district_id and not force:
		return
	_district_id = id
	if id == "":
		hud.show_banner("Outer Hyderabad")
		Audio.ambience("open_roads")
		return
	GameState.district = id
	var data: Dictionary = d.data
	var locked := not Story.district_unlocked(id)
	hud.show_banner(data.name + ("  ·  crew territory locked" if locked and data.get("crew") != null else ""))
	# the flavour line only on the first visit, so the screen stays calm
	if not GameState.has_flag("seen:" + id):
		GameState.set_flag("seen:" + id)
		GameState.message.emit(data.get("blurb", ""), "info")
	var amb: String = data.get("ambience", "")
	if GameState.time_of_day > 21.0 or GameState.time_of_day < 5.0:
		amb = "night" if amb in ["upscale", "tech"] else amb
	Audio.ambience(amb)


func _on_shower(started: bool) -> void:
	fares.raining = started
	fares.rain_pay = Weather.RAIN_PAY if started else 1.0
	if started and not GameState.has_flag("seen:first_rain"):
		# the first rain takes Sameer back to the night on Tank Bund
		GameState.set_flag("seen:first_rain")
		var line := "Rain again. Abba's last night on Tank Bund was just like this. Slow hands, Sameer."
		get_tree().create_timer(4.0).timeout.connect(func():
			hud.say("Sameer", line)
			Voice.speak(line, Voice.sameer()))
	if started:
		GameState.message.emit("Monsoon shower! Roads get slippery, so brake early. Fares pay 15% more in the rain.", "warn")
	else:
		GameState.message.emit("The rain has stopped. Roads stay slick for a while as they dry.", "info")


func _low_resource_hints() -> void:
	if GameState.fuel <= 0.0 and not _out_of_fuel:
		_out_of_fuel = true
		GameState.message.emit("Out of fuel! Press E to call a tow to the nearest pump (₹500).", "warn")
	elif GameState.fuel > 0.0:
		_out_of_fuel = false
	if GameState.fuel < 15.0 and GameState.fuel > 0.0 and randf() < 0.05:
		GameState.message.emit("Fuel is low. Find a fuel station.", "warn")
	if GameState.energy < 15.0 and randf() < 0.05:
		GameState.message.emit("Sameer is tired. Stop for chai or food.", "warn")


## Clipped a crate, a cone or a police barricade.
func _on_prop_knocked(kind: String, kmh: float, _at: Vector3) -> void:
	fares.on_hazard("prop", kmh)
	if kind == "barricade" and not races.active:
		police.add_heat(0.35, "Knocked over a police barricade")
	cam.shake(0.15)


## Each part of the city has its own street tune while you drive around:
## qawwali in the Old City, sitar by the lake, a brass band in Secunderabad.
## Races and story scenes bring their own music.
func _update_area_music() -> void:
	if races.active or Story.is_busy() or dialogue.visible or menu.visible:
		return
	var cue := music_for(car.global_position)
	var vol := -14.0 if fares.busy() else -11.0
	if cue in ["street_chase", "street_rush"]:
		vol = -8.0
	if cue != Audio.music_cue():
		Audio.music(cue, vol)


## The score for this moment: a police chase or rush mode take over, then
## the night raga after dark, the open-road tune past the districts, and
## otherwise the place's own street tune.
func music_for(p: Vector3) -> String:
	if police.level() > 0:
		return "street_chase"
	if rush.active:
		return "street_rush"
	# a procession or baraat close by brings its own band
	if events and events.music_near(p):
		return ""
	if not bool(Settings.data.get("drive_music", true)):
		return ""
	var d := city.district_at(p)
	var kind: String = d.get("data", {}).get("music", "")
	var night := GameState.time_of_day >= 21.0 or GameState.time_of_day < 5.0
	if night and kind != "electro":
		return "street_night"
	if kind == "":
		return "street_highway"
	return "street_" + kind


## City events wait while a race or a story scene has the player's attention,
## and the passenger remarks on one the first time the taxi comes close.
## Ramzan days: lights on at dusk, a message as each part of the day begins,
## busier footpaths in the lit districts at night.
func _update_ramzan(delta: float) -> void:
	_ramzan_t -= delta
	if _ramzan_t > 0.0:
		return
	_ramzan_t = 1.0
	var day := GameState.day
	var hour := GameState.time_of_day
	ramzan.update(day, hour)
	var phase := DataDB.ramzan_phase(day, hour)
	if phase == "" and DataDB.is_ramzan(day, hour) and hour >= 6.0:
		phase = "day"
	if phase != _ramzan_phase:
		if _ramzan_phase != "?" and phase != "":
			var msg := String(DataDB.ramzan.get("alert_" + phase, ""))
			if msg != "":
				GameState.message.emit(msg, "ramzan")
				if phase == "night":
					Audio.play("chime", -4.0, 0.9)
		_ramzan_phase = phase
	# the night bazaar draws a crowd
	if _base_peds == 0:
		_base_peds = peds.max_peds
	var lit: bool = phase == "night" and _district_id in Array(DataDB.ramzan.get("lights_districts", []))
	peds.max_peds = int(_base_peds * 1.5) if lit else _base_peds


func _update_events() -> void:
	events.paused = races.active or Story.is_busy()
	if not events.active():
		_event_remarked = false
		return
	if not _event_remarked and events.distance_to(car.global_position) < 150.0:
		_event_remarked = true
		fares.remark(String(events.ev.type))


func _on_event_started(info: Dictionary) -> void:
	GameState.message.emit("%s: %s" % [info.title, info.alert], "warn")
	Audio.play("chime", -8.0, 0.9)


func _on_event_ended(kind: String) -> void:
	var title: String = events.kinds().get(kind, {}).get("title", "The event")
	GameState.message.emit("%s has passed. The road is open again." % title, "info")


## Tell the player when a new hotspot opens up (rush hour, dinner time).
func _check_hotspots() -> void:
	var now := DataDB.hotspots_at(GameState.time_of_day)
	var key := ",".join(now.map(func(h): return String(h.label)))
	if key == _hotspot_key:
		return
	var before := _hotspot_key
	_hotspot_key = key
	if not _hotspots_checked:
		# hotspots already open when you start are on the map, not in a toast
		_hotspots_checked = true
		return
	for h in now:
		if not before.contains(String(h.label)):
			GameState.message.emit("Hotspot: %s. Fares ×%.2f there for now." % [h.label, float(h.pay)], "money")


func _update_prompt() -> void:
	var text := ""
	if _out_of_fuel:
		text = "E: call a tow (₹500)"
	elif _pad and absf(car.speed) < 3.0 and not races.active:
		text = "E: %s" % _pad.info.name
	elif _pad and not races.active:
		text = "Stop on the pad for %s" % _pad.info.name
	hud.set_prompt(text)
	# one clear next step, always the same place the GPS arrows lead
	var obj := ""
	var g := {} if races.active else _gps_target()
	if races.active:
		obj = races.info.rival.challenge
	else:
		obj = String(g.get("say", ""))
		if obj == "":
			var ms := Story.active_missions()
			if ms.size() > 0:
				obj = "%s: %s" % [ms[0].title, ms[0].hint]
			else:
				var ch := Story.chapter_info(GameState.chapter)
				obj = "Chapter %d · %s" % [GameState.chapter, ch.get("goal", "")]
	var oc: Color = g.get("color", Color.WHITE if races.active else Color("#7fd0ff"))
	hud.set_objective(obj, oc)


## Where the GPS should lead right now, most urgent first:
## {pos, color, label}, or empty when there is nowhere in particular to go.
func _gps_target() -> Dictionary:
	if fares.busy():
		return {"pos": fares.state.dest, "color": Color("#f2c230"), "label": fares.state.dest_name, "say": "Drop %s at %s" % [fares.state.name, fares.state.dest_name]}
	if _waypoint != null:
		return {"pos": _waypoint, "color": Color("#7fd0ff"), "label": _waypoint_name, "say": "Drive to %s" % _waypoint_name}
	if GameState.fuel < 20.0:
		var f := city.nearest_service("fuel", car.global_position)
		if not f.is_empty():
			return {"pos": f.pos, "color": Color("#ff8a70"), "label": f.name, "say": "Fuel is low: fill up at %s" % f.name}
	if GameState.energy < 20.0:
		var e := city.nearest_service("food", car.global_position)
		if not e.is_empty():
			return {"pos": e.pos, "color": Color("#f2c230"), "label": e.name, "say": "Sameer is tired: stop at %s" % e.name}
	# story missions: the named passenger waiting, or the stop to visit
	for m in Story.active_missions():
		if m.type == "escort":
			for h in fares.hails:
				if is_instance_valid(h) and h.get_meta("mission", "") == m.id:
					var who := String(h.get_meta("name", "Passenger"))
					return {"pos": h.global_position, "color": Color("#f2c230"), "label": who, "say": "%s: pick up %s" % [m.title, who]}
		elif m.type == "service":
			var sv := city.nearest_service(String(m.get("service", "")), car.global_position)
			if not sv.is_empty():
				return {"pos": sv.pos, "color": Color(ServicePoint.COLORS.get(sv.type, "#7fd0ff")), "label": sv.name, "say": "%s: %s" % [m.title, m.hint]}
	# otherwise, the nearest person waving for a taxi
	var hail := fares.nearest_hail(car.global_position)
	if hail and hail.global_position.distance_to(car.global_position) < 380.0:
		return {"pos": hail.global_position, "color": Color("#7fd0c8"), "label": "Passenger waving", "say": "Pick up the passenger waving by the road"}
	return {}


func _update_route(delta: float) -> void:
	_route_timer -= delta
	_gps_t -= delta
	if _route_timer <= 0.0:
		_route_timer = 1.5
		_route_label = ""
		var pts := PackedVector3Array()
		var col := Color("#7fd0ff")
		if races.active:
			var t = races.current_target()
			if t != null:
				pts = city.net.route(car.global_position, t)
				col = Color("#ffffff")
		else:
			if _waypoint != null and car.global_position.distance_to(_waypoint) < 25.0:
				GameState.message.emit("You've arrived: %s" % _waypoint_name, "info")
				Audio.play("chime")
				_waypoint = null
				hud.bigmap.map.pin = null
			var g := _gps_target()
			if not g.is_empty():
				pts = city.net.route(car.global_position, g.pos)
				pts.append(g.pos)
				col = g.color
				_route_label = g.label
		hud.minimap.route = pts
		hud.minimap.route_color = col
		_route_color = col
		gps.set_route(pts, col)
		hud.set_target(cam, pts[pts.size() - 1] if pts.size() > 0 else null, col, "" if races.active else _route_label)
		_gps_t = 0.0
	if _gps_t <= 0.0:
		_gps_t = 0.3
		if not bool(Settings.data.get("gps_line", true)):
			gps.clear()
			hud.set_guide("")
			hud.set_nav({}, "", _route_color)
			return
		var turn := gps.refresh(car.global_position)
		if not turn.is_empty() and float(turn.get("remaining", 0.0)) > 40.0 and GpsLine.points_back(gps.ahead, car.global_position, -car.global_transform.basis.z):
			turn = turn.duplicate()
			turn.dir = "uturn"
		hud.set_guide("" if races.active else HUD.guide_text(turn, _route_label))
		hud.set_nav({} if races.active else turn, _route_label, _route_color)


func _update_markers() -> void:
	var m := []
	for s in city.services:
		m.append({"pos": s.pos, "color": Color(ServicePoint.COLORS.get(s.type, "#ffffff")), "size": 4.0})
	for h in fares.hails:
		if is_instance_valid(h):
			m.append({"pos": h.global_position, "color": Color("#f2c230") if h.has_meta("mission") else Color("#7fd0c8"), "size": 4.5})
	if fares.busy():
		m.append({"pos": fares.state.dest, "color": Color("#f2c230"), "size": 7.0})
	for r in races.marker_positions():
		m.append({"pos": r.pos, "color": Color(r.color), "size": 7.0})
	var t = races.current_target()
	if t != null:
		m.append({"pos": t, "color": Color("#ffffff"), "size": 6.0})
	m.append_array(police.marker_positions())
	m.append_array(events.marker_positions())
	for hs in DataDB.hotspots_at(GameState.time_of_day):
		for d in city.districts:
			if d.id == hs.district:
				m.append({"pos": d.center, "color": Color("#ff9a3c"), "ring": minf(float(d.radius) * 0.6, 260.0)})
	hud.minimap.markers = m
	hud.set_police_progress(police.caught_progress(), police.lose_progress())


func _check_lake() -> void:
	# the cable bridge deck sits above the water, so only count it as a splash low down
	if city.in_lake(car.global_position) and car.global_position.y < 0.15 and not car.on_ground:
		Audio.play("whoosh")
		GameState.message.emit("Splash! The Badshah is a taxi, not a boat.", "warn")
		GameState.condition = maxf(5.0, GameState.condition - 5.0)
		_reset_to_road()


func _reset_to_road() -> void:
	var id := city.net.nearest(car.global_position, 400.0)
	if id >= 0 and city.in_lake(city.net.points[id]):
		# pick the nearest road point that is on dry land
		var best := -1
		var bd := INF
		for other in city.net.near_ids(car.global_position, 600.0):
			if not city.in_lake(city.net.points[other]):
				var d := city.net.points[other].distance_to(car.global_position)
				if d < bd:
					bd = d
					best = other
		id = best
	if id < 0:
		car.upright()
		return
	var p := city.net.points[id]
	var dir := Vector3.FORWARD
	var nbs := city.net.neighbours(id)
	if nbs.size() > 0:
		dir = city.net.points[nbs[0]] - p
		dir.y = 0
		dir = dir.normalized()
	car.place(p + Vector3(0, 0.8, 0), dir)
	cam.snap()


# ------------------------------------------------------------------ events

func _on_crash(strength: float, other: Node) -> void:
	_last_impact = strength
	if other and other.has_meta("life"):
		life.on_hit(other, car.speed_kmh)
	cam.shake(clampf(strength / 12.0, 0.1, 1.0))
	# louder, lower crunches for harder hits; glass and a scrape on the big ones
	if strength > 9.0:
		Audio.play_at("crash", car, clampf(-4.0 + strength * 0.25, -4.0, 3.0), randf_range(0.8, 1.05) - clampf(strength / 120.0, 0.0, 0.15))
		if strength > 16.0:
			Audio.play_at("glass", car, -6.0, randf_range(0.9, 1.15))
		if strength > 12.0 and randf() < 0.6:
			Audio.play_at("scrape", car, -8.0, randf_range(0.85, 1.1))
		if other is TrafficCar and randf() < 0.5:
			Audio.play_at("horn_auto" if other.kind == "auto" else "horn", other, -4.0, randf_range(0.9, 1.1))
	else:
		Audio.play_at("bump", car, -2.0, randf_range(0.9, 1.2))
	if other is TrafficCar and randf() < 0.4:
		var shout: String = ["Arre bhai! Dekh ke chala!", "Kya kar raha hai?!", "Oye, taxi wale!", "Brake nahi hai kya?", "Abba ka road hai kya?", "Insurance tera baap bharega?"][randi() % 6]
		var fem := randf() < 0.3
		hud.say("Lady driver" if fem else "Driver", shout)
		Voice.speak(shout, Voice.profile(fem, randi_range(22, 60), 1.15, randi()))


func _on_hazard(kind: String, kmh: float) -> void:
	fares.on_hazard(kind, kmh)
	match kind:
		"pothole":
			cam.shake(clampf(kmh / 70.0, 0.15, 0.8))
			Audio.play_at("pothole", car, -2.0 + clampf(kmh / 20.0, 0.0, 4.0), randf_range(0.85, 1.1))
		"breaker":
			cam.shake(clampf(kmh / 50.0, 0.2, 1.0))
			Audio.play_at("breaker", car, 0.0, randf_range(0.9, 1.05))
			if kmh > 50.0 and not fares.busy():
				hud.toast("Speed breaker! Slow down for them.", "warn")
		"puddle":
			Audio.play_at("splash", car, -2.0, randf_range(0.85, 1.15))
	Effects.burst(self, kind, car.global_position, car.linear_velocity)


## Story pickup runs and rival races switch on Rush mode.
func _update_rush() -> void:
	var racing := races.active and String(races.info.get("status", "")) == "racing"
	var story_run := fares.busy() and String(fares.state.get("mission", "")) != ""
	var want := racing or story_run
	if want and not rush.active:
		rush.start("Story run" if story_run else "Race")
		cam.fov_bonus = 6.0
	elif not want and rush.active:
		cam.fov_bonus = 0.0
		var b := RushMode.bonus(rush.stop())
		if int(b.cash) > 0:
			GameState.add_cash(int(b.cash), "Daring driving (best combo ×%d)" % rush.best_combo)
		if int(b.cred) > 0:
			GameState.add_reputation(int(b.cred), "Threaded the traffic")


func _on_ped_hit(info: Dictionary) -> void:
	GameState.stats["pedestrians_hit"] = int(GameState.stats.get("pedestrians_hit", 0)) + 1
	var severe: bool = info.get("severe", false)
	cam.shake(0.55 if severe else 0.2)
	if races.active:
		# races are cartoon chaos: a paint splat and a time penalty, no police
		if severe:
			hud.toast("SPLAT! %s got painted. They'll be fine." % info.label, "race")
			car.apply_central_impulse(-car.linear_velocity * car.mass * 0.12)
		return
	police.on_pedestrian_hit(info)
	fares.on_pedestrian(info)
	if severe:
		hud.toast("You hit a %s! They're dazed but OK. The police will want a word." % String(info.label).to_lower(), "warn")
		GameState.add_reputation(-1, "")


func _on_busted(fine: int) -> void:
	fares.cancel()
	hud.show_banner("PULLED OVER")
	GameState.message.emit("Inspector: \"Licence, RC, insurance… Challan of %s. Drive like a citizen, beta.\"" % UIKit.rupees(fine), "warn")


func _on_evaded(cred: int) -> void:
	hud.show_banner("LOST THEM!")
	GameState.message.emit("You slipped the police. +%d street cred." % cred, "race")


func _on_totalled() -> void:
	# Where you wake up depends on how it happened.
	var where := "garage"
	if races.active or police.chasing():
		where = "safehouse"
		if races.active:
			races.abandon()
		police.clear_heat()
	elif _last_impact > 16.0:
		where = "hospital"
	fares.cancel()
	var service: String = {"garage": "garage", "hospital": "hospital", "safehouse": "safehouse"}[where]
	var s := city.nearest_service(service, car.global_position)
	var cost: int = {"garage": 1500, "hospital": 2500, "safehouse": 1000}[where]
	if GameState.insurance:
		cost /= 2
	GameState.cash = maxi(0, GameState.cash - cost)
	GameState.money_changed.emit(GameState.cash)
	GameState.condition = 60.0
	GameState.fuel = maxf(GameState.fuel, 20.0)
	if where == "hospital":
		GameState.energy = 100.0
	GameState.time_of_day = fmod(GameState.time_of_day + 6.0, 24.0)
	if not s.is_empty():
		car.place(s.pos + Vector3(0, 0.8, 0), s.facing)
		cam.snap()
	Story.fire("totalled:" + where)
	GameState.message.emit("Totalled. You paid %s and lost six hours. Car at 60%%: repair it at home or a garage." % UIKit.rupees(cost), "warn")


func _on_chapter(ch: int) -> void:
	var info := Story.chapter_info(ch)
	GameState.message.emit("Chapter %d: %s" % [ch, info.get("title", "")], "mission")
	SaveSystem.autosave()


func _on_race_started(info: Dictionary) -> void:
	peds.race_mode = true
	fares.enabled = false
	fares.cancel()
	traffic.max_cars = int(Settings.preset.get("traffic", 12) * 0.5)
	hud.set_race(info)
	GameState.message.emit(info.rival.challenge, "race")


func _on_race_ended(won: bool, info: Dictionary) -> void:
	peds.race_mode = false
	fares.enabled = true
	traffic.max_cars = int(Settings.preset.get("traffic", 12))
	hud.set_race({})
	hud.show_banner("YOU WIN!" if won else "Race lost")
	if won and info.has("rival"):
		_show_memory(info.rival)


## Beating a rival unlocks a page of Abba's taxi logbook. Shown once the
## victory scene (if any) has played.
func _show_memory(rv: Dictionary) -> void:
	var page := String(rv.get("memory", ""))
	if page == "" or GameState.has_flag("memory:" + rv.id):
		return
	GameState.set_flag("memory:" + rv.id)
	await get_tree().create_timer(2.5).timeout
	while Story.is_busy() or dialogue.visible or menu.visible:
		await get_tree().create_timer(0.5).timeout
	Audio.music("memory")
	menu.open("Abba's logbook", "%s: \"%s\"\n\n%s" % [rv.name, rv.get("beaten_line", ""), page], [
		["Read the whole logbook", func(): _menu_logbook()],
		["Keep driving", func(): menu.close()],
	])


## Every logbook page unlocked so far, in the order Iqbal wrote them.
func _menu_logbook() -> void:
	var pages := []
	for r in DataDB.rivals:
		if GameState.has_flag("memory:" + r.id):
			pages.append(String(r.memory))
	var text := "Iqbal Khan's logbook. Beat rivals to find more pages (%d of %d).\n\n" % [pages.size(), DataDB.rivals.size()]
	text += "\n\n".join(pages) if not pages.is_empty() else "The pages are scattered across the city. Every rival knew a piece of him."
	menu.open("Abba's logbook", text, [["Close", func(): menu.close()]])


func _menu_people() -> void:
	var chars: Dictionary = DataDB.story.get("characters", {})
	var met := []
	for id in chars:
		if Story.has_met(id):
			met.append(id)
	var body := "%d of %d people in Sameer's story so far." % [met.size(), chars.size()]
	if met.is_empty():
		body += " Take fares and races to meet the city."
	menu.open("People you've met", body, [["Close", func(): menu.close()]])
	for id in met:
		menu.extra.add_child(_person_row(id, chars[id]))


func _person_row(id: String, ch: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var pic := Portrait.new()
	pic.custom_minimum_size = Vector2(120, 120)
	pic.show_character(id)
	row.add_child(pic)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	col.add_child(UIKit.label(String(ch.get("name", id)), 22, Color(ch.get("color", "#f2c230"))))
	col.add_child(UIKit.label(String(ch.get("role", "")), 16, UIKit.SAFFRON))
	var bio := UIKit.label(String(ch.get("bio", "")), 16, UIKit.PAPER)
	bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bio.custom_minimum_size.x = 440
	col.add_child(bio)
	return row


func _on_menu_closed() -> void:
	if not Settings.touch_ui() and not dialogue.visible:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


# ------------------------------------------------------------------ interactions

func _interact() -> void:
	if _out_of_fuel:
		var s := city.nearest_service("fuel", car.global_position)
		if not s.is_empty() and GameState.spend(500, "Tow to %s" % s.name):
			GameState.fuel = 10.0
			_out_of_fuel = false
			car.place(s.pos + Vector3(0, 0.8, 0), s.facing)
			cam.snap()
		return
	if _pad and absf(car.speed) < 3.0 and not races.active:
		_open_service(_pad.info)


func _offer_challenge(rv: Dictionary) -> void:
	var crew := {}
	for c in DataDB.crews:
		if c.id == rv.crew:
			crew = c
	var body := "\"%s\"\n\n%s\n\nThe beef: %s\n\n%s · %s\nChallenge: %s\nType: %s · Reward: %s" % [rv.get("intro_line", ""), rv.get("backstory", rv.bio), rv.get("beef", ""), crew.get("name", ""), crew.get("style", ""), rv.challenge, String(rv.type).replace("_", " ").capitalize(), UIKit.rupees(int(rv.reward))]
	if GameState.condition < 60.0:
		body += "\n\nYour car is at %d%%. Damage slows you down in a race." % int(GameState.condition)
	menu.open(rv.name, body, [
		["Race!", _accept_race],
		["Not now", _decline_race],
	])


func _open_service(s: Dictionary) -> void:
	match s.type:
		"fuel": _menu_fuel(s)
		"food": _menu_food(s)
		"garage": _menu_garage(s)
		"home": _menu_home(s)
		"hospital": _menu_hospital(s)
		"safehouse": _menu_safehouse(s)


func _menu_fuel(s: Dictionary) -> void:
	var per := int(_city_data().get("fuel_price_per_percent", 6))
	var need := int(ceil(100.0 - GameState.fuel))
	var full_cost := need * per
	menu.open(s.name, "Tank at %d%%. Petrol is %s per percent." % [int(GameState.fuel), UIKit.rupees(per)], [
		["Fill it up (%s)" % UIKit.rupees(full_cost), func(): _buy_fuel(need, per), need > 0],
		["Add 25%% (%s)" % UIKit.rupees(25 * per), func(): _buy_fuel(mini(25, need), per), need > 0],
		["Drive on", func(): menu.close()],
	])


func _buy_fuel(amount: int, per: int) -> void:
	if GameState.spend(amount * per, "Petrol"):
		GameState.fuel = minf(100.0, GameState.fuel + amount)
		Audio.play("fuel")
		Story.report("service:fuel")
		SaveSystem.autosave()
	menu.close()


func _menu_food(s: Dictionary) -> void:
	var data := _city_data()
	var dishes: Dictionary = data.get("dishes", {})
	var ids: Array = data.get("stop_menus", {}).get(s.food, []).duplicate()
	# Ramzan evenings: every stop has haleem and sheer khurma on the board
	if DataDB.is_ramzan(GameState.day, GameState.time_of_day) and (GameState.time_of_day >= 17.0 or GameState.time_of_day < 5.0):
		for extra in DataDB.ramzan.get("menu_extra", []):
			if not (extra in ids):
				ids.insert(0, String(extra))
	var opts := []
	for id in ids:
		var f: Dictionary = dishes.get(id, {})
		if f.is_empty():
			continue
		var extra := "  · keeps you sharp" if f.has("alert") else ""
		opts.append(["%s  %s  +%d energy%s" % [f.name, UIKit.rupees(int(f.price)), int(f.energy), extra], func(): _buy_food(id, f, false), GameState.cash >= int(f.price), f.get("icon", "")])
	if not ids.is_empty():
		var fav: Dictionary = dishes.get(ids[0], {})
		opts.append(["Parcel: %s for the next passenger (%s)" % [String(fav.name), UIKit.rupees(int(fav.price))], func(): _buy_food(ids[0], fav, true), GameState.treat == "" and GameState.cash >= int(fav.price), fav.get("icon", "")])
	opts.append(["Drive on", func(): menu.close()])
	menu.open(s.name, "Sameer leans out of the window. The waiter is already there with a notepad.\nEnergy %d%%." % int(GameState.energy), opts)


func _buy_food(id: String, f: Dictionary, treat: bool) -> void:
	if not GameState.spend(int(f.price), f.name):
		menu.close()
		return
	Audio.play("order")
	if treat:
		GameState.treat = id
		hud.show_order(String(f.get("icon", "")), "Parcel: %s, for your next passenger" % f.name)
	else:
		GameState.energy = minf(100.0, GameState.energy + float(f.energy))
		if f.has("alert"):
			GameState.alert_until = GameState.time_of_day + float(f.alert)
		hud.show_order(String(f.get("icon", "")), "\"%s\"" % f.get("line", f.name))
	Story.report("service:food")
	SaveSystem.autosave()
	menu.close()


func _repair_cost() -> int:
	var c := int(ceil((100.0 - GameState.condition) * 25.0))
	return c / 2 if GameState.insurance else c


func _menu_garage(s: Dictionary) -> void:
	var opts := []
	var rc := _repair_cost()
	opts.append(["Repair to 100%% (%s)" % UIKit.rupees(rc), func(): _garage_repair(rc), GameState.condition < 100.0])
	opts.append(["Upgrades", func(): _menu_upgrades(s)])
	opts.append(["Add-ons and extras", func(): _menu_addons(s)])
	opts.append(["Paint shop (%s)" % UIKit.rupees(int(DataDB.addons.get("paint_price", 3000))), func(): _menu_paint(s)])
	opts.append(["Livery and decals (%s)" % UIKit.rupees(int(DataDB.addons.get("livery_price", 2500))), func(): _menu_livery(s)])
	opts.append(["Buy or change car", func(): _menu_cars(s)])
	opts.append(["%s insurance (%s)" % ["Insured ✓" if GameState.insurance else "Buy", UIKit.rupees(5000)], func(): _buy_insurance(), not GameState.insurance])
	opts.append(["Drive on", func(): menu.close()])
	var line := "Ustad Rafiq wipes his hands. \"What did you do to her this time?\""
	if GameState.has_flag("garage_burnt") and s.name.begins_with("Ustad"):
		line = "The garage is a shell of burnt beams, but Rafiq still works by lantern light."
	menu.open(s.name, "%s\nCar condition: %d%%." % [line, int(GameState.condition)], opts)


func _menu_addons(s: Dictionary) -> void:
	var opts := []
	for a in DataDB.addons.get("addons", []):
		var have := GameState.has_addon(a.id)
		var label := "%s · %s" % [a.name, "fitted ✓" if have else UIKit.rupees(int(a.price))]
		opts.append([label + "\n" + String(a.desc), func(): _buy_addon(a, s), not have and GameState.cash >= int(a.price), String(a.id)])
	opts.append(["Back", func(): _menu_garage(s)])
	menu.open("Add-ons", "Rafiq's nephew bolts on extras while you wait. Each car keeps its own.", opts)


func _buy_addon(a: Dictionary, s: Dictionary) -> void:
	if GameState.spend(int(a.price), a.name):
		var vid := GameState.current_vehicle
		var c: Dictionary = GameState.cosmetics.get(vid, {}).duplicate(true)
		var extras: Array = c.get("extras", [])
		extras.append(a.id)
		c["extras"] = extras
		GameState.cosmetics[vid] = c
		Audio.play("knock")
		_rebuild_car()
		hud.show_order(String(a.id), "Fitted: %s" % a.name)
		SaveSystem.autosave()
	_menu_addons(s)


func _menu_paint(s: Dictionary) -> void:
	var price := int(DataDB.addons.get("paint_price", 3000))
	var cur := GameState.paint_for(GameState.current_vehicle)
	var opts := []
	for p in DataDB.addons.get("paints", []):
		opts.append(["%s%s" % [p.name, "  · current" if p.id == cur else ""], func(): _buy_paint(p, price, s), p.id != cur and GameState.cash >= price, "paint"])
	opts.append(["Back", func(): _menu_garage(s)])
	menu.open("Paint shop", "Fresh gouache-bright paint, dried under the shed fans in an hour.", opts)


func _menu_livery(s: Dictionary) -> void:
	var price := int(DataDB.addons.get("livery_price", 2500))
	var cur := GameState.livery_for(GameState.current_vehicle)
	var opts := []
	for l in DataDB.addons.get("liveries", []):
		var label := "%s%s\n%s" % [l.name, "  · current" if l.id == cur else "", l.desc]
		opts.append([label, func(): _buy_livery(l, price, s), l.id != cur and (GameState.cash >= price or l.id == "none"), "paint"])
	opts.append(["Back", func(): _menu_garage(s)])
	menu.open("Livery and decals", "Rafiq's cousin paints signboards on Pathergatti. Give him an hour and a theme.", opts)


func _buy_livery(l: Dictionary, price: int, s: Dictionary) -> void:
	var cost := 0 if l.id == "none" else price
	if cost == 0 or GameState.spend(cost, "Livery: %s" % l.name):
		var vid := GameState.current_vehicle
		var c: Dictionary = GameState.cosmetics.get(vid, {}).duplicate(true)
		c["livery"] = l.id
		GameState.cosmetics[vid] = c
		Audio.play("knock")
		_rebuild_car()
		hud.show_order("paint", "New look: %s" % l.name)
		SaveSystem.autosave()
	_menu_livery(s)


func _buy_paint(p: Dictionary, price: int, s: Dictionary) -> void:
	if GameState.spend(price, "Paint: %s" % p.name):
		var vid := GameState.current_vehicle
		var c: Dictionary = GameState.cosmetics.get(vid, {}).duplicate(true)
		c["paint"] = p.id
		GameState.cosmetics[vid] = c
		_rebuild_car()
		SaveSystem.autosave()
	_menu_paint(s)


func _garage_repair(cost: int) -> void:
	if GameState.spend(cost, "Repairs"):
		GameState.condition = 100.0
		Story.report("service:garage")
		SaveSystem.autosave()
	menu.close()


func _buy_insurance() -> void:
	if GameState.spend(5000, "Insurance"):
		GameState.insurance = true
	menu.close()


func _menu_upgrades(s: Dictionary) -> void:
	var opts := []
	var parts := GameState.parts_for(GameState.current_vehicle)
	var wins := GameState.rivals_beaten.size()
	for seg in DataDB.upgrades:
		if seg.begins_with("_"):
			continue
		var list: Array = DataDB.upgrades[seg]
		var cur_id: String = parts.get(seg, list[0].id)
		var cur_i := 0
		for i in list.size():
			if list[i].id == cur_id:
				cur_i = i
		if cur_i + 1 >= list.size():
			opts.append(["%s: %s (best)" % [seg.capitalize(), list[cur_i].name], func(): pass, false])
			continue
		var nxt: Dictionary = list[cur_i + 1]
		var need := (cur_i + 1 - 1) * 3
		var ok := wins >= need
		var label := "%s: %s → %s (%s)" % [seg.capitalize(), list[cur_i].name, nxt.name, UIKit.rupees(int(nxt.price))]
		if not ok:
			label += "  · win %d races to unlock" % need
		opts.append([label, func(): _buy_part(seg, nxt, s), ok])
	opts.append(["Back", func(): _menu_garage(s)])
	menu.open("Upgrades", "Performance parts come from racing: each tier unlocks as you beat more rivals.", opts)


func _buy_part(seg: String, part: Dictionary, s: Dictionary) -> void:
	if GameState.spend(int(part.price), part.name):
		var parts := GameState.parts_for(GameState.current_vehicle).duplicate()
		parts[seg] = part.id
		GameState.installed_parts[GameState.current_vehicle] = parts
		_rebuild_car()
		GameState.message.emit("Installed %s" % part.name, "info")
	_menu_upgrades(s)


func _menu_cars(s: Dictionary) -> void:
	var opts := []
	for id in DataDB.vehicles:
		var v: Dictionary = DataDB.vehicles[id]
		if int(v.price) < 0:
			continue
		if id in GameState.owned_vehicles:
			opts.append(["Drive %s (%s)%s" % [v.name, v.class, "  · current" if id == GameState.current_vehicle else ""], func(): _switch_car(id), id != GameState.current_vehicle])
		else:
			opts.append(["Buy %s, %s (%s)" % [v.name, v.class, UIKit.rupees(int(v.price))], func(): _buy_car(id, int(v.price))])
	opts.append(["Back", func(): _menu_garage(s)])
	menu.open("Cars", "Every car keeps its own upgrades.", opts)


func _buy_car(id: String, price: int) -> void:
	if GameState.spend(price, DataDB.vehicles[id].name):
		GameState.owned_vehicles.append(id)
		_switch_car(id)
	else:
		menu.close()


func _switch_car(id: String) -> void:
	GameState.current_vehicle = id
	_rebuild_car()
	menu.close()


func _rebuild_car() -> void:
	var xf := car.global_transform
	car.setup(GameState.current_vehicle, GameState.parts_for(GameState.current_vehicle), true)
	if nitro_fx:
		nitro_fx.setup(car, cam)
	car.global_transform = xf


func _menu_home(_s: Dictionary) -> void:
	var opts := [
		["Rest and fix the car yourself (free, 8 hours)", func(): _home_rest()],
		["Save game", func(): _menu_save()],
		["Drive on", func(): menu.close()],
	]
	var line := "Ayesha is studying at the kitchen table. \"Eat something, bhaiya.\""
	menu.open("Home", "%s\nCar %d%% · Energy %d%%" % [line, int(GameState.condition), int(GameState.energy)], opts)


func _home_rest() -> void:
	GameState.energy = 100.0
	GameState.condition = 100.0
	GameState.time_of_day += 8.0
	if GameState.time_of_day >= 24.0:
		GameState.time_of_day -= 24.0
		GameState.day += 1
	GameState.message.emit("Rested. Car fixed in the lane with Imran's help.", "info")
	Story.report("service:home")
	SaveSystem.autosave()
	menu.close()


func _menu_hospital(_s: Dictionary) -> void:
	menu.open("Hospital", "A tired doctor checks Sameer over.", [
		["Check-up and rest (%s)" % UIKit.rupees(500), func(): _hospital_rest()],
		["Drive on", func(): menu.close()],
	])


func _hospital_rest() -> void:
	if GameState.spend(500, "Check-up"):
		GameState.energy = 100.0
	menu.close()


func _menu_safehouse(_s: Dictionary) -> void:
	menu.open("Imran's place", "Imran is on the roof flying kites. \"Lie low as long as you like.\"", [
		["Lie low (clears heat, 4 hours)", func(): _safehouse_rest()],
		["Save game", func(): _menu_save()],
		["Drive on", func(): menu.close()],
	])


func _safehouse_rest() -> void:
	GameState.police_heat = {}
	police.clear_heat()
	GameState.energy = minf(100.0, GameState.energy + 40.0)
	GameState.time_of_day = fmod(GameState.time_of_day + 4.0, 24.0)
	menu.close()


# ------------------------------------------------------------------ pause, save, settings

func _open_pause() -> void:
	menu.open("Paused", "%s · %s · Chapter %d" % [UIKit.rupees(GameState.cash), GameState.rank(), GameState.chapter], [
		["Resume", func(): menu.close()],
		["City map: explore and set a waypoint", _menu_map],
		["Challenges and GPS", func(): _menu_gps()],
		["Abba's logbook", func(): _menu_logbook()],
		["People you've met", func(): _menu_people()],
		["Save game", func(): _menu_save()],
		["Settings", func(): _menu_settings()],
		["Controls", func(): _menu_controls()],
		["Abandon race", _abandon_race, races.active],
		["Quit to main menu", func(): _quit_to_menu()],
	])


func _menu_map() -> void:
	menu.close()
	hud.open_map()


func _menu_gps() -> void:
	var opts := []
	for hs in DataDB.hotspots_at(GameState.time_of_day):
		for d in city.districts:
			if d.id == hs.district:
				var c: Vector3 = d.center
				var lbl: String = hs.label
				opts.append(["Hotspot: %s (fares ×%.2f)" % [lbl, float(hs.pay)], func(): _set_waypoint(c, lbl)])
	for rv in Story.available_rivals():
		var p: Vector3 = races.markers[rv.id].global_position if races.markers.has(rv.id) else Vector3.ZERO
		opts.append(["Race: %s – %s" % [rv.name, rv.challenge], func(): _set_waypoint(p, rv.name), races.markers.has(rv.id)])
	for t in ["fuel", "food", "garage", "home", "hospital", "safehouse"]:
		var s := city.nearest_service(t, car.global_position)
		if not s.is_empty():
			opts.append(["Nearest %s: %s" % [t, s.name], func(): _set_waypoint(s.pos, s.name)])
	for d in city.districts:
		opts.append(["Drive to %s" % d.name, func(): _set_waypoint(d.center, d.name)])
	opts.append(["Clear GPS", _clear_gps])
	menu.open("Challenges and GPS", "Pick a place and the minimap will show the way.", opts)


func _set_waypoint(p: Vector3, label: String) -> void:
	_waypoint = p
	_waypoint_name = label
	hud.bigmap.map.pin = p
	_route_timer = 0.0
	menu.close()


func _menu_save() -> void:
	var opts := []
	for slot in range(1, SaveSystem.SLOTS + 1):
		var info := SaveSystem.summary(slot)
		var label := "Slot %d: %s" % [slot, "empty" if info.is_empty() else info.get("text", "saved")]
		opts.append([label, func(): _save_to(slot)])
	opts.append(["Back", func(): menu.close()])
	menu.open("Save game", "The game also autosaves every few minutes and at every stop.", opts)


func _save_to(slot: int) -> void:
	GameState.position = car.global_position
	if SaveSystem.save(slot):
		GameState.message.emit("Saved to slot %d" % slot, "info")
	menu.close()


func _menu_settings() -> void:
	var d := Settings.data
	menu.open("Settings", "Quality changes apply when you next enter the city.", [
		["Quality: %s" % d.quality, func(): _cycle_setting("quality", ["auto", "low", "medium", "high"])],
		["Music volume: %d%%" % int(d.music_volume * 100), func(): _step_setting("music_volume")],
		["Effects volume: %d%%" % int(d.sfx_volume * 100), func(): _step_setting("sfx_volume")],
		["Mouse sensitivity: %.2f" % d.mouse_sensitivity, func(): _step_setting("mouse_sensitivity", 0.05, 0.05, 1.0)],
		["Invert camera: %s" % ("on" if d.invert_y else "off"), func(): _toggle_setting("invert_y")],
		["Steering assist: %s" % ("on" if d.steering_assist else "off"), func(): _toggle_setting("steering_assist")],
		["Spoken story lines: %s" % ("on" if d.get("voice", true) else "off"), func(): _toggle_setting("voice")],
		["Road GPS arrows: %s" % ("on" if d.get("gps_line", true) else "off"), func(): _toggle_setting("gps_line")],
		["Driving tips: %s" % ("on" if d.get("hints", true) else "off"), func(): _toggle_setting("hints")],
		["Street music while driving: %s" % ("on" if d.get("drive_music", true) else "off"), func(): _toggle_setting("drive_music")],
		["Light trails, speed streaks and flow: %s" % ("on" if d.get("dreamy_fx", true) else "off"), func(): _toggle_setting("dreamy_fx")],
		["Show FPS: %s" % ("on" if d.show_fps else "off"), func(): _toggle_setting("show_fps")],
		["Back", func(): _open_pause()],
	])


func _cycle_setting(key: String, values: Array) -> void:
	var i := values.find(Settings.data[key])
	Settings.set_value(key, values[(i + 1) % values.size()])
	_menu_settings()


func _step_setting(key: String, step := 0.1, lo := 0.0, hi := 1.0) -> void:
	var v := float(Settings.data[key]) + step
	if v > hi + 0.001:
		v = lo
	Settings.set_value(key, snappedf(v, 0.01))
	_menu_settings()


func _toggle_setting(key: String) -> void:
	Settings.set_value(key, not bool(Settings.data.get(key, true)))
	_apply_dreamy_fx()
	_menu_settings()


## Light trails, speed streaks and the flow state follow one setting.
func _apply_dreamy_fx() -> void:
	var on := bool(Settings.data.get("dreamy_fx", true))
	if trails:
		trails.enabled = on
	if flow:
		flow.enabled = on
	if cam:
		cam.streaks = on


func _menu_controls() -> void:
	menu.open("Controls", "Drive: W A S D or arrows · Handbrake: Space · Nitro: Shift\nLook around: mouse · View: C · Look back: Q\nInteract / stop at pads: E · Horn: H · Map: M · Reset car: R · Pause: Esc\n\nGamepad: triggers drive, left stick steers, right stick looks, A handbrake, B nitro, X interact.\nPhone: buttons on screen; drag the right half to look around.", [
		["Back", func(): _open_pause()],
	])


func _quit_to_menu() -> void:
	GameState.position = car.global_position
	SaveSystem.autosave()
	SaveSystem.enabled = false
	Audio.ambience_enabled = false
	Audio.ambience("")
	menu.close()
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	SceneRouter.go("menu")


func _accept_race() -> void:
	menu.close()
	races.accept_challenge()


func _decline_race() -> void:
	menu.close()
	races.decline_challenge()


func _abandon_race() -> void:
	races.abandon()
	menu.close()


func _clear_gps() -> void:
	_waypoint = null
	_route_timer = 0.0
	hud.bigmap.map.pin = null
	menu.close()


## A waypoint dropped on the city map: the GPS leads there until you arrive.
func _on_map_waypoint(p: Vector3, label: String) -> void:
	_waypoint = p
	_waypoint_name = label
	_route_timer = 0.0
	GameState.message.emit("Waypoint set: the GPS will take you to %s." % label, "info")


func _on_map_waypoint_cleared() -> void:
	_waypoint = null
	_route_timer = 0.0
	GameState.message.emit("Waypoint cleared.", "info")


func _on_mission_progress(_id: String, done: int, total: int) -> void:
	if total > 1:
		GameState.message.emit("Progress %d/%d" % [done, total], "mission")


func _on_pad_entered(p: ServicePoint) -> void:
	_pad = p


func _on_pad_exited(p: ServicePoint) -> void:
	if _pad == p:
		_pad = null
