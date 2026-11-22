class_name ChaseCamera
extends Camera3D
## GTA-style chase camera. Mouse, right stick or a drag on the right half of a
## phone screen orbits it; it recentres behind the car after a moment. In races
## it leans toward the next checkpoint or the rival so the main event stays in
## frame. Spring-arm collision keeps it out of walls. C cycles views, Q looks back.

var target: Node3D
var focus_point = null            # Vector3 or null: what the camera should keep in view
var focus_weight := 0.0
var fov_bonus := 0.0            # rush mode widens the view
var boost := 0.0                # nitro: 0..1, widens the view and streaks the edges
var dream := 0.0                # flow state: 0..1, the dreamlike look (see FlowState)
var streaks := true             # speed streaks at the edges of the view (Settings: dreamy effects)
var modes := [{"dist": 6.2, "height": 2.1, "fov": 70.0}, {"dist": 9.5, "height": 3.2, "fov": 68.0}, {"dist": 0.0, "height": 1.35, "fov": 78.0}]
var mode := 0
var orbit_yaw := 0.0              # where the player wants to look (target)
var orbit_pitch := -0.12
var _oy := 0.0                    # smoothed look, what the camera actually uses
var _op := -0.12
var _idle := 0.0
var _shake := 0.0
var _yaw := 0.0
var _pos := Vector3.ZERO
var _touch_id := -1
var _touch_last := Vector2.ZERO
var post: MeshInstance3D
var cinematic := false


func _ready() -> void:
	near = 0.2   # more depth precision far away: no flicker where road layers meet
	far = 1800.0
	_add_post()


func _add_post() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	post = MeshInstance3D.new()
	post.name = "PaintedPost"
	post.mesh = q
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/painted_world.gdshader")
	# draw the filter first in the transparent pass: it samples the screen as it was
	# after opaque geometry, so glows, beams, particles and GPS arrows go on top
	mat.render_priority = Material.RENDER_PRIORITY_MIN
	post.material_override = mat
	post.extra_cull_margin = 16384.0
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	post.position = Vector3(0, 0, -0.5)
	add_child(post)
	set_post_quality(int(Settings.preset.get("post", 2)))


func set_post_quality(q: int) -> void:
	if post:
		post.visible = q > 0
		(post.material_override as ShaderMaterial).set_shader_parameter("quality", q)


func set_haze(h: float) -> void:
	if post:
		(post.material_override as ShaderMaterial).set_shader_parameter("haze", h)


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func snap() -> void:
	if target:
		_yaw = _target_yaw()
		_oy = orbit_yaw
		_op = orbit_pitch
		_pos = _desired_position(1.0)
		global_position = _pos
		reset_physics_interpolation()


## Mouse look is read in _input so HUD panels can never swallow it. It works
## with the mouse captured, or by holding the right button if it is not.
func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseMotion) or cinematic or get_tree().paused:
		return
	var captured := Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED
	if not captured and not (event.button_mask & MOUSE_BUTTON_MASK_RIGHT):
		return
	# about 20% gentler than before, and smoothed in _physics_process
	var sens: float = Settings.data.mouse_sensitivity * 0.008
	var inv := -1.0 if Settings.data.invert_y else 1.0
	var rel: Vector2 = event.screen_relative
	orbit_yaw = wrapf(orbit_yaw - rel.x * sens, -PI, PI)
	orbit_pitch = clampf(orbit_pitch - rel.y * sens * inv, -0.9, 0.45)
	_idle = 0.0


func _unhandled_input(event: InputEvent) -> void:
	var inv := -1.0 if Settings.data.invert_y else 1.0
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x > get_viewport().get_visible_rect().size.x * 0.5 and _touch_id == -1:
			_touch_id = event.index
			_touch_last = event.position
		elif not event.pressed and event.index == _touch_id:
			_touch_id = -1
	elif event is InputEventScreenDrag and event.index == _touch_id:
		var d: Vector2 = event.position - _touch_last
		_touch_last = event.position
		orbit_yaw -= d.x * 0.006
		orbit_pitch = clampf(orbit_pitch - d.y * 0.004 * inv, -0.9, 0.45)
		_idle = 0.0
	elif event.is_action_pressed("camera_switch"):
		mode = (mode + 1) % modes.size()


func _target_yaw() -> float:
	var fwd := -target.global_transform.basis.z
	return atan2(-fwd.x, -fwd.z)


