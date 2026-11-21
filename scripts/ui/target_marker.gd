class_name TargetMarker
extends Control
## A pin floating over where you're headed, with the distance under it. When the
## place is off screen or behind you, the pin slides to the screen edge and
## turns into an arrow pointing the way, so you never lose the objective.

var camera: Camera3D
var target = null           # Vector3 or null
var color := Color("#7fd0ff")
var label := ""
var from: Node3D            # distances are measured from this (the taxi)
var on_edge := false        # true when the arrow is pinned to the screen edge
var screen_pos := Vector2.ZERO

const MARGIN := 54.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(_d: float) -> void:
	queue_redraw()


## Where the pin goes on screen; sets on_edge. Pure maths so tests can call it.
func place() -> Vector2:
	var vp := get_viewport_rect().size
	var p: Vector3 = target
	var lift := p + Vector3(0, 4.0, 0)
	var behind := camera.is_position_behind(lift)
	var sp := camera.unproject_position(lift)
	var safe := Rect2(Vector2(MARGIN, MARGIN + 60.0), vp - Vector2(MARGIN * 2.0, MARGIN * 2.0 + 150.0))
	on_edge = behind or not safe.has_point(sp)
	if not on_edge:
		return sp
	var c := safe.get_center()
	var d := sp - c
	if behind:
		# behind you: point down and to the side it lies on, like a "turn round" hint
		var local := camera.global_transform.affine_inverse() * lift
		d = Vector2(local.x, absf(local.z) * 0.6)
		if d.length() < 0.01:
			d = Vector2(0, 1)
	var kx := (safe.size.x * 0.5) / maxf(absf(d.x), 0.001)
	var ky := (safe.size.y * 0.5) / maxf(absf(d.y), 0.001)
	return c + d * minf(kx, ky)


func _draw() -> void:
	if camera == null or target == null or not is_instance_valid(camera):
		return
	screen_pos = place()
	var font := get_theme_default_font()
	var dist := 0.0
	if from and is_instance_valid(from):
		dist = from.global_position.distance_to(target)
	if dist < 12.0:
		return
	var t := Time.get_ticks_msec() * 0.001
	var bob := sin(t * 3.0) * 3.0
	if on_edge:
		var c := get_viewport_rect().size * 0.5
		var d := (screen_pos - c).normalized()
		var tip := screen_pos + d * 24.0
		var side := Vector2(-d.y, d.x)
		var tri := PackedVector2Array([tip, screen_pos - d * 6.0 + side * 12.0, screen_pos - d * 6.0 - side * 12.0])
		draw_colored_polygon(tri, Color(0, 0, 0, 0.55))
		draw_colored_polygon(Transform2D(0.0, -d * 2.0) * tri, color)
		draw_string_outline(font, screen_pos - d * 30.0 + Vector2(-50, 6), HUD._dist(dist), HORIZONTAL_ALIGNMENT_CENTER, 100, 15, 4, Color(0, 0, 0, 0.7))
		draw_string(font, screen_pos - d * 30.0 + Vector2(-50, 6), HUD._dist(dist), HORIZONTAL_ALIGNMENT_CENTER, 100, 15, Color.WHITE)
		return
	var p := screen_pos + Vector2(0, bob)
	# a diamond pin with a ring, sized a little bigger as you get close
	var s := clampf(16.0 - dist * 0.01, 9.0, 16.0)
	var dia := PackedVector2Array([p + Vector2(0, -s), p + Vector2(s * 0.8, 0), p + Vector2(0, s), p + Vector2(-s * 0.8, 0)])
	draw_colored_polygon(dia, color)
	draw_polyline(PackedVector2Array([dia[0], dia[1], dia[2], dia[3], dia[0]]), UIKit.INK, 2.0)
	draw_arc(p, s * 1.6 + fmod(t, 1.0) * 6.0, 0.0, TAU, 24, Color(color, 0.6 * (1.0 - fmod(t, 1.0))), 2.0)
	var txt := HUD._dist(dist)
	if label != "":
		txt = label + " · " + txt
	draw_string_outline(font, p + Vector2(-120, s + 20), txt, HORIZONTAL_ALIGNMENT_CENTER, 240, 15, 4, Color(0, 0, 0, 0.7))
	draw_string(font, p + Vector2(-120, s + 20), txt, HORIZONTAL_ALIGNMENT_CENTER, 240, 15, Color.WHITE)
