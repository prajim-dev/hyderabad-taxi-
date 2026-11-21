class_name NavCard
extends Control
## The sat-nav card under the objective: a big painted turn arrow, the distance
## to the turn, and how far it is to where you're going. Arrows are drawn, not
## font glyphs, so they look the same on every phone and laptop.

var dir := ""          # left, right, straight, arrive
var turn_dist := 0.0
var remaining := 0.0
var label := ""
var color := Color("#7fd0ff")
var _pulse := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Feed it GpsLine.next_turn(); an empty turn hides the card.
func show_turn(turn: Dictionary, to: String, col: Color) -> void:
	if turn.is_empty():
		visible = false
		return
	var was := dir
	remaining = float(turn.get("remaining", 0.0))
	turn_dist = float(turn.get("dist", 0.0))
	dir = String(turn.get("dir", ""))
	if dir == "":
		dir = "straight"
	if remaining < 40.0:
		dir = "arrive"
	label = to
	color = col
	if was != dir:
		_pulse = 1.0
	visible = true
	queue_redraw()


## Short words for the card: "Turn right", "120 m".
static func headline(d: String, dist: float) -> String:
	match d:
		"left":
			return "Turn left now" if dist <= 15.0 else "Left in " + HUD._dist(dist)
		"right":
			return "Turn right now" if dist <= 15.0 else "Right in " + HUD._dist(dist)
		"arrive":
			return "Arriving"
		"uturn":
			return "Turn around"
	return "Straight on"


func _process(delta: float) -> void:
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - delta * 1.5)
		queue_redraw()


func _draw() -> void:
	var sz := size
	var font := get_theme_default_font()
	var box := Rect2(Vector2.ZERO, sz)
	draw_style_box(_box_style(), box)
	# icon tile on the left in the route's colour
	var tile := Rect2(Vector2(6, 6), Vector2(sz.y - 12, sz.y - 12))
	draw_rect(tile, color.lerp(Color.WHITE, _pulse * 0.5))
	_draw_icon(tile.get_center(), tile.size.x * 0.36)
	var x := tile.end.x + 12
	var urgent := (dir in ["left", "right"] and turn_dist <= 60.0) or dir == "uturn"
	draw_string_outline(font, Vector2(x, 30), headline(dir, turn_dist), HORIZONTAL_ALIGNMENT_LEFT, sz.x - x - 8, 24, 4, Color(0, 0, 0, 0.6))
	draw_string(font, Vector2(x, 30), headline(dir, turn_dist), HORIZONTAL_ALIGNMENT_LEFT, sz.x - x - 8, 24, UIKit.SAFFRON if urgent else UIKit.PAPER)
	var sub := HUD._dist(remaining) + ((" to " + label) if label != "" else "")
	draw_string(font, Vector2(x, 52), sub, HORIZONTAL_ALIGNMENT_LEFT, sz.x - x - 8, 15, Color(1, 1, 1, 0.8))


func _box_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.08, 0.07, 0.1, 0.8)
	s.set_corner_radius_all(10)
	s.border_color = Color(color, 0.9)
	s.set_border_width_all(0)
	s.border_width_bottom = 3
	return s


func _draw_icon(c: Vector2, s: float) -> void:
	var ink := UIKit.INK
	match dir:
		"arrive":
			# a map pin
			draw_circle(c + Vector2(0, -s * 0.35), s * 0.62, ink)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.5, -s * 0.05), c + Vector2(s * 0.5, -s * 0.05), c + Vector2(0, s * 1.05)]), ink)
			draw_circle(c + Vector2(0, -s * 0.35), s * 0.24, color)
		"uturn":
			# up, over the top and back down
			draw_line(c + Vector2(s * 0.5, s * 1.0), c + Vector2(s * 0.5, -s * 0.2), ink, s * 0.36)
			draw_arc(c + Vector2(0, -s * 0.2), s * 0.5, PI, TAU, 10, ink, s * 0.36)
			draw_line(c + Vector2(-s * 0.5, -s * 0.2), c + Vector2(-s * 0.5, s * 0.25), ink, s * 0.36)
			_head(c + Vector2(-s * 0.5, s * 0.95), Vector2.DOWN, s)
		"straight":
			draw_line(c + Vector2(0, s * 1.0), c + Vector2(0, -s * 0.3), ink, s * 0.36)
			_head(c + Vector2(0, -s * 1.0), Vector2.UP, s)
		_:
			var sd := -1.0 if dir == "left" else 1.0
			# up the stem, round the corner, across to the side
			draw_line(c + Vector2(-sd * s * 0.45, s * 1.0), c + Vector2(-sd * s * 0.45, -s * 0.05), ink, s * 0.36)
			draw_arc(c + Vector2(-sd * s * 0.05, -s * 0.05), s * 0.4, PI if sd > 0.0 else 0.0, PI * 1.5, 8, ink, s * 0.36)
			draw_line(c + Vector2(-sd * s * 0.05, -s * 0.45), c + Vector2(sd * s * 0.35, -s * 0.45), ink, s * 0.36)
			_head(c + Vector2(sd * s * 0.95, -s * 0.45), Vector2(sd, 0), s)


func _head(tip: Vector2, d: Vector2, s: float) -> void:
	var side := Vector2(-d.y, d.x)
	draw_colored_polygon(PackedVector2Array([tip, tip - d * s * 0.7 + side * s * 0.55, tip - d * s * 0.7 - side * s * 0.55]), UIKit.INK)
