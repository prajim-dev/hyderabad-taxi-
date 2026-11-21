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
var _portrait: Control
var _name: Label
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
	UIKit.place(_place, Control.PRESET_TOP_LEFT, Vector2(40, 30), Vector2(800, 40))
	add_child(_place)
	var box := UIKit.panel(0.78)
	UIKit.place(box, Control.PRESET_CENTER_BOTTOM, Vector2(-560, -260), Vector2(1120, 230))
	add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	box.add_child(row)
	_portrait = Control.new()
	_portrait.custom_minimum_size = Vector2(170, 170)
	_portrait.draw.connect(_draw_portrait)
	row.add_child(_portrait)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	_name = UIKit.label("", 26, UIKit.SAFFRON)
	_text = UIKit.label("", 24, UIKit.PAPER)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(860, 100)
	_sub = UIKit.label("", 19, Color("#bfe3dd"))
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_name)
	col.add_child(_text)
	col.add_child(_sub)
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
	visible = true
	get_tree().paused = true
	_set_backdrop(scene.get("bg", ""))
	_place.text = scene.get("place", "")
	if scene.get("music", "") != "":
		Audio.music(scene.music)
	_show_line()


func _set_backdrop(bg: String) -> void:
	var pick: Array = BACKDROPS.day
	for k in BACKDROPS:
		if k in bg:
			pick = BACKDROPS[k]
	var skyline: int = pick[2]
	if "tank_bund" in bg or "lake" in bg or "cable_bridge" in bg:
		skyline = 1
	elif "hitec" in bg or "financial" in bg or "fd_" in bg or "madhapur" in bg or "gachibowli" in bg:
		skyline = 2
	elif "golconda" in bg:
		skyline = 3
	elif "garage" in bg or "cafe" in bg or "hospital" in bg or "safehouse" in bg:
		skyline = 4
	var m := _bg.material as ShaderMaterial
	m.set_shader_parameter("sky_top", Color(pick[0]))
	m.set_shader_parameter("sky_low", Color(pick[1]))
	m.set_shader_parameter("skyline", skyline)
	m.set_shader_parameter("rain", pick[3])
	m.set_shader_parameter("fire", pick[4] if "fire" in bg else 0.0)
	m.set_shader_parameter("sun_y", pick[5])


func _show_line() -> void:
	var lines: Array = _scene.get("lines", [])
	if _i >= lines.size():
		_end()
		return
	var line: Dictionary = lines[_i]
	var who: String = line.who
	if who == "":
		_name.text = ""
		_portrait.visible = false
		_text.label_settings.font_color = Color("#f6e7c3")
	else:
		var ch := Story.character(who)
		_name.text = ch.get("name", who)
		_portrait.visible = true
		_portrait.set_meta("who", who)
		_portrait.queue_redraw()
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


func _draw_portrait() -> void:
	# A gouache-style portrait medallion: painted disc, shoulders, head, initials.
	var who: String = _portrait.get_meta("who", "")
	var ch := Story.character(who)
	var c := Color(ch.get("color", "#dedad0"))
	var s := _portrait.size
	var centre := s * 0.5
	_portrait.draw_circle(centre, s.x * 0.48, c.darkened(0.55))
	_portrait.draw_circle(centre, s.x * 0.44, c.lerp(Color("#f4ecdc"), 0.25))
	# shoulders and head
	_portrait.draw_circle(centre + Vector2(0, s.y * 0.42), s.x * 0.33, c.darkened(0.25))
	_portrait.draw_circle(centre + Vector2(0, -s.y * 0.06), s.x * 0.19, Color("#a87452"))
	# hair / cap shape varies by name
	var hseed := hash(who)
	var hair := Color("#2b2228") if hseed % 3 != 0 else Color("#d8d2c8")
	_portrait.draw_arc(centre + Vector2(0, -s.y * 0.1), s.x * 0.19, PI, TAU, 16, hair, s.x * 0.08)
	var font := _portrait.get_theme_default_font()
	var initials := ""
	for part in String(ch.get("name", who)).split(" "):
		if part.length() > 0 and initials.length() < 2 and part[0] != "(":
			initials += part[0]
	_portrait.draw_string(font, Vector2(0, s.y - 8), initials, HORIZONTAL_ALIGNMENT_CENTER, s.x, 22, UIKit.INK)
