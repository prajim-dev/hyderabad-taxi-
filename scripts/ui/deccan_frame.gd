class_name DeccanFrame
extends Control
## A painted panel with a Deccani touch: a deep ink body with a soft
## gradient, a thin saffron border, a pointed Qutb Shahi arch rising from the
## top edge, small jali (lattice) rosettes in the corners and a faint brush
## texture. Drawn in code, so it costs no texture memory and stays sharp at
## any size. Put it behind content (it ignores the mouse).

@export var fill := Color(UIKit.INK, 0.86)
@export var edge := Color(UIKit.SAFFRON, 0.75)
@export var arch_width := 150.0     # 0 = no arch
@export var arch_height := 26.0
@export var rosettes := true
@export var glow := 0.0             # 0..1, a warm glow along the top edge


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _outline() -> PackedVector2Array:
	var w := size.x
	var h := size.y
	var r := 14.0
	var pts := PackedVector2Array()
	# top edge, left to right, with the arch in the middle
	pts.append(Vector2(r, 0))
	if arch_width > 0.0:
		var a0 := w * 0.5 - arch_width * 0.5
		var a1 := w * 0.5 + arch_width * 0.5
		pts.append(Vector2(a0, 0))
		var n := 14
		for i in n + 1:
			var t := float(i) / n
			var x := lerpf(a0, a1, t)
			# a pointed arch: two arcs meeting at the top
			var u := absf(t - 0.5) * 2.0
			var y := -arch_height * (1.0 - pow(u, 1.6))
			pts.append(Vector2(x, y))
		pts.append(Vector2(a1, 0))
	pts.append(Vector2(w - r, 0))
	for i in 5:
		var ang := -PI * 0.5 + PI * 0.5 * i / 4.0
		pts.append(Vector2(w - r, r) + Vector2(cos(ang), sin(ang)) * r)
	for i in 5:
		var ang := PI * 0.5 * i / 4.0
		pts.append(Vector2(w - r, h - r) + Vector2(cos(ang), sin(ang)) * r)
	for i in 5:
		var ang := PI * 0.5 + PI * 0.5 * i / 4.0
		pts.append(Vector2(r, h - r) + Vector2(cos(ang), sin(ang)) * r)
	for i in 5:
		var ang := PI + PI * 0.5 * i / 4.0
		pts.append(Vector2(r, r) + Vector2(cos(ang), sin(ang)) * r)
	return pts


func _draw() -> void:
	if size.x < 4.0 or size.y < 4.0:
		return
	var pts := _outline()
	# body with a top-lit gradient
	var cols := PackedColorArray()
	for p in pts:
		var t := clampf(p.y / maxf(1.0, size.y), 0.0, 1.0)
		cols.append(fill.lightened(0.08 * (1.0 - t)))
	draw_polygon(pts, cols)
	# faint brush strokes across the body
	var rng := RandomNumberGenerator.new()
	rng.seed = int(size.x) * 31 + int(size.y)
	for i in int(size.y / 9.0):
		var y := 6.0 + i * 9.0 + rng.randf_range(-2.0, 2.0)
		draw_line(Vector2(10, y), Vector2(size.x - 10, y + rng.randf_range(-1.5, 1.5)), Color(1, 1, 1, 0.018), 3.0)
	if glow > 0.0:
		for i in 8:
			draw_line(Vector2(16, 2 + i * 2.0), Vector2(size.x - 16, 2 + i * 2.0), Color(edge, glow * 0.05 * (8 - i) / 8.0), 2.0)
	# the border, closed
	var line := pts.duplicate()
	line.append(pts[0])
	draw_polyline(line, edge, 2.0, true)
	# an inner hairline
	var inner := PackedVector2Array()
	for p in line:
		inner.append(p + (size * 0.5 - p).normalized() * 5.0)
	draw_polyline(inner, Color(edge, edge.a * 0.3), 1.0, true)
	# a little finial on the arch
	if arch_width > 0.0:
		var top := Vector2(size.x * 0.5, -arch_height)
		draw_circle(top + Vector2(0, -5), 3.5, edge)
		draw_line(top, top + Vector2(0, -2), edge, 2.0)
	if rosettes:
		for c in [Vector2(18, 18), Vector2(size.x - 18, 18), Vector2(18, size.y - 18), Vector2(size.x - 18, size.y - 18)]:
			_rosette(c, 7.0)


## A small eight-petal jali rosette.
func _rosette(c: Vector2, r: float) -> void:
	for i in 8:
		var a := TAU * i / 8.0
		var p := c + Vector2(cos(a), sin(a)) * r * 0.6
		draw_circle(p, r * 0.32, Color(edge, edge.a * 0.45))
	draw_circle(c, r * 0.3, Color(edge, edge.a * 0.8))
