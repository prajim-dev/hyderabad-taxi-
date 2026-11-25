class_name UIKit
## Small helpers so every screen shares one painted, warm look.

const INK := Color("#1d1a24")
const PAPER := Color("#f4ecdc")
const SAFFRON := Color("#f2c230")
const TEAL := Color("#2f8f8a")
const ROSE := Color("#e8a3a6")
const RED := Color("#c4473e")


static func panel(alpha := 0.82) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(INK, alpha)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(14)
	sb.border_color = Color(SAFFRON, 0.55)
	sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	return p


static func label(text := "", size := 20, color := PAPER, outline := true) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font_size = size
	ls.font_color = color
	if outline:
		ls.outline_size = maxi(2, size / 6)
		ls.outline_color = Color(INK, 0.85)
	l.label_settings = ls
	return l


static func button(text: String, size := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = Vector2(220, 48)
	# long labels wrap onto a second line inside their tile instead of
	# spilling past the edge or being cut off, at any aspect ratio
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# dark lacquer buttons with a saffron hairline; the one under the finger
	# or the pad's focus lights up saffron
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(10)
		sb.border_color = Color(SAFFRON, 0.45)
		sb.set_border_width_all(1)
		sb.shadow_color = Color(0, 0, 0, 0.25)
		sb.shadow_size = 3
		match state:
			"normal": sb.bg_color = Color(INK.lightened(0.12), 0.88)
			"hover":
				sb.bg_color = SAFFRON
				sb.border_color = Color(1, 1, 1, 0.6)
			"pressed": sb.bg_color = SAFFRON.darkened(0.2)
			"focus":
				sb.bg_color = Color(SAFFRON, 0.92)
				sb.border_color = PAPER
				sb.set_border_width_all(2)
			"disabled":
				sb.bg_color = Color(INK, 0.5)
				sb.border_color = Color(SAFFRON, 0.15)
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_color_override("font_color", PAPER)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_focus_color", INK)
	b.add_theme_color_override("font_hover_pressed_color", INK)
	b.add_theme_color_override("font_disabled_color", Color(PAPER, 0.35))
	b.pressed.connect(func(): Audio.play("click", -8.0))
	return b


static func bar(color: Color, width := 160.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(width, 14)
	b.show_percentage = false
	b.max_value = 100
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(INK, 0.7)
	bg.set_corner_radius_all(7)
	var fg := StyleBoxFlat.new()
	fg.bg_color = color
	fg.set_corner_radius_all(7)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return b


static func rupees(n: int) -> String:
	# Indian digit grouping: 1,23,45,678
	var s := str(absi(n))
	if s.length() > 3:
		var tail := s.substr(s.length() - 3)
		var head := s.substr(0, s.length() - 3)
		var parts := []
		while head.length() > 2:
			parts.push_front(head.substr(head.length() - 2))
			head = head.substr(0, head.length() - 2)
		if head != "":
			parts.push_front(head)
		s = ",".join(parts) + "," + tail
	return ("-₹" if n < 0 else "₹") + s


## Anchor a control to a screen corner/edge with an offset and size.
static func place(c: Control, preset: int, off: Vector2, sz: Vector2) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = off.x
	c.offset_top = off.y
	c.offset_right = off.x + sz.x
	c.offset_bottom = off.y + sz.y
