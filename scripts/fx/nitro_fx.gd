class_name NitroFX
extends Node3D
## Nitro you can see and feel: blue-white flames from twin exhausts with a
## flickering glow, sparks of heat trailing behind, a whoosh on ignition, a
## wider view with streaked edges, and a little camera shake. Attached to the
## player's car; costs nothing while the nitro is off.

var car: Vehicle
var cam: ChaseCamera
var active := false
var _flames: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _trail: CPUParticles3D
var _k := 0.0          # smoothed intensity 0..1
var ignitions := 0


func setup(c: Vehicle, camera: ChaseCamera) -> void:
	car = c
	cam = camera
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for ch in get_children():
		ch.free()
	_flames.clear()
	var r := float(car.stats.wheel_radius)
	var L := float(car.stats.wheelbase) + 1.3
	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flame_mat.albedo_color = Color(0.45, 0.7, 1.0, 0.9)
	flame_mat.vertex_color_use_as_albedo = true
	var cone := CylinderMesh.new()
	cone.top_radius = 0.11
	cone.bottom_radius = 0.0
	cone.height = 1.0
	cone.radial_segments = 10
	cone.rings = 1
	var inner := CylinderMesh.new()
	inner.top_radius = 0.05
	inner.bottom_radius = 0.0
	inner.height = 0.6
	inner.radial_segments = 8
	inner.rings = 1
	var core_mat := flame_mat.duplicate() as StandardMaterial3D
	core_mat.albedo_color = Color(1.0, 0.95, 0.85, 1.0)
	for x in [-0.42, 0.42]:
		var holder := Node3D.new()
		holder.position = Vector3(x, r + 0.22, L * 0.5 + 0.05)
		holder.rotation.x = -PI * 0.5   # cone axis along +Z, out of the back
		add_child(holder)
		for pair in [[cone, flame_mat], [inner, core_mat]]:
			var f := MeshInstance3D.new()
			f.mesh = pair[0]
			f.material_override = pair[1]
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			f.position = Vector3(0, -(pair[0] as CylinderMesh).height * 0.5, 0)
			f.visible = false
			holder.add_child(f)
			_flames.append(f)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.5, 0.7, 1.0)
	_light.omni_range = 3.2
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_light.position = Vector3(0, r + 0.3, L * 0.5 + 0.8)
	_light.visible = false
	add_child(_light)
	_trail = CPUParticles3D.new()
	# sparks ride with the car (local coords) and die within a metre or two,
	# so they never drift back into the camera
	_trail.amount = 28
	_trail.lifetime = 0.22
	_trail.local_coords = true
	_trail.emitting = true     # always on, shown or hidden: unborn particles draw black on OpenGL
	_trail.preprocess = 0.22
	_trail.visible = false
	_trail.direction = Vector3(0, 0.2, 1)
	_trail.spread = 14.0
	_trail.initial_velocity_min = 3.0
	_trail.initial_velocity_max = 6.0
	_trail.gravity = Vector3(0, 0.5, 0)
	_trail.scale_amount_min = 0.5
	_trail.scale_amount_max = 1.0
	var grad := Gradient.new()
	grad.set_color(0, Color(0.6, 0.8, 1.0, 0.7))
	grad.set_color(1, Color(0.3, 0.5, 1.0, 0.0))
	_trail.color_ramp = grad
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.14)
	_trail.mesh = q
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.vertex_color_use_as_albedo = true
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_texture = Effects._soft_dot()
	_trail.material_override = pm
	_trail.position = Vector3(0, r + 0.22, L * 0.5 + 0.3)
	add_child(_trail)


func _process(delta: float) -> void:
	if car == null or not is_instance_valid(car):
		return
	# ride along with the car as it is drawn (interpolated), so nothing lags
	global_transform = car.get_global_transform_interpolated()
	var want := car.nitro and car.nitro_charge > 0.0 and car.throttle > 0.1 and car.speed > 1.0
	if want and not active:
		ignitions += 1
		Audio.play_at("whoosh", car, -2.0, 0.8)
		if cam:
			cam.shake(0.35)
	active = want
	_k = move_toward(_k, 1.0 if active else 0.0, delta * (6.0 if active else 3.5))
	var on := _k > 0.02
	var flick := 0.8 + randf() * 0.4
	for i in _flames.size():
		var f := _flames[i]
		f.visible = on
		if on:
			var len := _k * flick * (1.0 if i % 2 == 0 else 0.8)
			f.get_parent().scale = Vector3(0.8 + _k * 0.4, len, 0.8 + _k * 0.4)
	_light.visible = on
	_light.light_energy = _k * flick * 0.7
	_trail.visible = active
	if cam:
		cam.boost = _k
		if active and car.speed_kmh > 60.0:
			cam.shake(0.08)
