class_name HUD
extends CanvasLayer
## Driving HUD: cash, street cred, time, fuel/energy/condition, speedometer,
## minimap, objective, toasts, passenger chat, fare meter, race panel, prompts.

var car: Vehicle
var city: CityBuilder
var minimap: Minimap
var bigmap: CityMap   # the explorable full-screen map (M, or Pause > City map)
var _cash: Label
var _rank: Label
var _clock: Label
var _speed: Label
var _gear: Label
var _fuel: ProgressBar
var _energy: ProgressBar
var _cond: ProgressBar
var _nitro: ProgressBar
var _flow_bar: ProgressBar
var _flow_t := 0.0
var _flow_told := false
var _banner: Label
var _objective: Label
var _prompt: Label
var _chat: Label
var _toasts: VBoxContainer
var _last_toast := ""
var _last_toast_ms := 0
var _race: Label
var _fare: Label
var _count: Label
var _fps: Label
var _sign: Control
var _limit := 0
var _over := false
var _safety_bar: ProgressBar
var _safety_label: Label
var _safety_box: VBoxContainer
var _safety_flash := 0.0
var _summary: PanelContainer
var _summary_label: Label
var _summary_t := 0.0
var _chat_t := 0.0
var _banner_t := 0.0
var _count_t := 0.0
var _rush_glow: ColorRect
var _rush_label: Label
var _rush_t := 0.0
var _guide: Label
var nav: NavCard
var marker: TargetMarker
var _prompt_pop := 0.0
var _obj_pop := 0.0
var _hint: PanelContainer
var _hint_label: Label
var _hint_t := 0.0
var _wanted_ui: Control
var _wanted_label: Label
var _wanted := 0.0
var _wanted_state := ""
var _catch_p := 0.0
var _lose_p := 0.0


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# top-left: money, rank, clock
	# on a soft dark backing, so it reads the same over a bright noon sky
	# and a dark night street
	var tl_bg := PanelContainer.new()
	var tl_sb := StyleBoxFlat.new()
	tl_sb.bg_color = Color(UIKit.INK, 0.42)
	tl_sb.set_corner_radius_all(12)
	tl_sb.content_margin_left = 12
	tl_sb.content_margin_right = 14
	tl_sb.content_margin_top = 4
	tl_sb.content_margin_bottom = 6
	tl_bg.add_theme_stylebox_override("panel", tl_sb)
	tl_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_bg.position = Vector2(10, 10)
	root.add_child(tl_bg)
	var tl := VBoxContainer.new()
	tl.add_theme_constant_override("separation", 0)
	tl_bg.add_child(tl)
	_cash = UIKit.label("₹0", 30, UIKit.SAFFRON)
	_rank = UIKit.label("", 17)
	_clock = UIKit.label("", 17)
	tl.add_child(_cash)
	tl.add_child(_rank)
	tl.add_child(_clock)
	# bottom-left: bars
	var bl := VBoxContainer.new()
	UIKit.place(bl, Control.PRESET_BOTTOM_LEFT, Vector2(20, -128), Vector2(260, 110))
	bl.add_theme_constant_override("separation", 6)
	root.add_child(bl)
	for pair in [["Fuel", Color("#e8513a")], ["Energy", Color("#f2c230")], ["Car", Color("#4f9d4a")]]:
		var row := HBoxContainer.new()
		var l := UIKit.label(pair[0], 15)
		l.custom_minimum_size.x = 64
		row.add_child(l)
		var b := UIKit.bar(pair[1], 170)
		row.add_child(b)
		bl.add_child(row)
		match pair[0]:
			"Fuel":
				_fuel = b
			"Energy":
				_energy = b
			"Car":
				_cond = b
	# bottom-right: speedometer
	var br := VBoxContainer.new()
	UIKit.place(br, Control.PRESET_BOTTOM_RIGHT, Vector2(-210, -150), Vector2(190, 140))
	br.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(br)
	_speed = UIKit.label("0", 64, UIKit.PAPER)
	_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_speed.custom_minimum_size.x = 190
	_gear = UIKit.label("km/h · 1", 18)
	_gear.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gear.custom_minimum_size.x = 190
	_nitro = UIKit.bar(Color("#7fd0ff"), 190)
	br.add_child(_speed)
	br.add_child(_gear)
	br.add_child(_nitro)
	# flow meter: fills with fast, clean driving; full means the dream begins
	_flow_bar = UIKit.bar(Color("#e58ae0"), 190)
	_flow_bar.custom_minimum_size.y = 8
	_flow_bar.modulate.a = 0.0
	_flow_bar.tooltip_text = "Flow"
	br.add_child(_flow_bar)
	# speed limit sign, left of the speedometer
	_sign = Control.new()
	UIKit.place(_sign, Control.PRESET_BOTTOM_RIGHT, Vector2(-290, -138), Vector2(70, 70))
	_sign.draw.connect(_draw_sign)
	root.add_child(_sign)
	# rush mode: a warm golden glow round the screen edge and a combo counter
	_rush_glow = ColorRect.new()
	_rush_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rush_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nuniform float strength = 1.0;\nvoid fragment() {\n vec2 d = abs(UV - 0.5) * 2.0;\n float e = smoothstep(0.62, 1.0, max(d.x, d.y));\n float pulse = 0.75 + 0.25 * sin(TIME * 6.0);\n COLOR = vec4(1.0, 0.72, 0.18, e * 0.45 * strength * pulse);\n}"
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_rush_glow.material = sm
	_rush_glow.visible = false
	root.add_child(_rush_glow)
	_rush_label = UIKit.label("", 30, UIKit.SAFFRON)
	UIKit.place(_rush_label, Control.PRESET_CENTER_TOP, Vector2(-300, 176), Vector2(600, 44))
	_rush_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_rush_label)
	# wanted level: police badges, left of the minimap
	_wanted_ui = Control.new()
	UIKit.place(_wanted_ui, Control.PRESET_TOP_RIGHT, Vector2(-214, 242), Vector2(186, 40))
	_wanted_ui.draw.connect(_draw_wanted)
	_wanted_ui.visible = false
	root.add_child(_wanted_ui)
	_wanted_label = UIKit.label("", 15, UIKit.PAPER)
	UIKit.place(_wanted_label, Control.PRESET_TOP_RIGHT, Vector2(-424, 282), Vector2(404, 24))
	_wanted_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_wanted_label)
	# ride safety meter (only during a fare), under the fare text
	_safety_box = VBoxContainer.new()
	_safety_box.position = Vector2(20, 168)
	_safety_box.visible = false
	root.add_child(_safety_box)
	_safety_label = UIKit.label("", 17, UIKit.PAPER)
	_safety_box.add_child(_safety_label)
	_safety_bar = UIKit.bar(Color("#4f9d4a"), 220)
	_safety_box.add_child(_safety_bar)
	# end-of-ride summary card
	_summary = UIKit.panel(0.88)
	UIKit.place(_summary, Control.PRESET_CENTER_LEFT, Vector2(20, -40), Vector2(340, 150))
	_summary.visible = false
	root.add_child(_summary)
	_summary_label = UIKit.label("", 18, UIKit.PAPER)
	_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.add_child(_summary_label)
	# top-right: minimap
	minimap = Minimap.new()
	UIKit.place(minimap, Control.PRESET_TOP_RIGHT, Vector2(-236, 16), Vector2(220, 220))
	root.add_child(minimap)
	# top-centre: district banner and objective
	_banner = UIKit.label("", 34, UIKit.PAPER)
	UIKit.place(_banner, Control.PRESET_CENTER_TOP, Vector2(-400, 126), Vector2(800, 50))
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.modulate.a = 0.0
	root.add_child(_banner)
	_objective = UIKit.label("", 18, UIKit.PAPER)
	var oc := CenterContainer.new()
	oc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.place(oc, Control.PRESET_CENTER_TOP, Vector2(-450, 12), Vector2(900, 36))
	root.add_child(oc)
	oc.add_child(_objective)
	_objective.add_theme_stylebox_override("normal", _chip(Color("#7fd0ff")))
	_objective.visible = false
	# next turn and distance, under the objective (text kept for tests and logs)
	_guide = UIKit.label("", 20, Color("#bfe8ff"))
	_guide.visible = false
	root.add_child(_guide)
	nav = NavCard.new()
	UIKit.place(nav, Control.PRESET_CENTER_TOP, Vector2(-170, 54), Vector2(340, 62))
	root.add_child(nav)
	# pin over the place you're headed, or an arrow on the screen edge
	marker = TargetMarker.new()
	root.add_child(marker)
	root.move_child(marker, 0)
	# first-drive tip card, above the prompt
	_hint = UIKit.panel(0.86)
	# top-left under the money and day, so the road ahead stays clear
	UIKit.place(_hint, Control.PRESET_TOP_LEFT, Vector2(16, 128), Vector2(360, 78))
	_hint.visible = false
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hint)
	_hint_label = UIKit.label("", 16, UIKit.PAPER)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_child(_hint_label)
	# race panel and fare meter
	_race = UIKit.label("", 22, UIKit.SAFFRON)
	UIKit.place(_race, Control.PRESET_CENTER_TOP, Vector2(-300, 44), Vector2(600, 80))
	_race.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_race)
	_fare = UIKit.label("", 17, UIKit.PAPER)
	_fare.position = Vector2(20, 120)
	root.add_child(_fare)
	# centre: countdown and prompt
	_count = UIKit.label("", 120, UIKit.SAFFRON)
	UIKit.place(_count, Control.PRESET_CENTER, Vector2(-200, -120), Vector2(400, 160))
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_count)
	_prompt = UIKit.label("", 22, UIKit.PAPER)
	var pc := CenterContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.place(pc, Control.PRESET_CENTER_BOTTOM, Vector2(-400, -156), Vector2(800, 44))
	root.add_child(pc)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_stylebox_override("normal", _chip(UIKit.SAFFRON))
	_prompt.visible = false
	pc.add_child(_prompt)
	_chat = UIKit.label("", 21, UIKit.PAPER)
	UIKit.place(_chat, Control.PRESET_CENTER_BOTTOM, Vector2(-420, -100), Vector2(840, 60))
	_chat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_chat)
	# toasts on the right, under the minimap
	_toasts = VBoxContainer.new()
	UIKit.place(_toasts, Control.PRESET_TOP_RIGHT, Vector2(-424, 312), Vector2(400, 300))
	_toasts.clip_contents = false
	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	root.add_child(_toasts)
	_fps = UIKit.label("", 14)
	UIKit.place(_fps, Control.PRESET_BOTTOM_RIGHT, Vector2(-80, -24), Vector2(70, 20))
	root.add_child(_fps)
	# full map overlay
	bigmap = CityMap.new()
	root.add_child(bigmap)
	GameState.message.connect(toast)


