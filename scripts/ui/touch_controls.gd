class_name TouchControls
extends CanvasLayer
## On-screen controls for phones: steering on the left, pedals and actions on
## the right. Each button presses a real input action, so the car code doesn't
## care whether input came from a keyboard, a gamepad or a thumb.

const BUTTONS := [
	# action, label, anchor (0 = left, 1 = right), position from that bottom corner, radius
	["steer_left", "◀", 0, Vector2(90, -110), 64],
	["steer_right", "▶", 0, Vector2(250, -110), 64],
	["accelerate", "GO", 1, Vector2(-100, -120), 70],
	["brake", "BRK", 1, Vector2(-250, -90), 56],
	["handbrake", "DRIFT", 1, Vector2(-240, -230), 46],
	["nitro", "N2O", 1, Vector2(-100, -270), 46],
	["horn", "HORN", 0, Vector2(170, -250), 40],
	["interact", "E", 1, Vector2(-370, -150), 42],
	["camera_switch", "CAM", 1, Vector2(-60, -400), 34],
	["map", "MAP", 1, Vector2(-140, -400), 34],
	["pause", "II", 1, Vector2(-60, -480), 30],
]

var _root: Control


func _ready() -> void:
	layer = 20
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	for c in _root.get_children():
		c.queue_free()
	var vp := get_viewport().get_visible_rect().size
	for b in BUTTONS:
		var r: float = b[4]
		var btn := TouchScreenButton.new()
		btn.action = b[0]
		btn.texture_normal = _circle(int(r), Color(0.1, 0.09, 0.12, 0.45))
		btn.texture_pressed = _circle(int(r), Color(0.95, 0.76, 0.19, 0.65))
		var shape := CircleShape2D.new()
		shape.radius = r
		btn.shape = shape
		btn.shape_centered = true
		var corner := Vector2(0, vp.y) if b[2] == 0 else Vector2(vp.x, vp.y)
		btn.position = corner + b[3] - Vector2(r, r)
		btn.passby_press = b[0] in ["steer_left", "steer_right"]
		var l := UIKit.label(b[1], int(r * 0.42), UIKit.PAPER)
		l.size = Vector2(r * 2, r * 2)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		btn.add_child(l)
		_root.add_child(btn)


static var _tex_cache := {}

static func _circle(r: int, col: Color) -> ImageTexture:
	var key := "%d_%s" % [r, col.to_html()]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var img := Image.create(r * 2, r * 2, false, Image.FORMAT_RGBA8)
	for y in r * 2:
		for x in r * 2:
			var d := Vector2(x - r + 0.5, y - r + 0.5).length()
			if d <= r:
				var c := col
				if d > r - 3:
					c = Color(1, 1, 1, 0.6)
				img.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(img)
	_tex_cache[key] = t
	return t
