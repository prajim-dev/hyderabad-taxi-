extends Node
## Opening: the Q Dynamics card with www.qdynamics.in, then a 3D grand reveal
## that sweeps down from the Charminar minarets to the Badshah waiting in the
## street at dawn, and the title painted on. Any key skips to the main menu.

var _set: Showcase
var _layer: CanvasLayer
var _logo: TextureRect
var _studio: Label
var _url: Label
var _presents: Label
var _title: Label
var _tagline: Label
var _press: Label
var _black: ColorRect
var _bars: Array[ColorRect] = []
var _orn: Control
var _t := 0.0
var _done := false
var _frames := 0   # rendered frames; the clock waits until the card is really on screen

const REVEAL_START := 5.0
const REVEAL_LEN := 11.0
const CARD_MIN := 2.5   # the studio card can't be skipped before this


func _ready() -> void:
	BootGuard.mark("intro")
	Settings.apply()
	_set = Showcase.new()
	add_child(_set)
	_set.build()
	_layer = CanvasLayer.new()
	add_child(_layer)
	_black = ColorRect.new()
	# the studio card is paper-white so the logo's colours read true
	_black.color = Color("#f6f3ec")
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_black)
	_logo = TextureRect.new()
	_logo.texture = load("res://assets/branding/qdynamics_logo.png")
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	UIKit.place(_logo, Control.PRESET_CENTER, Vector2(-150, -250), Vector2(300, 202))
	_logo.pivot_offset = Vector2(150, 101)
	_layer.add_child(_logo)
	_studio = _centred("Q Dynamics", 60, Color("#0f3d5c"), -30, false)
	_presents = _centred("presents", 22, Color("#4a5a66"), 50, false)
	_url = _centred("www.qdynamics.in", 20, Color("#0a8f8f"), 96, false)
	_title = _centred("HYDERABAD TAXI", 92, UIKit.SAFFRON, -60)
	_tagline = _centred("From Driver to Legend", 34, Color("#f4ecdc"), 52)
	_press = _centred("Press any key", 20, Color(1, 1, 1, 0.8), 230)
	# cinema bars for the flight over the Old City
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color(0.02, 0.02, 0.03)
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.custom_minimum_size = Vector2(0, 0)
		_layer.add_child(bar)
		_bars.append(bar)
	# the saffron rule with a diamond under the title, as on the menu and story cards
	_orn = Control.new()
	UIKit.place(_orn, Control.PRESET_CENTER, Vector2(-300, 108), Vector2(600, 20))
	_orn.draw.connect(func():
		var col := Color(UIKit.SAFFRON, 0.95)
		var c := Vector2(300, 10)
		_orn.draw_line(c - Vector2(220, 0), c - Vector2(16, 0), col, 2.0, true)
		_orn.draw_line(c + Vector2(16, 0), c + Vector2(220, 0), col, 2.0, true)
		_orn.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(10, 0), c + Vector2(0, 8), c + Vector2(-10, 0)]), col))
	_layer.add_child(_orn)
	for n in [_logo, _studio, _presents, _url, _title, _tagline, _press, _orn]:
		n.modulate.a = 0.0
	# keep the 3D set out of the first frames so its shaders don't stall the card
	_set.visible = false


func _centred(text: String, size: int, col: Color, y: float, outline := true) -> Label:
	var l := UIKit.label(text, size, col, outline)
	UIKit.place(l, Control.PRESET_CENTER, Vector2(-600, y), Vector2(1200, size + 20))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_layer.add_child(l)
	return l


func _process(delta: float) -> void:
	# start the clock only once the card has drawn a few frames, and cap each
	# step, so a slow first frame (shader compile, loading) can't eat the logo
	_frames += 1
	if _frames < 4:
		return
	if _frames == 4:
		Audio.play("drum", -4.0)
		Audio.music("theme")
	_t += minf(delta, 0.05)
	if _t > 4.0 and not _set.visible:
		_set.visible = true
	# the logo settles in with a gentle scale
	var lk := clampf((_t - 0.2) / 1.2, 0.0, 1.0)
	_logo.scale = Vector2.ONE * lerpf(0.86, 1.0, 1.0 - pow(1.0 - lk, 3.0))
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
	# bars slide in as the flight starts and open up again for the title
	var bar_k := smoothstep(REVEAL_START - 0.8, REVEAL_START + 0.6, _t) * (1.0 - smoothstep(REVEAL_START + REVEAL_LEN - 2.2, REVEAL_START + REVEAL_LEN - 0.8, _t))
	var bh := 0.11 * _layer.get_viewport().get_visible_rect().size.y * bar_k
	_bars[0].offset_bottom = bh
	_bars[1].offset_top = -bh
	if _t > REVEAL_START + REVEAL_LEN - 2.0:
		_fade(_title, REVEAL_START + REVEAL_LEN - 2.0, 999.0)
		_fade(_orn, REVEAL_START + REVEAL_LEN - 1.4, 999.0)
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
	# the Q Dynamics card always gets its moment
	if _t < CARD_MIN:
		return
	if (e is InputEventKey and e.pressed) or (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed) or (e is InputEventJoypadButton and e.pressed):
		if _t < REVEAL_START + REVEAL_LEN - 1.0:
			_t = REVEAL_START + REVEAL_LEN - 1.0   # jump to the title
			_set.visible = true
		else:
			_go()


func _go() -> void:
	if _done:
		return
	_done = true
	SceneRouter.go("menu")
