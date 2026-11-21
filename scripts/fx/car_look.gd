class_name CarLook
extends Node
## How the taxi wears its day. Scrapes and dents build up on the panels as the
## car's condition drops, the bonnet starts to steam and then smoke when it's
## badly hurt, and a garage repair wipes it all clean. At dusk the headlights
## come on and throw real light on the road; the brake lights flare when you
## brake. All built from the car's own shape, so it fits every body.

const SCRAPE_AT := [85.0, 72.0, 60.0, 48.0, 36.0, 24.0, 14.0]   # one more mark below each

var car: Vehicle
var _marks: Node3D
var _shown := 0                 # how many damage marks are showing
var _smoke: CPUParticles3D
var _lights: Array[SpotLight3D] = []
var _brake: Array[MeshInstance3D] = []
var _visual: Node3D             # the model the extras are built on
var rng := RandomNumberGenerator.new()
var night := 0.0                # set by the world each frame (0 day .. 1 night)
var wet := 0.0                  # set by the world from the weather


func setup(taxi: Vehicle) -> void:
	car = taxi
	rng.seed = 41
	_rebuild()


## The car's size and shape, as the car builder made it.
func _dims() -> Dictionary:
	var r := float(car.stats.get("wheel_radius", 0.34))
	var wb := float(car.stats.get("wheelbase", 2.7))
	var tr := float(car.stats.get("track", 1.6))
	return {"body": String(car.stats.get("body", "sedan")), "L": wb + 1.3, "W": tr + 0.18, "ride": r + 0.08}


func _rebuild() -> void:
	_visual = car.visual
	_lights.clear()
	_brake.clear()
	_shown = 0
	if _visual == null:
		return
	var d := _dims()
	_marks = Node3D.new()
	_marks.name = "Damage"
	_visual.add_child(_marks)
	# headlights: two soft spots from the nose, no shadows (cheap on phones)
	for s in [-1.0, 1.0]:
		var l := SpotLight3D.new()
		l.position = Vector3(s * d.W * 0.32, d.ride + 0.35, -d.L * 0.5 - 0.1)
		l.rotation = Vector3(-0.12, 0, 0)
		l.spot_range = 30.0
		l.spot_angle = 32.0
		l.spot_attenuation = 0.8
		l.light_color = Color(1.0, 0.92, 0.75)
		l.light_energy = 0.0
		l.shadow_enabled = false
		l.visible = false
		_visual.add_child(l)
		_lights.append(l)
	# brake lamps: bright red patches over the tail lamps, shown when braking
	var red := Paint.glow(Color(1.0, 0.1, 0.06), 4.0)
	for s in [-1.0, 1.0]:
		var hw: float = 0.5 * d.W
		if CarShell.has(d.body):
			hw = CarShell.half_width(d.body, d.W, 0.4)
		var m := Paint.part(_visual, Paint.box(Vector3(0.24, 0.1, 0.02)), red, Vector3(s * (hw - 0.2), d.ride + 0.42, d.L * 0.5 + 0.04))
		m.visible = false
		_brake.append(m)
	# bonnet smoke when the engine is hurt
	_smoke = CPUParticles3D.new()
	_smoke.name = "BonnetSmoke"
	_smoke.amount = 18
	_smoke.lifetime = 1.6
	_smoke.emitting = false
	_smoke.local_coords = false
	_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_smoke.emission_box_extents = Vector3(d.W * 0.25, 0.02, 0.2)
	_smoke.direction = Vector3(0, 1, 0.2)
	_smoke.spread = 15.0
	_smoke.initial_velocity_min = 0.6
	_smoke.initial_velocity_max = 1.4
	_smoke.gravity = Vector3(0, 0.8, 0)
	_smoke.scale_amount_min = 0.4
	_smoke.scale_amount_max = 1.0
	_smoke.mesh = QuadMesh.new()
	_smoke.material_override = Effects._material(false)
	var top := 0.55
	if CarShell.has(d.body):
		top = CarShell.top_at(d.body, -d.L * 0.36, d.L)
	_smoke.position = Vector3(0, d.ride + top + 0.05, -d.L * 0.36)
	_visual.add_child(_smoke)
	_apply_condition(true)


func _process(_delta: float) -> void:
	if car == null or not is_instance_valid(car):
		return
	if car.visual != _visual or not is_instance_valid(_marks):
		_rebuild()   # the garage rebuilt the model
	_apply_condition(false)
	# lights: on from dusk to dawn, and in heavy rain
	var on := night > 0.35 or wet > 0.6
	for l in _lights:
		l.visible = on
		l.light_energy = lerpf(l.light_energy, (1.6 + night * 1.4) if on else 0.0, 0.1)
	var braking := car.brake > 0.1 and car.speed_kmh > 2.0
	for b in _brake:
		b.visible = braking


## Marks to show for a condition (pure, for tests).
static func marks_for(condition: float) -> int:
	var n := 0
	for at in SCRAPE_AT:
		if condition < at:
			n += 1
	return n


func _apply_condition(force: bool) -> void:
	var cond := GameState.condition
	var want := marks_for(cond)
	if want < _shown or force:
		# repaired: clear and redraw
		for c in _marks.get_children():
			c.queue_free()
		_shown = 0
	while _shown < want:
		_add_mark(_shown)
		_shown += 1
	_smoke.emitting = cond < 35.0
	if _smoke.emitting:
		var bad := clampf((35.0 - cond) / 30.0, 0.0, 1.0)
		var grad := Gradient.new()
		var c0 := Color(0.85, 0.85, 0.85, 0.35).lerp(Color(0.18, 0.17, 0.17, 0.55), bad)
		grad.set_color(0, c0)
		grad.set_color(1, Color(c0, 0.0))
		if _smoke.color_ramp == null or absf(float(_smoke.get_meta("bad", -1.0)) - bad) > 0.1:
			_smoke.color_ramp = grad
			_smoke.set_meta("bad", bad)


## One scrape or dent somewhere on the body, laid on the panel's surface.
func _add_mark(i: int) -> void:
	var d := _dims()
	var r := RandomNumberGenerator.new()
	r.seed = 977 + i * 31
	var side := -1.0 if i % 2 == 0 else 1.0
	var y := r.randf_range(0.18, 0.42)                 # height above the ride
	var z := r.randf_range(-d.L * 0.42, d.L * 0.42)
	var hw: float = 0.5 * d.W
	if CarShell.has(d.body):
		hw = CarShell.half_width(d.body, d.W, y)
	var scrape := Paint.gouache(Color(0.16, 0.15, 0.15), 0.2)
	if i % 3 == 2:
		# a dent: a dark crumple with a bright edge where the paint cracked
		var dent := Paint.part(_marks, Paint.sphere(0.16, 0.12, 10), scrape, Vector3(side * (hw - 0.04), d.ride + y, z), Vector3.ZERO, Vector3(0.35, 1.0, 1.6))
		dent.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Paint.part(_marks, Paint.box(Vector3(0.012, 0.02, 0.4)), Paint.gouache(Color(0.85, 0.82, 0.78), 0.2), Vector3(side * (hw + 0.004), d.ride + y + 0.09, z))
	else:
		# scrapes: a few long thin streaks, slightly slanted
		for k in 3:
			var m := Paint.part(_marks, Paint.box(Vector3(0.012, 0.018, r.randf_range(0.35, 0.8))), scrape,
				Vector3(side * (hw + 0.004), d.ride + y + k * 0.035, z + k * 0.05), Vector3(r.randf_range(-0.12, 0.12), 0, 0))
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func mark_count() -> int:
	return _shown
