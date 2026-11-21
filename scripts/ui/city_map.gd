class_name CityMap
extends Control
## The explorable city map, opened from the pause menu or with M.
## Drag (or arrow keys / WASD / the left stick) to pan, scroll, pinch or the
## + and - buttons to zoom. Click or tap a spot to drop your own waypoint:
## it snaps to the nearest road and the GPS leads you there.
## The game is paused while the map is open.

signal waypoint_set(pos: Vector3, label: String)
signal waypoint_cleared
signal closed

const ZOOM_MIN := 1.0
const ZOOM_MAX := 8.0
const DRAG_SLOP := 8.0        # pixels a press can wander and still count as a tap

var map: Minimap
var city: CityBuilder
var player: Node3D
var _drag_from := Vector2.ZERO
var _dragging := false
var _pressed := false
var _touches := {}           # index -> position, for pinch zoom
var _pinch_d := 0.0
var _hint: Label
var _btn_clear: Button
var closed_frame := -1       # so the M press that closes the map doesn't reopen it


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	map = Minimap.new()
	map.full = true
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(map)
	# buttons down the right edge: big enough for a thumb
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	UIKit.place(col, Control.PRESET_TOP_RIGHT, Vector2(-220, 16), Vector2(204, 380))
	add_child(col)
	for b in [["+  Zoom in", func(): zoom_by(1.5)], ["-  Zoom out", func(): zoom_by(1.0 / 1.5)],
			["Centre on taxi", func(): centre_on(player.global_position)],
			["Clear waypoint", func(): clear_waypoint()], ["Legend on / off", func(): map.show_legend = not map.show_legend],
			["Close map", func(): close()]]:
		var btn := UIKit.button(b[0], 18)
		btn.pressed.connect(b[1])
		btn.custom_minimum_size = Vector2(204, 48)
		btn.focus_mode = Control.FOCUS_NONE
		col.add_child(btn)
		if b[0] == "Clear waypoint":
			_btn_clear = btn
	_hint = UIKit.label("Drag to look around · scroll or pinch to zoom · tap a road to set your waypoint", 16)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIKit.place(_hint, Control.PRESET_CENTER_BOTTOM, Vector2(-420, -44), Vector2(840, 28))
	add_child(_hint)


func open() -> void:
	if city == null:
		return
	map.city = city
	map.player = player
	Minimap.texture_for(city)    # sets the map origin before anything is placed on it
	if size.x < 2.0:
		# opened before the first layout pass: fill the screen now
		size = get_viewport_rect().size
	map.size = size
	map.view_zoom = 2.0
	centre_on(player.global_position)
	visible = true
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_btn_clear.disabled = map.pin == null
	Audio.play("click", -8.0)


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	_touches.clear()
	closed_frame = Engine.get_process_frames()
	closed.emit()


func centre_on(p: Vector3) -> void:
	map.view_centre = Minimap.world_to_map(p)
	_clamp_view()


## Zoom about a screen point (the middle by default), keeping that spot still.
func zoom_by(f: float, about := Vector2(-1, -1)) -> void:
	if about.x < 0.0:
		about = map.size * 0.5
	var before := map.screen_to_world(about)
	map.view_zoom = clampf(map.view_zoom * f, ZOOM_MIN, ZOOM_MAX)
	var after := map.screen_to_world(about)
	map.view_centre += Minimap.world_to_map(before) - Minimap.world_to_map(after)
	_clamp_view()


func pan_by(screen_delta: Vector2) -> void:
	map.view_centre -= screen_delta / map.full_scale()
	_clamp_view()


func _clamp_view() -> void:
	var tex := Minimap.texture_for(city)
	map.view_centre = map.view_centre.clamp(Vector2.ZERO, Vector2(tex.get_width(), tex.get_height()))


## Drop the player's waypoint at a screen point: it snaps to the nearest road.
func pick_at(sp: Vector2) -> bool:
	var w := map.screen_to_world(sp)
	var id := city.net.nearest(w, 160.0)
	if id < 0:
		Audio.play("click", -12.0, 0.7)
		GameState.message.emit("No road there. Tap closer to a road.", "warn")
		return false
	var p := city.net.points[id]
	var d := city.district_at(p)
	var label := "your waypoint"
	if not d.is_empty():
		label = "your waypoint in %s" % d.name
	map.pin = p
	_btn_clear.disabled = false
	Audio.play("chime", -6.0, 1.2)
	waypoint_set.emit(p, label)
	return true


func clear_waypoint() -> void:
	if map.pin == null:
		return
	map.pin = null
	_btn_clear.disabled = true
	waypoint_cleared.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	# keys and the left stick pan; the shoulder triggers zoom
	var v := Vector2(Input.get_axis("steer_left", "steer_right"), Input.get_axis("accelerate", "brake"))
	if v.length() > 0.15:
		pan_by(-v * 700.0 * delta)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_by(1.2, mb.position)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_by(1.0 / 1.2, mb.position)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_pressed = true
				_dragging = false
				_drag_from = mb.position
			else:
				if _pressed and not _dragging:
					pick_at(mb.position)
				_pressed = false
		accept_event()
	elif e is InputEventMouseMotion and _pressed and _touches.size() < 2:
		var mm := e as InputEventMouseMotion
		if _dragging or mm.position.distance_to(_drag_from) > DRAG_SLOP:
			_dragging = true
			pan_by(mm.relative)
		accept_event()
	elif e is InputEventMagnifyGesture:
		zoom_by((e as InputEventMagnifyGesture).factor, (e as InputEventMagnifyGesture).position)
		accept_event()
	elif e is InputEventPanGesture:
		pan_by(-(e as InputEventPanGesture).delta * 12.0)
		accept_event()
	elif e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			_touches[t.index] = t.position
		else:
			_touches.erase(t.index)
		_pinch_d = _pinch_distance()
		if _touches.size() >= 2:
			_dragging = true     # a pinch never drops a pin
	elif e is InputEventScreenDrag:
		var sd := e as InputEventScreenDrag
		_touches[sd.index] = sd.position
		if _touches.size() >= 2:
			var d := _pinch_distance()
			if _pinch_d > 1.0 and d > 1.0:
				var mid := Vector2.ZERO
				for k in _touches:
					mid += _touches[k]
				zoom_by(d / _pinch_d, mid / _touches.size())
			_pinch_d = d
		accept_event()


func _pinch_distance() -> float:
	var pts: Array = _touches.values()
	if pts.size() < 2:
		return 0.0
	return (pts[0] as Vector2).distance_to(pts[1])


func _unhandled_input(e: InputEvent) -> void:
	if not visible:
		return
	if e.is_action_pressed("pause") or e.is_action_pressed("map"):
		get_viewport().set_input_as_handled()
		close()
	elif e is InputEventKey and e.pressed:
		var k := (e as InputEventKey).keycode
		if k == KEY_EQUAL or k == KEY_KP_ADD or k == KEY_PAGEUP:
			zoom_by(1.5)
		elif k == KEY_MINUS or k == KEY_KP_SUBTRACT or k == KEY_PAGEDOWN:
			zoom_by(1.0 / 1.5)
		elif k == KEY_SPACE or k == KEY_HOME:
			centre_on(player.global_position)