func _desired_position(_w: float) -> Vector3:
	var m: Dictionary = modes[mode]
	var yaw := _yaw + _oy
	if Input.is_action_pressed("look_back"):
		yaw += PI
	var back := Vector3(sin(yaw), 0, cos(yaw))
	var dist: float = m.dist
	var pitch := _op
	return target.global_position + Vector3(0, m.height, 0) + back * dist * cos(pitch) + Vector3(0, -sin(pitch) * dist, 0)


func _physics_process(delta: float) -> void:
	if target == null or cinematic:
		return
	var stick := Vector2(Input.get_action_strength("look_right") - Input.get_action_strength("look_left"),
		Input.get_action_strength("look_down") - Input.get_action_strength("look_up"))
	if stick.length() > 0.15:
		# radial deadzone, rescaled so a light push gives a slow, smooth look
		stick = stick.normalized() * pow(minf(1.0, (stick.length() - 0.15) / 0.85), 1.6)
		orbit_yaw -= stick.x * delta * 2.5
		orbit_pitch = clampf(orbit_pitch - stick.y * delta * 1.5, -0.9, 0.45)
		_idle = 0.0
	_idle += delta
	# ease towards where the player is looking: no jitter from uneven mouse events
	_oy = lerp_angle(_oy, orbit_yaw, clampf(delta * 14.0, 0.0, 1.0))
	_op = lerpf(_op, orbit_pitch, clampf(delta * 14.0, 0.0, 1.0))
	var spd := 0.0
	if target is Vehicle:
		spd = absf((target as Vehicle).speed)
	# recentre behind the car once the player stops looking around and is moving
	if _idle > 1.5 and spd > 2.0:
		orbit_yaw = lerp_angle(orbit_yaw, 0.0, delta * 1.8)
		orbit_pitch = lerpf(orbit_pitch, -0.12, delta * 1.5)
	# follow the car's heading; when reversing slowly, don't swing around
	var ty := _target_yaw()
	if target is Vehicle and (target as Vehicle).speed < -1.0:
		ty += 0.0
	# keep the main event in frame
	if focus_point != null and focus_weight > 0.0:
		var to_focus: Vector3 = focus_point - target.global_position
		to_focus.y = 0
		if to_focus.length() > 5.0:
			var fy := atan2(-to_focus.x, -to_focus.z)
			ty = lerp_angle(ty, fy, focus_weight * 0.35)
	_yaw = lerp_angle(_yaw, ty, clampf(delta * (3.0 + spd * 0.08), 0.0, 1.0))
	var m: Dictionary = modes[mode]
	var want := _desired_position(1.0)
	if float(m.dist) > 0.5:
		# spring arm: don't clip through buildings
		var pivot := target.global_position + Vector3(0, 1.2, 0)
		var q := PhysicsRayQueryParameters3D.create(pivot, want)
		q.collision_mask = 1
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			want = hit.position + (pivot - want).normalized() * 0.4
	_pos = _pos.lerp(want, clampf(delta * 9.0, 0.0, 1.0)) if float(m.dist) > 0.5 else want
	global_position = _pos
	var look := target.global_position + Vector3(0, 1.2, 0)
	if float(m.dist) <= 0.5:
		var fwd := -target.global_transform.basis.z
		var yaw2 := _oy + (PI if Input.is_action_pressed("look_back") else 0.0)
		look = global_position + fwd.rotated(Vector3.UP, yaw2) * 10.0 + Vector3(0, -0.6 + (_op + 0.12) * 8.0, 0)
	if global_position.distance_to(look) > 0.05:
		look_at(look, Vector3.UP)
	# speed sense
	fov = lerpf(fov, float(m.fov) + fov_bonus + boost * 9.0 + dream * 4.0 + clampf(spd - 10.0, 0.0, 40.0) * 0.35, delta * 3.0)
	if post:
		var pm := post.material_override as ShaderMaterial
		pm.set_shader_parameter("boost", boost)
		# light streaks from about 85 km/h, stronger with the nitro
		var lines := clampf((spd * 3.6 - 85.0) / 70.0, 0.0, 1.0) * 0.8 + boost * 0.5 + dream * 0.3
		pm.set_shader_parameter("speed_lines", clampf(lines, 0.0, 1.0) if streaks else 0.0)
		pm.set_shader_parameter("dream", dream)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 2.5)
		h_offset = randf_range(-1, 1) * _shake * 0.25
		v_offset = randf_range(-1, 1) * _shake * 0.25
	else:
		h_offset = 0.0
		v_offset = 0.0