func bind(c: Vehicle, cb: CityBuilder) -> void:
	car = c
	city = cb
	minimap.city = cb
	minimap.player = c
	bigmap.city = cb
	bigmap.player = c


func toast(text: String, kind := "info") -> void:
	var col := UIKit.PAPER
	match kind:
		"money": col = UIKit.SAFFRON
		"warn": col = Color("#ff8a70")
		"rep": col = Color("#9fe0c8")
		"mission", "level": col = Color("#ffd98a")
		"race": col = Color("#7fd0ff")
		"ramzan": col = Color("#7ee0a1")
	# the same news twice in a row (a repeated warning) just refreshes the last chip
	if text == _last_toast and Time.get_ticks_msec() - _last_toast_ms < 4000:
		return
	_last_toast = text
	_last_toast_ms = Time.get_ticks_msec()
	# each message on its own dark chip with a coloured edge, so it reads
	# over any street and its kind shows at a glance
	var l := PanelContainer.new()
	l.add_theme_stylebox_override("panel", _chip(col))
	l.size_flags_horizontal = Control.SIZE_SHRINK_END
	var lb := UIKit.label(text, 17, col, false)
	lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lb.custom_minimum_size.x = 340
	l.add_child(lb)
	_toasts.add_child(l)
	# at most three lines at once, newest last: older ones make way
	while _toasts.get_child_count() > 3:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	var tw := l.create_tween()
	tw.tween_interval(3.5)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)


