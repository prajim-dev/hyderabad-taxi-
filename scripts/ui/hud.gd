class_name HUD
extends CanvasLayer
## Driving HUD: cash, street cred, time, fuel/energy/condition, speedometer,
## minimap, objective, toasts, passenger chat, fare meter, race panel, prompts.

var car: Vehicle
var city: CityBuilder
var minimap: Minimap
var bigmap: Minimap
var _cash: Label
var _rank: Label
var _clock: Label
var _speed: Label
var _gear: Label
var _fuel: ProgressBar
var _energy: ProgressBar
var _cond: ProgressBar
var _nitro: ProgressBar
var _banner: Label
var _objective: Label
var _prompt: Label
var _chat: Label
var _toasts: VBoxContainer
var _race: Label
var _fare: Label
var _count: Label
var _fps: Label
var _chat_t := 0.0
var _banner_t := 0.0
var _count_t := 0.0


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# top-left: money, rank, clock
	var tl := VBoxContainer.new()
	tl.position = Vector2(20, 14)
	root.add_child(tl)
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
	# top-right: minimap
	minimap = Minimap.new()
	UIKit.place(minimap, Control.PRESET_TOP_RIGHT, Vector2(-236, 16), Vector2(220, 220))
	root.add_child(minimap)
	# top-centre: district banner and objective
	_banner = UIKit.label("", 34, UIKit.PAPER)
	UIKit.place(_banner, Control.PRESET_CENTER_TOP, Vector2(-400, 70), Vector2(800, 50))
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.modulate.a = 0.0
	root.add_child(_banner)
	_objective = UIKit.label("", 18, UIKit.PAPER)
	UIKit.place(_objective, Control.PRESET_CENTER_TOP, Vector2(-400, 16), Vector2(800, 30))
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_objective)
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
	UIKit.place(_prompt, Control.PRESET_CENTER_BOTTOM, Vector2(-400, -150), Vector2(800, 40))
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_prompt)
	_chat = UIKit.label("", 21, UIKit.PAPER)
	UIKit.place(_chat, Control.PRESET_CENTER_BOTTOM, Vector2(-420, -100), Vector2(840, 60))
	_chat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_chat)
	# toasts on the right, under the minimap
	_toasts = VBoxContainer.new()
	UIKit.place(_toasts, Control.PRESET_TOP_RIGHT, Vector2(-424, 250), Vector2(400, 300))
	_toasts.clip_contents = false
	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	root.add_child(_toasts)
	_fps = UIKit.label("", 14)
	UIKit.place(_fps, Control.PRESET_BOTTOM_RIGHT, Vector2(-80, -24), Vector2(70, 20))
	root.add_child(_fps)
	# full map overlay
	bigmap = Minimap.new()
	bigmap.full = true
	bigmap.set_anchors_preset(Control.PRESET_FULL_RECT)
	bigmap.visible = false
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
	var l := UIKit.label(text, 18, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 400
	l.size.x = 400
	_toasts.add_child(l)
	if _toasts.get_child_count() > 6:
		_toasts.get_child(0).queue_free()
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
	_prompt.text = text


func set_objective(text: String) -> void:
	_objective.text = text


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
		return
	var stars := int(round(float(state.comfort) * 5.0))
	_fare.text = "🚕 %s → %s\n%.1f km · %s left · comfort %s" % [state.name, state.dest_name, float(state.get("remaining_km", state.distance / 1000.0)),
		_t(maxf(0.0, float(state.time_left))), "★".repeat(stars) + "☆".repeat(5 - stars)]


static func _t(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]


func _process(delta: float) -> void:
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
	_chat_t -= delta
	if _chat_t <= 0.0:
		_chat.text = ""
	_banner_t -= delta
	_banner.modulate.a = clampf(_banner_t, 0.0, 1.0)
	_count_t -= delta
	if _count_t <= 0.0:
		_count.text = ""
	_fps.text = "%d fps" % Engine.get_frames_per_second() if Settings.data.show_fps else ""
	if Input.is_action_just_pressed("map"):
		bigmap.visible = not bigmap.visible
	bigmap.markers = minimap.markers
	bigmap.route = minimap.route
