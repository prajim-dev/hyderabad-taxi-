class_name DialogueUI
extends CanvasLayer
## Plays story scenes from data/story/script.md as painted in-between screens:
## a gouache backdrop for the place, a portrait for the speaker, typewriter
## text, a subtitle for Dakhni/Hindi/Telugu lines, and spoken lines through the
## device's text-to-speech voice when one is available.

signal finished

var _scene := {}
var _i := 0
var _bg: ColorRect
var _place: Label
var _portrait: Portrait
var _listener: Portrait   # the last other speaker, dimmed, so a scene reads as two people talking
var _name: Label
var _name_tag: PanelContainer
var _card: VBoxContainer
var _card_title: Label
var _text: Label
var _sub: Label
var _hint: Label
var _typing := 0.0
var _full := ""
var _voice_id := ""

const BACKDROPS := {
	# keyword -> [sky_top, sky_low, skyline, rain, fire, sun_y]
	"night": ["#141228", "#3a2f55", 0, 0.0, 0.0, 0.8],
	"dawn": ["#5a6a9a", "#f2b27a", 0, 0.0, 0.0, 0.18],
	"day": ["#6fa8d6", "#f1e3c6", 0, 0.0, 0.0, 0.7],
	"sunset": ["#4a3a6a", "#f08a4a", 1, 0.0, 0.0, 0.15],
	"dusk": ["#3a3058", "#d98a6a", 3, 0.0, 0.0, 0.12],
	"rain": ["#1a2030", "#4a5a70", 1, 1.0, 0.0, 0.9],
	"fire": ["#1a1018", "#5a2a20", 0, 0.0, 1.0, 0.9],
}


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_bg = ColorRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/backdrop.gdshader")
	_bg.material = mat
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_bg.gui_input.connect(_on_input)
	add_child(_bg)
	_place = UIKit.label("", 22, UIKit.SAFFRON)
	UIKit.place(_place, Control.PRESET_TOP_LEFT, Vector2(40, 56), Vector2(800, 40))
	add_child(_place)
	# the place, big and centred, as a title card when a scene opens
	_card = VBoxContainer.new()
	_card.alignment = BoxContainer.ALIGNMENT_CENTER
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.place(_card, Control.PRESET_CENTER_TOP, Vector2(-500, 150), Vector2(1000, 130))
	_card_title = UIKit.label("", 50, UIKit.PAPER)
	_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_title.label_settings.outline_size = 10
	_card_title.label_settings.shadow_size = 8
	_card_title.label_settings.shadow_color = Color(0, 0, 0, 0.45)
	_card.add_child(_card_title)
	var orn := Control.new()
	orn.custom_minimum_size = Vector2(1000, 26)
	orn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	orn.draw.connect(func():
		var c := Vector2(orn.size.x * 0.5, 13)
		var col := Color(UIKit.SAFFRON, 0.9)
		orn.draw_line(c - Vector2(230, 0), c - Vector2(22, 0), col, 2.0, true)
		orn.draw_line(c + Vector2(22, 0), c + Vector2(230, 0), col, 2.0, true)
		orn.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9), c + Vector2(12, 0), c + Vector2(0, 9), c + Vector2(-12, 0)]), col)
		orn.draw_circle(c - Vector2(236, 0), 3.0, col)
		orn.draw_circle(c + Vector2(236, 0), 3.0, col))
	_card.add_child(orn)
	_card.modulate.a = 0.0
	add_child(_card)
	# the dialogue box: a painted Deccani frame behind the text
	var frame := DeccanFrame.new()
	frame.glow = 0.6
	UIKit.place(frame, Control.PRESET_CENTER_BOTTOM, Vector2(-560, -260), Vector2(1120, 230))
	add_child(frame)
	var box := PanelContainer.new()
	var clear := StyleBoxEmpty.new()
	clear.content_margin_left = 22
	clear.content_margin_right = 22
	clear.content_margin_top = 18
	clear.content_margin_bottom = 14
	box.add_theme_stylebox_override("panel", clear)
	UIKit.place(box, Control.PRESET_CENTER_BOTTOM, Vector2(-560, -260), Vector2(1120, 230))
	add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	box.add_child(row)
	_portrait = Portrait.new()
	_portrait.custom_minimum_size = Vector2(170, 170)
	_portrait.animate = true
	row.add_child(_portrait)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	_listener = Portrait.new()
	_listener.custom_minimum_size = Vector2(120, 120)
	_listener.size_flags_vertical = Control.SIZE_SHRINK_END
	_listener.animate = true
	_listener.modulate = Color(0.62, 0.62, 0.68, 0.9)
	_listener.visible = false
	# the speaker's name on a saffron tag
	_name_tag = PanelContainer.new()
	var tag := StyleBoxFlat.new()
	tag.bg_color = UIKit.SAFFRON
	tag.set_corner_radius_all(6)
	tag.content_margin_left = 12
	tag.content_margin_right = 12
	tag.content_margin_top = 2
	tag.content_margin_bottom = 2
	_name_tag.add_theme_stylebox_override("panel", tag)
	_name_tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_name = UIKit.label("", 24, UIKit.INK, false)
	_name_tag.add_child(_name)
	_text = UIKit.label("", 24, UIKit.PAPER)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(720, 100)
	_sub = UIKit.label("", 19, Color("#bfe3dd"))
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_name_tag)
	col.add_child(_text)
	col.add_child(_sub)
	row.add_child(_listener)
	_hint = UIKit.label("Tap / Enter to continue  ·  Esc to skip", 15, Color(1, 1, 1, 0.6))
	UIKit.place(_hint, Control.PRESET_BOTTOM_RIGHT, Vector2(-420, -26), Vector2(400, 20))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_hint)
	_pick_voice()