func show_banner(text: String) -> void:
	_banner.text = text
	_banner_t = 3.5


func say(who: String, text: String) -> void:
	_chat.text = "%s: “%s”" % [who, text] if who != "" else text
	_chat_t = 5.0


func set_prompt(text: String) -> void:
	if text != _prompt.text and text != "":
		_prompt_pop = 1.0
	_prompt.text = text
	_prompt.visible = text != ""


func set_objective(text: String, col := Color("#7fd0ff")) -> void:
	if text != _objective.text and text != "" and _objective.text != "":
		Audio.play("chime", -14.0, 1.8)
		_obj_pop = 1.0
	_objective.text = text
	_objective.visible = text != ""
	(_objective.get_theme_stylebox("normal") as StyleBoxFlat).border_color = col


func set_guide(text: String) -> void:
	_guide.text = text


## The sat-nav card and the pin over the destination.
func set_nav(turn: Dictionary, label: String, col: Color) -> void:
	nav.show_turn(turn, label, col)


func set_target(cam: Camera3D, pos, col: Color, label: String) -> void:
	marker.camera = cam
	marker.from = car
	marker.target = pos
	marker.color = col
	marker.label = label


## A dark rounded chip behind a label, with a coloured edge on the left.
static func _chip(edge: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.08, 0.07, 0.1, 0.72)
	s.set_corner_radius_all(8)
	s.border_color = edge
	s.border_width_left = 5
	s.content_margin_left = 16
	s.content_margin_right = 12
	s.content_margin_top = 3
	s.content_margin_bottom = 4
	return s


