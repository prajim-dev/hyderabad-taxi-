class_name Weather
extends Node3D
## Monsoon showers. Now and then the sky greys over and rain sweeps in: the
## light drops, fog thickens, roads darken and turn glossy, the taxi loses some
## grip and throws spray, and big storms bring lightning and thunder. Roads stay
## wet for a while after the rain stops, then dry out. Passengers pay a little
## more in the rain, like real surge pricing.

signal shower(started: bool)

const GRIP_WET := 0.8        # grip on a fully wet road (dry = 1.0)
const RAIN_PAY := 1.15        # fares picked up in the rain

var rain := 0.0               # how hard it's raining now, 0..1
var target := 0.0             # where the rain is heading
var wet := 0.0                # how wet the roads are, lags the rain
var raining := false          # a shower is on (for messages and fares)
var _left := 0.0              # game hours left in this shower
var _hour_acc := 0.0
var _flash := 0.0
var _next_bolt := 20.0
var _thunder_in := -1.0
var _wet_sent := 0.0
var rng := RandomNumberGenerator.new()
var cam: Camera3D
var car: Vehicle
var _drops: GPUParticles3D
var _spray: CPUParticles3D
var _rain_audio: AudioStreamPlayer


func setup(camera: Camera3D, taxi: Vehicle) -> void:
	cam = camera
	car = taxi
	rng.randomize()
	_drops = _make_drops()
	add_child(_drops)
	_spray = _make_spray()
	add_child(_spray)   # not on the car: a garage rebuild frees the car's children
	_rain_audio = AudioStreamPlayer.new()
	_rain_audio.bus = "Ambience"
	_rain_audio.volume_db = -60.0
	add_child(_rain_audio)


## Start (or stop, with 0) a shower right now. Tests and the story use this.
func force(intensity: float, hours := 1.0) -> void:
	target = clampf(intensity, 0.0, 1.0)
	_left = hours if target > 0.0 else 0.0
	_set_raining(target > 0.0)


## Grip on the road for a given wetness.
static func grip_factor(wetness: float) -> float:
	return lerpf(1.0, GRIP_WET, clampf(wetness, 0.0, 1.0))


## Chance per game hour that a shower starts: monsoon afternoons are wettest.
static func shower_chance(hour: float) -> float:
	return 0.32 if hour >= 14.0 and hour < 19.0 else 0.12


func _set_raining(on: bool) -> void:
	if on == raining:
		return
	raining = on
	shower.emit(on)


func step(delta: float, game_hours: float) -> void:
	var enabled := bool(Settings.data.get("weather", true))
	# the weather clock: one roll per game hour
	_hour_acc += game_hours
	if raining:
		_left -= game_hours
		if _left <= 0.0 or not enabled:
			target = 0.0
			_set_raining(false)
	elif _hour_acc >= 1.0 and enabled:
		if rng.randf() < shower_chance(GameState.time_of_day):
			force(rng.randf_range(0.45, 1.0), rng.randf_range(0.5, 1.4))
	if _hour_acc >= 1.0:
		_hour_acc = 0.0
	rain = move_toward(rain, target, delta * 0.08)
	# roads soak quickly and dry slowly
	wet = move_toward(wet, maxf(rain * 1.4, 0.0) if rain > 0.05 else 0.0, delta * (0.12 if rain > wet else 0.012))
	wet = clampf(wet, 0.0, 1.0)
	if absf(wet - _wet_sent) > 0.002 or (wet == 0.0 and _wet_sent != 0.0):
		_wet_sent = wet
		RenderingServer.global_shader_parameter_set("wet", wet)
	if rain <= 0.0 and target <= 0.0 and not _drops.emitting and _flash <= 0.0 and _thunder_in < 0.0:
		# dry weather: only the spray off a still-wet road needs watching
		if wet > 0.25:
			_update_spray(delta)
		elif _spray.visible:
			_spray.visible = false
		_update_audio()
		return
	_update_drops()
	_update_spray(delta)
	_update_audio()
	_update_storm(delta)


func _update_drops() -> void:
	if cam == null or not is_instance_valid(cam):
		return
	_drops.emitting = rain > 0.02
	_drops.amount_ratio = clampf(rain, 0.05, 1.0)
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	_drops.global_position = cam.global_position + fwd.normalized() * 8.0 + Vector3(0, 12.0, 0)


