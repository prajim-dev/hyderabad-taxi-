extends Node
## Main menu over the painted Charminar set: continue, new game (with
## difficulty), load, settings, credits and quit.

var _set: Showcase
var _menu: MenuPanel
var _t := 0.0


func _ready() -> void:
	BootGuard.mark("menu")
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_set = Showcase.new()
	add_child(_set)
	_set.build()
	var layer := CanvasLayer.new()
	add_child(layer)
	# a soft dark wash on the left so the title reads over the street
	var g := Gradient.new()
	g.set_color(0, Color(0.05, 0.03, 0.08, 0.72))
	g.set_color(1, Color(0.05, 0.03, 0.08, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_to = Vector2(0.62, 0)
	var wash := TextureRect.new()
	wash.texture = gt
	wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(wash)
	var title := UIKit.label("HYDERABAD", 88, UIKit.SAFFRON)
	title.label_settings.outline_size = 12
	title.label_settings.shadow_size = 10
	title.label_settings.shadow_color = Color(0, 0, 0, 0.5)
	title.label_settings.shadow_offset = Vector2(4, 5)
	UIKit.place(title, Control.PRESET_TOP_LEFT, Vector2(64, 70), Vector2(700, 100))
	layer.add_child(title)
	var title2 := UIKit.label("TAXI", 88, UIKit.PAPER)
	title2.label_settings.outline_size = 12
	title2.label_settings.shadow_size = 10
	title2.label_settings.shadow_color = Color(0, 0, 0, 0.5)
	title2.label_settings.shadow_offset = Vector2(4, 5)
	UIKit.place(title2, Control.PRESET_TOP_LEFT, Vector2(64, 160), Vector2(700, 100))
	layer.add_child(title2)
	# a saffron rule with a diamond, as on the story title cards
	var orn := Control.new()
	orn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.place(orn, Control.PRESET_TOP_LEFT, Vector2(68, 268), Vector2(520, 20))
	orn.draw.connect(func():
		var col := Color(UIKit.SAFFRON, 0.95)
		orn.draw_line(Vector2(0, 10), Vector2(250, 10), col, 2.0, true)
		orn.draw_colored_polygon(PackedVector2Array([Vector2(262, 2), Vector2(272, 10), Vector2(262, 18), Vector2(252, 10)]), col)
		orn.draw_line(Vector2(274, 10), Vector2(330, 10), Color(col, 0.5), 2.0, true))
	layer.add_child(orn)
	var tag := UIKit.label("From Driver to Legend", 30, UIKit.PAPER)
	UIKit.place(tag, Control.PRESET_TOP_LEFT, Vector2(68, 296), Vector2(700, 40))
	layer.add_child(tag)
	var places := UIKit.label("Charminar  ·  Tank Bund  ·  HITEC City  ·  Golconda  ·  Falaknuma", 17, Color(UIKit.PAPER, 0.75))
	UIKit.place(places, Control.PRESET_TOP_LEFT, Vector2(70, 344), Vector2(800, 26))
	layer.add_child(places)
	var badge := TextureRect.new()
	badge.texture = load("res://assets/branding/qdynamics_logo.png")
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.name = "QDynamicsBadge"
	UIKit.place(badge, Control.PRESET_BOTTOM_LEFT, Vector2(60, -58), Vector2(60, 40))
	layer.add_child(badge)
	var foot := UIKit.label("A Q Dynamics game  ·  www.qdynamics.in  ·  v%s" % ProjectSettings.get_setting("application/config/version", "0.1"), 16, Color(1, 1, 1, 0.75))
	UIKit.place(foot, Control.PRESET_BOTTOM_LEFT, Vector2(128, -48), Vector2(900, 24))
	layer.add_child(foot)
	_menu = MenuPanel.new()
	_menu.pauses = false
	add_child(_menu)
	_menu.dock_right()
	_menu.closed.connect(_main)
	_main()
	Audio.music("theme")
	Audio.ambience("bazaar")


func _process(delta: float) -> void:
	_t += delta
	var a := _t * 0.05
	# a slow glide down the middle of the street, clear of the shop fronts
	_set.cam.global_position = Vector3(sin(a) * 3.5 - 2.0, 2.6 + sin(_t * 0.2) * 0.4, 92.0 + cos(a) * 6.0)
	_set.cam.look_at(Vector3(0, 16, 0), Vector3.UP)


func _main() -> void:
	var opts := []
	var latest := SaveSystem.latest_slot()
	if latest >= 0:
		opts.append(["Continue", func(): _load(latest)])
	opts.append(["New game", _new_game])
	opts.append(["Load game", _load_menu])
	opts.append(["Settings", _settings])
	opts.append(["Credits", _credits])
	if OS.get_name() != "Android" and OS.get_name() != "iOS":
		opts.append(["Quit", func(): get_tree().quit()])
	_menu.open("Main menu", BootGuard.take_notice(), opts)


func _new_game() -> void:
	_menu.open("New game", "How tough should the streets be?", [
		["Easy: more cash, gentle rivals, softer damage", func(): _start("easy")],
		["Medium: the way Hyderabad drives", func(): _start("medium")],
		["Hard: tight money, sharp rivals", func(): _start("hard")],
		["Back", _main_reopen],
	])


func _main_reopen() -> void:
	_main()


func _start(diff: String) -> void:
	GameState.reset_new_game(diff)
	Story.queue.clear()
	Story.mission_counts.clear()
	_menu.visible = false
	SaveSystem.save(0)
	SceneRouter.go("game")


func _load_menu() -> void:
	var opts := []
	for s in range(0, SaveSystem.SLOTS + 1):
		var info := SaveSystem.summary(s)
		var label := "%s: %s" % ["Autosave" if s == 0 else "Slot %d" % s, "empty" if info.is_empty() else info.text]
		opts.append([label, func(): _load(s), not info.is_empty()])
	opts.append(["Back", _main_reopen])
	_menu.open("Load game", "", opts)


func _load(slot: int) -> void:
	if SaveSystem.load_slot(slot):
		_menu.visible = false
		SceneRouter.go("game")


func _settings() -> void:
	var d := Settings.data
	_menu.open("Settings", "Quality 'auto' picks low on Intel graphics and medium on phones.", [
		["Quality: %s" % d.quality, func(): _cycle("quality", ["auto", "low", "medium", "high"])],
		[Settings.graphics_label(), func(): Settings.toggle_safe_graphics(); _settings()],
		["Music volume: %d%%" % int(d.music_volume * 100), func(): _step("music_volume")],
		["Effects volume: %d%%" % int(d.sfx_volume * 100), func(): _step("sfx_volume")],
		["Spoken story lines: %s" % ("on" if d.get("voice", true) else "off"), func(): _toggle("voice")],
		["Steering assist: %s" % ("on" if d.steering_assist else "off"), func(): _toggle("steering_assist")],
		["Back", _main_reopen],
	])


func _cycle(key: String, values: Array) -> void:
	var i := values.find(Settings.data[key])
	Settings.set_value(key, values[(i + 1) % values.size()])
	Settings.apply()
	_settings()


func _step(key: String) -> void:
	var v := float(Settings.data[key]) + 0.1
	if v > 1.001:
		v = 0.0
	Settings.set_value(key, snappedf(v, 0.01))
	_settings()


func _toggle(key: String) -> void:
	Settings.set_value(key, not bool(Settings.data.get(key, true)))
	_settings()


func _credits() -> void:
	_menu.open("Credits", "Hyderabad Taxi – From Driver to Legend\nA Q Dynamics game · www.qdynamics.in\n\nMade with Godot Engine (MIT licence).\nOld City streets: map data © OpenStreetMap contributors (ODbL 1.0), openstreetmap.org/copyright.\nAll art, models, music and sound in this build are made procedurally by the game itself.\n\nFor the drivers of Hyderabad.", [
		["Back", _main_reopen],
	])