## "↱ Right in 120 m · 1.4 km to Charminar" from GpsLine.next_turn().
static func guide_text(turn: Dictionary, label: String) -> String:
	if turn.is_empty():
		return ""
	var rem := float(turn.get("remaining", 0.0))
	var to := (" to " + label) if label != "" else ""
	var left := "%s%s" % [_dist(rem), to]
	if rem < 40.0:
		return "Arriving%s" % to
	var d := float(turn.get("dist", 0.0))
	match String(turn.get("dir", "")):
		"left":
			return "↰ Left in %s   ·   %s" % [_dist(d), left] if d > 15.0 else "↰ Turn left now   ·   %s" % left
		"right":
			return "↱ Right in %s   ·   %s" % [_dist(d), left] if d > 15.0 else "↱ Turn right now   ·   %s" % left
	return "↑ Straight on   ·   %s" % left


static func _dist(m: float) -> String:
	if m >= 1000.0:
		return "%.1f km" % (m / 1000.0)
	return "%d m" % (int(m / 10.0) * 10)


func show_hint(text: String) -> void:
	_hint_label.text = "Tip: " + text
	_hint.visible = true
	_hint.modulate.a = 1.0
	_hint_t = 7.5
	Audio.play("chime", -8.0, 1.4)


func show_countdown(n: int) -> void:
	_count.text = "GO!" if n == 0 else str(n)
	_count_t = 0.9


