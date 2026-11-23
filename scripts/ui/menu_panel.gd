class_name MenuPanel
extends CanvasLayer
## A modal painted card with a title, some text and a list of choices.
## Used for service stops, rival challenges, the pause menu and settings.
## open() replaces whatever was showing; each option is [label, Callable, enabled, icon].

signal closed

var _card: PanelContainer
var _title: Label
var _body: Label
var _list: VBoxContainer
var _scroll: ScrollContainer
var extra: VBoxContainer   # optional rows (such as portraits) between the text and the choices
var pauses := true
var _dim: ColorRect
var _frame: DeccanFrame


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.45)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	# a painted Deccani frame behind the card, its arch over the title
	_frame = DeccanFrame.new()
	_frame.fill = Color(UIKit.INK, 0.93)
	_frame.arch_width = 190.0
	_frame.glow = 0.5
	add_child(_frame)
	_card = PanelContainer.new()
	var clear := StyleBoxEmpty.new()
	clear.set_content_margin_all(22)
	clear.content_margin_top = 14
	_card.add_theme_stylebox_override("panel", clear)
	add_child(_card)
	_dock(Control.PRESET_CENTER, Vector2(-330, -300), Vector2(660, 600))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_card.add_child(v)
	_title = UIKit.label("", 30, UIKit.SAFFRON)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_title)
	# body text and choices scroll together, so long story pages always fit
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 12)
	_scroll.add_child(inner)
	_body = UIKit.label("", 18, UIKit.PAPER)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size.x = 600
	inner.add_child(_body)
	extra = VBoxContainer.new()
	extra.add_theme_constant_override("separation", 14)
	inner.add_child(extra)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	inner.add_child(_list)


func _dock(preset: int, off: Vector2, sz: Vector2) -> void:
	UIKit.place(_frame, preset, off, sz)
	UIKit.place(_card, preset, off, sz)


## A slim column on the right, leaving the scene and the title on the left
## in view (the main menu).
func dock_right() -> void:
	_dock(Control.PRESET_CENTER_RIGHT, Vector2(-470, -250), Vector2(410, 520))
	_body.custom_minimum_size.x = 340
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.0))
	g.set_color(1, Color(0, 0, 0, 0.55))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0.35, 0)
	gt.fill_to = Vector2(1, 0)
	var tr := TextureRect.new()
	tr.texture = gt
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr)
	move_child(tr, 0)
	_dim.visible = false


func open(title: String, body: String, options: Array) -> void:
	_title.text = title
	_body.text = body
	_scroll.scroll_vertical = 0
	for c in _list.get_children():
		c.queue_free()
	for c in extra.get_children():
		extra.remove_child(c)
		c.queue_free()
	var first: Button = null
	for o in options:
		var b := UIKit.button(o[0], 20)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = o.size() > 2 and not o[2]
		var cb: Callable = o[1]
		b.pressed.connect(func(): cb.call())
		if o.size() > 3 and String(o[3]) != "":
			# an option with a painted icon (dishes, add-ons)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			row.add_child(FoodIcon.make(String(o[3]), 46.0))
			row.add_child(b)
			_list.add_child(row)
		else:
			_list.add_child(b)
		if first == null and not b.disabled:
			first = b
	visible = true
	if pauses:
		get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if first:
		first.call_deferred("grab_focus")


func close() -> void:
	if not visible:
		return
	visible = false
	if pauses:
		get_tree().paused = false
	closed.emit()


func _unhandled_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()