func _pick_voice() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return
	var voices := DisplayServer.tts_get_voices_for_language("en")
	if voices.size() > 0:
		_voice_id = voices[0]


func play(scene: Dictionary) -> void:
	_scene = scene
	_i = 0
	_listener.visible = false
	_listener.who = ""
	visible = true
	get_tree().paused = true
	_set_backdrop(scene.get("bg", ""))
	_place.text = scene.get("place", "")
	_title_card(_place.text)
	if scene.get("music", "") != "":
		Audio.music(scene.music)
	_show_line()


func _set_backdrop(bg: String) -> void:
	var pick: Array = BACKDROPS.day
	for k in BACKDROPS:
		if k in bg:
			pick = BACKDROPS[k]
	var skyline: int = pick[2]
	if "tank_bund" in bg or "tankbund" in bg or "lake" in bg:
		skyline = 1
	elif "hitec" in bg or "financial" in bg or "fd_" in bg or "madhapur" in bg or "gachibowli" in bg or "cable_bridge" in bg or "banjara" in bg:
		skyline = 2
	elif "golconda" in bg:
		skyline = 3
	elif "garage" in bg or "cafe" in bg or "hospital" in bg or "safehouse" in bg:
		skyline = 4
	elif "orr" in bg or "flyover" in bg or "airport" in bg or "highway" in bg:
		skyline = 5
	elif "falaknuma" in bg or "palace" in bg:
		skyline = 6
	var m := _bg.material as ShaderMaterial
	m.set_shader_parameter("sky_top", Color(pick[0]))
	m.set_shader_parameter("sky_low", Color(pick[1]))
	m.set_shader_parameter("skyline", skyline)
	m.set_shader_parameter("rain", pick[3])
	m.set_shader_parameter("fire", pick[4] if "fire" in bg else 0.0)
	m.set_shader_parameter("sun_y", pick[5])
	var vs := get_viewport().get_visible_rect().size
	m.set_shader_parameter("aspect", vs.x / maxf(1.0, vs.y))


## The place's name fades in big in the middle, holds, then fades away and
## stays small in the corner.
func _title_card(text: String) -> void:
	_card_title.text = text
	_card.modulate.a = 0.0
	_place.modulate.a = 0.0
	if text == "":
		return
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_card.scale = Vector2(1.06, 1.06)
	_card.pivot_offset = _card.size * 0.5
	tw.tween_property(_card, "modulate:a", 1.0, 0.6)
	tw.parallel().tween_property(_card, "scale", Vector2.ONE, 2.4).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(1.0)
	tw.tween_property(_card, "modulate:a", 0.0, 0.6)
	tw.parallel().tween_property(_place, "modulate:a", 1.0, 0.6)


func _show_line() -> void:
	var lines: Array = _scene.get("lines", [])
	if _i >= lines.size():
		_end()
		return
	var line: Dictionary = lines[_i]
	var who: String = line.who
	if who == "":
		_name.text = ""
		_name_tag.visible = false
		_portrait.visible = false
		_portrait.who = ""
		_text.label_settings.font_color = Color("#f6e7c3")
	else:
		var ch := Story.character(who)
		_name.text = ch.get("name", who)
		_name_tag.visible = true
		var mood: String = line.get("mood", "")
		if who != _portrait.who:
			# the one who spoke before now listens on the right
			if _portrait.visible and _portrait.who != "":
				_listener.show_character(_portrait.who, _portrait.mood if _portrait.mood != "laugh" else "smile")
				_listener.visible = true
			if _listener.who == who:
				_listener.visible = false
			_portrait.modulate.a = 0.0
			create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_property(_portrait, "modulate:a", 1.0, 0.18)
		_portrait.visible = true
		_portrait.show_character(who, mood)
		_portrait.talking = true
		GameState.set_flag("met:" + who)
		_text.label_settings.font_color = UIKit.PAPER
	_full = line.text
	_typing = 0.0
	_text.text = ""
	_sub.text = line.get("sub", "")
	if who != "":
		# each character speaks in their own voice: gender and age from the story data
		var spoken: String = line.sub if line.get("sub", "") != "" else line.text
		Voice.speak(spoken, Voice.from_tag(String(Story.character(who).get("voice", "male_mid")), hash(who)), 70)


func _process(delta: float) -> void:
	if not visible:
		return
	if _text.text.length() < _full.length():
		_typing += delta * 55.0
		_text.text = _full.substr(0, int(_typing))
	_portrait.talking = _text.text.length() < _full.length()
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("handbrake"):
		_advance()
	elif Input.is_action_just_pressed("pause"):
		_end()


func _on_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
		_advance()


func _advance() -> void:
	if _text.text.length() < _full.length():
		_text.text = _full
		_typing = _full.length()
		return
	_i += 1
	_show_line()


func _end() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		DisplayServer.tts_stop()
	visible = false
	get_tree().paused = false
	finished.emit()
	Story.scene_finished()

