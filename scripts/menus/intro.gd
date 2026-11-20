extends Node
## Opening: the Q Dynamics card with www.qdynamics.in, then a 3D grand reveal
## that sweeps down from the Charminar minarets to the Badshah waiting in the
## street at dawn, and the title painted on. Any key skips to the main menu.

var _set: Showcase
var _layer: CanvasLayer
var _logo: Control
var _studio: Label
var _url: Label
var _presents: Label
var _title: Label
var _tagline: Label
var _press: Label
var _black: ColorRect
var _t := 0.0
var _done := false

const REVEAL_START := 5.0
const REVEAL_LEN := 11.0


func _ready() -> void:
	Settings.apply()
	_set = Showcase.new()
	add_child(_set)
	_set.build()
	_layer = CanvasLayer.new()
	add_child(_layer)
	_black = ColorRect.new()
	_black.color = Color("#0b0910")
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_black)
	_logo = Control.new()
	UIKit.place(_logo, Control.PRESET_CENTER, Vector2(-70, -170), Vector2(140, 140))
	_logo.draw.connect(_draw_logo)
	_layer.add_child(_logo)
	_studio = _centred("Q Dynamics", 64, Color("#f4ecdc"), -10)
	_presents = _centred("presents", 22, Color("#bfb6a6"), 62)
	_url = _centred("www.qdynamics.in", 20, UIKit.SAFFRON, 100)
	_title = _centred("HYDERABAD TAXI", 92, UIKit.SAFFRON, -60)
	_tagline = _centred("From Driver to Legend", 34, Color("#f4ecdc"), 40)
	_press = _centred("Press any key", 20, Color(1, 1, 1, 0.8), 230)
	for n in [_logo, _studio, _presents, _url, _title, _tagline, _press]:
		n.modulate.a = 0.0
	Audio.play("drum", -4.0)
	Audio.music("theme")


func _centred(text: String, size: int, col: Color, y: float) -> Label:
	var l := UIKit.label(text, size, col)
	UIKit.place(l, Control.PRESET_CENTER, Vector2(-600, y), Vector2(1200, size + 20))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_layer.add_child(l)
	return l


func _draw_logo() -> void:
	# A brush-stroke "Q": a thick ring and a swept tail.
	var c := _logo.size * 0.5
	var r := _logo.size.x * 0.4
	var reveal := clampf((_t - 0.3) / 1.2, 0.0, 1.0)
	_logo.draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * reveal, 64, UIKit.SAFFRON, 14.0, true)
	if reveal >= 1.0:
		_logo.draw_line(c + Vector2(r * 0.35, r * 0.35), c + Vector2(r * 1.1, r * 1.1), UIKit.SAFFRON, 14.0, true)


func _process(delta: float) -> void:
	_t += delta
	_logo.queue_redraw()
	# 0–5 s: studio card
	_fade(_logo, 0.2, 4.4)
	_fade(_studio, 0.8, 4.4)
	_fade(_presents, 1.6, 4.4)
	_fade(_url, 2.0, 4.4)
	if _t > 4.4:
		_black.color.a = clampf(1.0 - (_t - 4.4) / 1.2, 0.0, 1.0)
	# 5–16 s: grand reveal flight
	var k := clampf((_t - REVEAL_START + 0.6) / REVEAL_LEN, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	var cam := _set.cam
	# path: high above a minaret, around the Charminar, down the street to the taxi
	var ang := lerpf(-0.6, 1.9, e)
	var radius := lerpf(42.0, 30.0, e)
	var height := lerpf(70.0, 3.0, e)
	var orbit := Vector3(sin(ang) * radius, height, cos(ang) * radius)
	var street := Vector3(4.0, 2.2, 82.0)
	var pos := orbit.lerp(street, smoothstep(0.55, 1.0, e))
	cam.global_position = pos
	var look := Vector3(0, lerpf(40.0, 14.0, e), 0).lerp(_set.taxi.global_position + Vector3(0, 1.0, -6.0), smoothstep(0.62, 1.0, e))
	cam.look_at(look, Vector3.UP)
	if _t > REVEAL_START + REVEAL_LEN - 2.0:
		_fade(_title, REVEAL_START + REVEAL_LEN - 2.0, 999.0)
		_fade(_tagline, REVEAL_START + REVEAL_LEN - 1.2, 999.0)
		_title.label_settings.font_size = int(lerpf(110.0, 92.0, clampf((_t - (REVEAL_START + REVEAL_LEN - 2.0)) / 1.5, 0.0, 1.0)))
	if _t > REVEAL_START + REVEAL_LEN:
		_press.modulate.a = 0.5 + 0.5 * sin(_t * 3.0)
	if _t > REVEAL_START + REVEAL_LEN + 12.0:
		_go()


func _fade(n: CanvasItem, t_in: float, t_out: float) -> void:
	var a := clampf((_t - t_in) / 0.7, 0.0, 1.0) * clampf(1.0 - (_t - t_out) / 0.5, 0.0, 1.0)
	n.modulate.a = a


func _input(e: InputEvent) -> void:
	if _t < 0.5:
		return
	if (e is InputEventKey and e.pressed) or (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed) or (e is InputEventJoypadButton and e.pressed):
		if _t < REVEAL_START + REVEAL_LEN - 1.0 and _t > 4.0:
			_t = REVEAL_START + REVEAL_LEN - 1.0   # jump to the title
		else:
			_go()


func _go() -> void:
	if _done:
		return
	_done = true
	SceneRouter.go("menu")