func set_race(info: Dictionary) -> void:
	if info.is_empty() or info.get("status", "") in ["won", "lost"]:
		_race.text = ""
		return
	var t := float(info.get("time", 0.0))
	var lines := []
	lines.append("vs %s" % info.rival.name)
	var type: String = info.get("type", "sprint")
	if type in ["time_trial", "no_collision"]:
		lines.append("%s  /  limit %s" % [_t(t), _t(float(info.target_time))])
	elif type == "drift":
		lines.append("Drift score %d / 5000   %s left" % [int(info.score), _t(maxf(0.0, float(info.target_time) - t))])
	elif type == "pursuit":
		lines.append("Catch them!  %s" % _t(t))
	elif type == "escape":
		lines.append("Don't get caught!  %s" % _t(t))
	else:
		lines.append("Position %d/%d   %s" % [int(info.position), int(info.racers), _t(t)])
	var extra := "Checkpoint %d/%d" % [int(info.cp) + 1, int(info.cp_total)]
	if int(info.laps) > 1:
		extra = "Lap %d/%d   " % [int(info.lap), int(info.laps)] + extra
	lines.append(extra)
	_race.text = "\n".join(lines)


func set_fare(state: Dictionary) -> void:
	if state.is_empty():
		_fare.text = ""
		_safety_box.visible = false
		return
	var stars := int(round(float(state.comfort) * 5.0))
	_fare.text = "🚕 %s → %s\n%.1f km · %s left · comfort %s" % [state.name, state.dest_name, float(state.get("remaining_km", state.distance / 1000.0)),
		_t(maxf(0.0, float(state.time_left))), "★".repeat(stars) + "☆".repeat(5 - stars)]
	var sc := float(state.get("safety", 100.0))
	_safety_box.visible = true
	_safety_label.text = "Ride safety %s  %d" % [RideSafety.star_text(int(state.get("stars", 5))), int(sc)]
	_safety_bar.value = sc
	var col := Color("#4f9d4a").lerp(Color("#e8513a"), clampf((100.0 - sc) / 60.0, 0.0, 1.0))
	(_safety_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = col


## A safety mistake during a ride: flash the meter and say what happened.
func safety_hit(text: String, penalty: float) -> void:
	_safety_flash = 0.6
	toast("%s  −%d safety" % [text, int(ceil(penalty))], "warn")


func set_limit(limit: int, over: bool) -> void:
	if limit != _limit or over != _over:
		_limit = limit
		_over = over
		_sign.queue_redraw()


## An order or a fitting: the item's painted icon pops up over the speedo with
## the line Sameer says, then floats away.
func show_order(icon: String, text: String) -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.add_child(FoodIcon.make(icon, 64.0))
	var l := UIKit.label(text, 20, UIKit.PAPER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 420
	box.add_child(l)
	var panel := UIKit.panel(0.85)
	panel.add_child(box)
	UIKit.place(panel, Control.PRESET_CENTER_BOTTOM, Vector2(-260, -260), Vector2(520, 84))
	get_child(0).add_child(panel)
	panel.modulate.a = 0.0
	var tw := panel.create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.2)
	tw.tween_interval(2.6)
	tw.parallel().tween_property(panel, "position:y", panel.position.y - 40.0, 0.6).set_delay(2.6)
	tw.tween_property(panel, "modulate:a", 0.0, 0.5)
	tw.tween_callback(panel.queue_free)


func set_rush(on: bool, why: String) -> void:
	_rush_glow.visible = on
	if on:
		show_banner("RUSH MODE")
		toast("%s: the taxi grips harder, steers sharper and nitro refills. Weave close past traffic for combos!" % why, "race")
	else:
		_rush_label.text = ""


## The flow state began or ended.
func set_flow(on: bool) -> void:
	if on:
		show_banner("FLOW")
		if not _flow_told:
			_flow_told = true
			toast("You're in the flow. The city goes dreamy while you keep it fast and clean.", "info")


## Called each frame with the flow meter (0..1).
func set_flow_meter(m: float, active: bool) -> void:
	_flow_bar.value = m * 100.0
	_flow_t += get_process_delta_time()
	var want := 0.0 if m < 0.03 and not active else 1.0
	_flow_bar.modulate.a = move_toward(_flow_bar.modulate.a, want, get_process_delta_time() * 3.0)
	if active:
		var p := 0.75 + 0.25 * sin(_flow_t * 5.0)
		_flow_bar.modulate = Color(1.0 + p * 0.3, 1.0, 1.0 + p * 0.3, _flow_bar.modulate.a)
	else:
		_flow_bar.modulate = Color(1, 1, 1, _flow_bar.modulate.a)


func rush_combo(n: int, kind: String) -> void:
	var names := {"auto": "auto", "bus": "BUS", "truck": "TRUCK", "hatch": "car", "sedan": "car"}
	_rush_label.text = "NEAR MISS! %s  ×%d" % [String(names.get(kind, "car")).to_upper(), n]
	_rush_label.scale = Vector2(1.25, 1.25)
	_rush_label.pivot_offset = _rush_label.size * 0.5
	var tw := _rush_label.create_tween()
	tw.tween_property(_rush_label, "scale", Vector2.ONE, 0.25)
	_rush_t = 2.5


func set_wanted(level: float, state: String) -> void:
	_wanted = level
	_wanted_state = state
	_wanted_ui.visible = level > 0.05
	_wanted_ui.queue_redraw()


func set_police_progress(caught: float, lose: float) -> void:
	_catch_p = caught
	_lose_p = lose
	if _wanted <= 0.05:
		_wanted_label.text = ""
	elif caught > 0.05:
		_wanted_label.text = "Pulling you over… %d%%" % int(caught * 100.0)
		_wanted_label.add_theme_color_override("font_color", Color("#ff8a7a"))
	elif lose > 0.05:
		_wanted_label.text = "Losing them… %d%%" % int(lose * 100.0)
		_wanted_label.add_theme_color_override("font_color", Color("#9fe0a0"))
	elif _wanted_state == "chase":
		_wanted_label.text = "Police chase! Get far away"
		_wanted_label.add_theme_color_override("font_color", UIKit.SAFFRON)
	else:
		_wanted_label.text = "Wanted: drive clean to cool off"
		_wanted_label.add_theme_color_override("font_color", UIKit.PAPER)
	if _wanted_state == "chase":
		_wanted_ui.queue_redraw()


## Five police badges (shield shapes); filled ones flash red and blue in a chase.
func _draw_wanted() -> void:
	var flash := int(Time.get_ticks_msec() / 220) % 2 == 0
	for i in 5:
		var x := 18.0 + i * 36.0
		var c := Vector2(x, 20)
		var pts := PackedVector2Array([c + Vector2(-14, -15), c + Vector2(14, -15), c + Vector2(13, 2), c + Vector2(0, 17), c + Vector2(-13, 2)])
		var lit := _wanted > float(i) + 0.05
		var fill := Color(0, 0, 0, 0.35)
		if lit:
			fill = (Color("#e8513a") if (flash != (i % 2 == 0)) else Color("#3e6fc4")) if _wanted_state == "chase" else Color("#f2c230")
		_wanted_ui.draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		_wanted_ui.draw_polyline(pts, Color("#f4ecdc"), 2.0, true)
		_wanted_ui.draw_circle(c + Vector2(0, -2), 4.0, Color("#f4ecdc") if lit else Color(1, 1, 1, 0.25))


func _draw_sign() -> void:
	if _limit <= 0:
		return
	var c := _sign.size * 0.5
	var r := minf(c.x, c.y)
	var flash := _over and int(Time.get_ticks_msec() / 250) % 2 == 0
	_sign.draw_circle(c, r, Color("#c4473e"))
	_sign.draw_circle(c, r * 0.78, Color("#f4ecdc") if not flash else Color("#ffd98a"))
	var font := _sign.get_theme_default_font()
	var txt := str(_limit)
	var fs := 26
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_sign.draw_string(font, c + Vector2(-w * 0.5, fs * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIKit.INK)


func show_ride_summary(d: Dictionary) -> void:
	var lines := []
	if d.get("fled", false):
		_summary_label.text = "%s ran off after the crash!\nNo fare, 1 star.\nYour rating %.1f★" % [d.name, float(d.rating)]
		_summary.visible = true
		_summary_t = 6.0
		return
	lines.append("%s · %s" % [d.name, RideSafety.star_text(int(d.stars))])
	lines.append("Fare ₹%d" % int(d.base))
	var b := int(d.safety_bonus)
	if b >= 0:
		lines.append("Safe-driving bonus +₹%d" % b)
	else:
		lines.append("Unsafe-driving cut −₹%d" % -b)
	if float(d.get("hotspot", 1.0)) > 1.0:
		lines.append("Hotspot fare ×%.2f" % float(d.hotspot))
	lines.append("Tip ₹%d%s" % [int(d.tip), "" if d.on_time else "  (late)"])
	lines.append("Total ₹%d   ·   Your rating %.1f★" % [int(d.total), float(d.rating)])
	if String(d.worst) != "" and int(d.safety) < 90:
		lines.append("Watch out for: %s" % d.worst)
	_summary_label.text = "\n".join(lines)
	_summary.visible = true
	_summary_t = 7.0


static func _t(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]


func _process(delta: float) -> void:
	if _rush_t > 0.0:
		_rush_t -= delta
		if _rush_t <= 0.0:
			_rush_label.text = ""
	_cash.text = UIKit.rupees(GameState.cash)
	_rank.text = "%s · %d street cred · Lv %d" % [GameState.rank(), GameState.reputation, GameState.level]
	var h := int(GameState.time_of_day)
	var m := int((GameState.time_of_day - h) * 60.0)
	_clock.text = "Day %d · %02d:%02d %s" % [GameState.day, (h % 12) if h % 12 != 0 else 12, m, "AM" if h < 12 else "PM"]
	_fuel.value = GameState.fuel
	_energy.value = GameState.energy
	_cond.value = GameState.condition
	if car:
		_speed.text = str(int(car.speed_kmh))
		_gear.text = "km/h · %s" % ("R" if car.speed < -0.5 else str(car.gear))
		_nitro.value = car.nitro_charge * 100.0
	_obj_pop = maxf(0.0, _obj_pop - delta * 1.2)
	_objective.modulate = Color.WHITE.lerp(Color(1.5, 1.3, 0.7), _obj_pop)
	_prompt_pop = maxf(0.0, _prompt_pop - delta * 2.0)
	_prompt.modulate = Color.WHITE.lerp(Color(1.5, 1.3, 0.7), _prompt_pop)
	_chat_t -= delta
	if _chat_t <= 0.0:
		_chat.text = ""
	_banner_t -= delta
	_banner.modulate.a = clampf(_banner_t, 0.0, 1.0)
	if _hint_t > 0.0:
		_hint_t -= delta
		_hint.modulate.a = clampf(_hint_t, 0.0, 1.0)
		if _hint_t <= 0.0:
			_hint.visible = false
	_count_t -= delta
	if _count_t <= 0.0:
		_count.text = ""
	_fps.text = "%d fps" % Engine.get_frames_per_second() if Settings.data.show_fps else ""
	if _over:
		_sign.queue_redraw()
		_speed.add_theme_color_override("font_color", Color("#ff8a70"))
	else:
		_speed.add_theme_color_override("font_color", UIKit.PAPER)
	_safety_flash = maxf(0.0, _safety_flash - delta)
	_safety_box.modulate = Color(1, 0.5, 0.45) if _safety_flash > 0.0 and int(_safety_flash * 10) % 2 == 0 else Color.WHITE
	if _summary_t > 0.0:
		_summary_t -= delta
		_summary.modulate.a = clampf(_summary_t, 0.0, 1.0)
		if _summary_t <= 0.0:
			_summary.visible = false
	if Input.is_action_just_pressed("map") and not bigmap.visible and not get_tree().paused and Engine.get_process_frames() - bigmap.closed_frame > 1:
		open_map()
	if bigmap.visible:
		bigmap.map.markers = minimap.markers
		bigmap.map.route = minimap.route
		bigmap.map.route_color = minimap.route_color


func open_map() -> void:
	bigmap.map.markers = minimap.markers
	bigmap.map.route = minimap.route
	bigmap.map.route_color = minimap.route_color
	bigmap.open()