func _update_spray(delta: float) -> void:
	# ride behind the rear wheels (the car's forward is -z)
	_spray.global_transform = car.global_transform.translated_local(Vector3(0, 0.25, float(car.stats.get("wheelbase", 2.6)) * 0.5 + 0.35))
	var fast := car.speed_kmh > 22.0 and wet > 0.25 and car.global_position.y < 1.5
	_spray.visible = fast
	if fast:
		_spray.initial_velocity_max = clampf(car.speed_kmh / 22.0, 1.2, 4.0)


func _update_audio() -> void:
	if _rain_audio.stream == null:
		# the loop is made on Audio's worker thread; never synthesise here
		if Audio.is_cached("amb_rain"):
			_rain_audio.stream = Audio.stream("amb_rain")
		else:
			return
	var want := -40.0 if rain < 0.02 else lerpf(-22.0, -7.0, rain)
	_rain_audio.volume_db = lerpf(_rain_audio.volume_db, want, 0.05)
	if rain > 0.02 and not _rain_audio.playing:
		_rain_audio.play()
	elif rain <= 0.02 and _rain_audio.playing and _rain_audio.volume_db < -38.0:
		_rain_audio.stop()


func _update_storm(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 5.0)
	if _thunder_in >= 0.0:
		_thunder_in -= delta
		if _thunder_in < 0.0 and Audio.is_cached("thunder"):
			Audio.play("thunder", lerpf(-14.0, -6.0, rain), rng.randf_range(0.85, 1.1))
	if rain < 0.7:
		return
	_next_bolt -= delta
	if _next_bolt <= 0.0:
		_next_bolt = rng.randf_range(14.0, 40.0)
		_flash = 1.0
		_thunder_in = rng.randf_range(0.4, 2.6)   # the bolt's distance


## Grey the light and thicken the fog for the rain. Called after the time of
## day has set the light, so it only ever darkens what is there.
func shade(sun: DirectionalLight3D, env: Environment, sky: ShaderMaterial) -> void:
	var r := clampf(rain * 1.2, 0.0, 1.0)
	if r <= 0.001 and _flash <= 0.0:
		return
	var grey := Color("#6f747c")
	sun.light_energy *= 1.0 - 0.6 * r
	sun.light_color = sun.light_color.lerp(Color("#c9d2de"), 0.5 * r)
	env.ambient_light_energy *= 1.0 - 0.25 * r
	env.fog_density = 0.0016 + 0.005 * r
	env.fog_light_color = env.fog_light_color.lerp(grey, 0.7 * r)
	sky.set_shader_parameter("top_color", Color(sky.get_shader_parameter("top_color")).lerp(Color("#4c525c"), 0.75 * r))
	sky.set_shader_parameter("horizon_color", Color(sky.get_shader_parameter("horizon_color")).lerp(Color("#8a9099"), 0.75 * r))
	if _flash > 0.0:
		var f := _flash * (0.6 + 0.4 * sin(_flash * 40.0))
		env.ambient_light_energy += f * 1.6
		sun.light_energy += f * 2.0
		sun.light_color = sun.light_color.lerp(Color("#e8eeff"), f)


func _make_drops() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Rain"
	p.amount = 1400
	p.lifetime = 1.1
	p.preprocess = 1.0
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-40, -30, -40), Vector3(80, 50, 80))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(26, 1, 26)
	pm.direction = Vector3(0.15, -1, 0.05)
	pm.spread = 3.0
	pm.initial_velocity_min = 18.0
	pm.initial_velocity_max = 24.0
	pm.gravity = Vector3(0, -6, 0)
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.025, 0.7)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.82, 0.88, 0.95, 0.4)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	p.draw_pass_1 = q
	return p


func _make_spray() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Spray"
	p.amount = 24
	p.lifetime = 0.45
	# Always emitting, shown or hidden instead: on the OpenGL fallback renderer,
	# particles not yet born draw as a solid black disc for the first lifetime.
	p.emitting = true
	p.preprocess = 0.45
	p.visible = false
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.8, 0.05, 0.2)
	p.direction = Vector3(0, 0.6, 1)
	p.spread = 25.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -7, 0)
	p.scale_amount_min = 0.1
	p.scale_amount_max = 0.28
	var grad := Gradient.new()
	grad.set_color(0, Color(0.88, 0.92, 0.95, 0.2))
	grad.set_color(1, Color(0.88, 0.92, 0.95, 0.0))
	p.color_ramp = grad
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	p.mesh = q
	p.material_override = Effects._material(false)
	return p
