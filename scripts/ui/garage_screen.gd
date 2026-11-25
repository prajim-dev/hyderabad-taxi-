class_name GarageScreen
extends CanvasLayer
## Rafiq's garage as an interactive shop: the car turns on a stand (drag to
## spin it), tabs for performance, add-ons, paint, livery, cars and repairs,
## and stat bars that show what a part would change before you pay.
## Spending here builds Rafiq's trust, and each trust level unlocks more.
## Opened from a garage pad, or from the pause menu anywhere (Imran brings
## the toolbox for a call-out fee; repairs still need a real garage).

signal closed

const CALL_OUT := 500
const TABS := [["performance", "Parts"], ["addons", "Add-ons"], ["paint", "Paint"],
	["livery", "Livery"], ["cars", "Cars"], ["service", "Repairs"]]
## Stat bars: [label, key, full-bar value, true when lower is better]
const STATS := [["Power", "engine_force", 9000.0, false], ["Top speed", "max_speed_kmh", 230.0, false],
	["Grip", "grip", 1.5, false], ["Brakes", "brake_force", 14000.0, false],
	["Toughness", "toughness", 2.2, false], ["Fuel economy", "fuel_burn", 22.0, true]]

var at_garage := false
var place := ""
var rebuild := Callable()       # called after anything changes the player's car
var tab := "performance"
var selected: Dictionary = {}   # {kind, item, seg} of the highlighted row

var _vp: SubViewport
var _stand: Node3D
var _model: Node3D
var _spin := 0.6
var _drag := false
var _title: Label
var _trust: Label
var _trust_bar: ProgressBar
var _cash: Label
var _tabs: HBoxContainer
var _list: VBoxContainer
var _scroll: ScrollContainer
var _bars: Array = []          # StatBar per STATS row
var _info: Label
var _buy: Button
var _base_stats: Dictionary = {}


func _ready() -> void:
	layer = 42
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var bg := ColorRect.new()
	bg.color = Color("#141218")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 14)
	root.offset_left = 18
	root.offset_right = -18
	root.offset_top = 14
	root.offset_bottom = -14
	add_child(root)
	# left: the car on its stand, with stats underneath
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.1
	root.add_child(left)
	_title = UIKit.label("", 28, UIKit.SAFFRON)
	left.add_child(_title)
	_trust = UIKit.label("", 16, UIKit.PAPER)
	left.add_child(_trust)
	_trust_bar = UIKit.bar(UIKit.SAFFRON, 300)
	_trust_bar.custom_minimum_size = Vector2(300, 10)
	left.add_child(_trust_bar)
	var view := SubViewportContainer.new()
	view.stretch = true
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.custom_minimum_size = Vector2(300, 200)
	view.gui_input.connect(_on_view_input)
	left.add_child(view)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	view.add_child(_vp)
	_build_studio()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	left.add_child(grid)
	for st in STATS:
		grid.add_child(UIKit.label(st[0], 15, UIKit.PAPER))
		var b := StatBar.new()
		b.custom_minimum_size = Vector2(120, 14)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
		_bars.append(b)
	# right: tabs, the list, the selected item and the buy button
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.clip_contents = true
	right.add_theme_constant_override("separation", 8)
	root.add_child(right)
	var top := HBoxContainer.new()
	right.add_child(top)
	_cash = UIKit.label("", 22, Color("#9fe0a0"))
	_cash.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_cash)
	var close := UIKit.button("Drive on", 18)
	close.pressed.connect(close_screen)
	top.add_child(close)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 4)
	right.add_child(_tabs)
	for t in TABS:
		var tb := UIKit.button(t[1], 15)
		tb.toggle_mode = true
		# one word per tab: shrink with an ellipsis on narrow screens, never wrap
		tb.autowrap_mode = TextServer.AUTOWRAP_OFF
		tb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tb.clip_text = true
		tb.custom_minimum_size.x = 0
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var id: String = t[0]
		tb.pressed.connect(func(): show_tab(id))
		tb.set_meta("tab", id)
		_tabs.add_child(tb)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)
	var box := UIKit.panel(0.6)
	right.add_child(box)
	var bv := VBoxContainer.new()
	box.add_child(bv)
	_info = UIKit.label("", 17, UIKit.PAPER)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(0, 66)
	bv.add_child(_info)
	_buy = UIKit.button("", 22)
	_buy.custom_minimum_size.x = 0
	_buy.pressed.connect(_on_buy)
	bv.add_child(_buy)


func open(garage: bool, place_name := "") -> void:
	at_garage = garage
	place = place_name if place_name != "" else "Rafiq's toolbox"
	visible = true
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	show_tab("service" if garage and GameState.condition < 70.0 else "performance")


func close_screen() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	SaveSystem.autosave()
	closed.emit()


func _process(delta: float) -> void:
	if not visible or _stand == null:
		return
	if not _drag:
		_stand.rotation.y += _spin * delta
		_spin = move_toward(_spin, 0.6, delta * 0.8)


func _unhandled_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("pause"):
		close_screen()
		get_viewport().set_input_as_handled()


func _on_view_input(e: InputEvent) -> void:
	if e is InputEventMouseButton or e is InputEventScreenTouch:
		_drag = e.pressed
	elif (e is InputEventMouseMotion and _drag) or e is InputEventScreenDrag:
		_stand.rotation.y += e.relative.x * 0.012
		_spin = e.relative.x * 0.5


# ------------------------------------------------------------------ tabs and rows

func show_tab(id: String) -> void:
	tab = id
	for tb in _tabs.get_children():
		tb.button_pressed = tb.get_meta("tab") == id
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_scroll.scroll_vertical = 0
	selected = {}
	for row in rows(id):
		_add_row(row)
	_refresh_header()
	_select(rows(id)[0] if not rows(id).is_empty() else {})


## Everything a tab offers, as {kind, item, seg, label, state, lock}.
## state: "buy", "owned", "locked" or "info".
func rows(id: String) -> Array:
	var out := []
	var vid := GameState.current_vehicle
	match id:
		"performance":
			var parts := GameState.parts_for(vid)
			for seg in DataDB.upgrades:
				if seg.begins_with("_"):
					continue
				var list: Array = DataDB.upgrades[seg]
				var cur: String = parts.get(seg, list[0].id)
				for p in list.slice(1):
					var owned: bool = p.id == cur or _tier(list, cur) > _tier(list, p.id)
					out.append(_row("part", p, seg, owned))
		"addons":
			for a in DataDB.addons.get("addons", []):
				out.append(_row("addon", a, "", GameState.has_addon(a.id)))
		"paint":
			var cur := GameState.paint_for(vid)
			for p in DataDB.addons.get("paints", []):
				out.append(_row("paint", p, "", p.id == cur or (cur == "" and p.id == "classic")))
		"livery":
			var cur := GameState.livery_for(vid)
			for l in DataDB.addons.get("liveries", []):
				out.append(_row("livery", l, "", l.id == cur))
		"cars":
			for cid in DataDB.vehicles:
				var v: Dictionary = DataDB.vehicles[cid]
				if int(v.price) < 0:
					continue
				var item := v.duplicate()
				item["id"] = cid
				out.append(_row("car", item, "", cid in GameState.owned_vehicles))
		"service":
			out.append(_row("repair", {"id": "repair", "name": "Repair to 100%", "price": repair_cost()}, "", GameState.condition >= 99.5))
			out.append(_row("insurance", {"id": "insurance", "name": "Insurance: half-price repairs", "price": 5000}, "", GameState.insurance))
	return out


func _tier(list: Array, id: String) -> int:
	for i in list.size():
		if list[i].id == id:
			return i
	return 0


func _row(kind: String, item: Dictionary, seg: String, owned: bool) -> Dictionary:
	var lock := GameState.lock_reason(item)
	var state := "owned" if owned else ("locked" if lock != "" else "buy")
	if kind == "car" and owned:
		state = "owned" if item.id == GameState.current_vehicle else "switch"
	if kind == "repair" and not at_garage and not owned:
		state = "locked"
		lock = "Drive to a garage for repairs"
	return {"kind": kind, "item": item, "seg": seg, "state": state, "lock": lock}


func _add_row(r: Dictionary) -> void:
	var item: Dictionary = r.item
	var b := UIKit.button("", 17)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	# the whole line shows: long part names and lock reasons wrap in the row
	b.custom_minimum_size.x = 0
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tag := ""
	match r.state:
		"owned": tag = "  ✓ fitted" if r.kind != "car" else "  ✓ driving"
		"switch": tag = "  · yours, tap to drive"
		"locked": tag = "  · " + String(r.lock).to_lower()
		"buy": tag = "  · %s" % UIKit.rupees(price_of(r))
	var name: String = item.get("name", item.id)
	if r.kind == "part":
		name = "%s: %s" % [String(r.seg).capitalize(), name]
	b.text = name + tag
	if r.state == "locked":
		b.modulate = Color(1, 1, 1, 0.55)
	elif r.state == "owned":
		b.modulate = Color(0.75, 1.0, 0.75)
	if r.kind == "paint":
		b.icon = _swatch(Color(item.body), Color(item.top))
	b.pressed.connect(func(): _select(r))
	b.focus_entered.connect(func(): _select(r))
	b.mouse_entered.connect(func(): _select(r))
	_list.add_child(b)


func _swatch(body: Color, top: Color) -> Texture2D:
	var img := Image.create(28, 28, false, Image.FORMAT_RGBA8)
	img.fill(body)
	img.fill_rect(Rect2i(0, 0, 28, 10), top)
	return ImageTexture.create_from_image(img)


func price_of(r: Dictionary) -> int:
	var p := int(r.item.get("price", 0))
	if r.kind == "livery" and r.item.id != "none":
		p = int(DataDB.addons.get("livery_price", 2500))
	elif r.kind == "livery":
		p = 0
	elif r.kind == "paint":
		p = int(DataDB.addons.get("paint_price", 3000))
	if not at_garage and r.kind in ["part", "addon", "paint", "livery"] and p > 0:
		p += CALL_OUT
	return p


func repair_cost() -> int:
	var c := int(ceil((100.0 - GameState.condition) * 25.0))
	return c / 2 if GameState.insurance else c


# ------------------------------------------------------------------ selection and preview

func _select(r: Dictionary) -> void:
	if r.is_empty():
		_info.text = ""
		_buy.visible = false
		_show_model({})
		_show_stats(_stats_with({}))
		return
	selected = r
	var item: Dictionary = r.item
	var lines := [String(item.get("desc", item.get("notes", "")))]
	if r.kind == "part":
		lines[0] = _part_desc(item)
	match r.state:
		"locked":
			lines.append("Locked: " + String(r.lock) + ".")
			_buy.text = "Locked"
			_buy.disabled = true
		"owned":
			_buy.text = "Already yours"
			_buy.disabled = true
		"switch":
			_buy.text = "Drive this car"
			_buy.disabled = false
		_:
			var p := price_of(r)
			_buy.text = "Buy for %s" % UIKit.rupees(p) if p > 0 else "Choose"
			_buy.disabled = GameState.cash < p
			if GameState.cash < p:
				lines.append("You need %s more." % UIKit.rupees(p - GameState.cash))
			if not at_garage and p > 0 and r.kind != "car":
				lines.append("Imran brings the toolbox: %s call-out included." % UIKit.rupees(CALL_OUT))
	_info.text = "\n".join(lines.filter(func(x): return x != ""))
	_buy.visible = true
	_show_model(r)
	_show_stats(_stats_with(r))


func _part_desc(p: Dictionary) -> String:
	var bits := []
	for k in p.get("mul", {}):
		var pct := (float(p.mul[k]) - 1.0) * 100.0
		bits.append("%s %+d%%" % [String(k).replace("_", " "), roundi(pct)])
	return "Changes: " + ", ".join(bits) if not bits.is_empty() else ""


## The player's car stats, with the highlighted row applied as if bought.
func _stats_with(r: Dictionary) -> Dictionary:
	var vid := GameState.current_vehicle
	var parts := GameState.parts_for(vid).duplicate()
	if r.get("kind", "") == "car":
		vid = r.item.id
		parts = GameState.parts_for(vid).duplicate()
	if r.get("kind", "") == "part":
		parts[r.seg] = r.item.id
	var s := Vehicle.apply_parts(DataDB.vehicle(vid).duplicate(true), parts)
	var extras: Array = GameState.addons_for(vid).duplicate()
	if r.get("kind", "") == "addon" and not extras.has(r.item.id):
		extras.append(r.item.id)
	for id in extras:
		var a := DataDB.addon(id)
		for k in a.get("mul", {}):
			if s.has(k):
				s[k] = float(s[k]) * float(a.mul[k])
	return s


func _show_stats(s: Dictionary) -> void:
	var base := _stats_with({})
	for i in STATS.size():
		var st: Array = STATS[i]
		var k: String = st[1]
		var full: float = st[2]
		var lower: bool = st[3]
		var now := float(base.get(k, 0.0))
		var then := float(s.get(k, 0.0))
		if lower:
			now = 1.0 / maxf(now, 0.01)
			then = 1.0 / maxf(then, 0.01)
		_bars[i].set_values(clampf(now / full, 0.0, 1.0), clampf(then / full, 0.0, 1.0))


func _show_model(r: Dictionary) -> void:
	if _model:
		_model.queue_free()
	var vid := GameState.current_vehicle
	if r.get("kind", "") == "car":
		vid = r.item.id
	var s := DataDB.vehicle(vid).duplicate(true)
	var cols: Dictionary = s.get("colors", {}).duplicate()
	var paint := DataDB.paint(GameState.paint_for(vid))
	if r.get("kind", "") == "paint":
		paint = r.item
	if not paint.is_empty():
		cols["body"] = paint.body
		cols["top"] = paint.top
	var extras: Array = GameState.addons_for(vid).duplicate()
	if r.get("kind", "") == "addon" and not extras.has(r.item.id):
		extras.append(r.item.id)
	var livery := GameState.livery_for(vid)
	if r.get("kind", "") == "livery":
		livery = r.item.id
	var body := String(s.get("body", "sedan"))
	var wr := float(s.wheel_radius)
	var wb := float(s.wheelbase)
	var tr := float(s.track)
	_model = CarBuilder.build(body, cols, wr, wb, tr)
	CarBuilder.add_extras(_model, extras, body, wr, wb, tr)
	CarBuilder.add_livery(_model, livery, cols, body, wr, wb, tr)
	CarBuilder.add_plates(_model, body, wr, wb, tr)
	_stand.add_child(_model)


func _refresh_header() -> void:
	var lv := GameState.garage_level()
	_title.text = place
	var nxt := GameState.garage_to_next()
	_trust.text = "Rafiq's trust: %s (level %d)%s" % [GameState.GARAGE_TITLES[lv], lv,
		"" if nxt == 0 else " · spend %s more to unlock more" % UIKit.rupees(nxt)]
	var lo: int = GameState.GARAGE_LEVELS[lv]
	var hi: int = GameState.GARAGE_LEVELS[mini(lv + 1, GameState.GARAGE_LEVELS.size() - 1)]
	_trust_bar.value = 100.0 if hi == lo else 100.0 * float(GameState.garage_spent - lo) / float(hi - lo)
	_cash.text = "Cash %s" % UIKit.rupees(GameState.cash)


# ------------------------------------------------------------------ buying

func _on_buy() -> void:
	if selected.is_empty():
		return
	buy(selected)


## Buy or apply a row. Returns true when something changed.
func buy(r: Dictionary) -> bool:
	if r.state == "locked" or r.state == "owned":
		return false
	var vid := GameState.current_vehicle
	var item: Dictionary = r.item
	var p := price_of(r)
	var done := false
	match r.kind:
		"car":
			if r.state == "switch" or GameState.spend(p, item.name):
				if not item.id in GameState.owned_vehicles:
					GameState.owned_vehicles.append(item.id)
				GameState.current_vehicle = item.id
				done = true
		"repair":
			if GameState.spend_at_garage(p, "Repairs"):
				GameState.condition = 100.0
				Story.report("service:garage")
				done = true
		"insurance":
			if GameState.spend_at_garage(p, "Insurance"):
				GameState.insurance = true
				done = true
		_:
			if p == 0 or GameState.spend_at_garage(p, item.get("name", item.id)):
				var c: Dictionary = GameState.cosmetics.get(vid, {}).duplicate(true)
				match r.kind:
					"part":
						var parts := GameState.parts_for(vid).duplicate()
						parts[r.seg] = item.id
						GameState.installed_parts[vid] = parts
					"addon":
						var extras: Array = c.get("extras", [])
						extras.append(item.id)
						c["extras"] = extras
					"paint":
						c["paint"] = item.id
					"livery":
						c["livery"] = item.id
				if r.kind != "part":
					GameState.cosmetics[vid] = c
				done = true
	if done:
		Audio.play("knock")
		GameState.message.emit("Fitted: %s" % item.get("name", item.id) if r.kind != "car" else "Now driving the %s" % item.name, "info")
		if rebuild.is_valid():
			rebuild.call()
		var keep: String = item.id
		show_tab(tab)
		for row in rows(tab):
			if row.item.id == keep:
				_select(row)
	return done


# ------------------------------------------------------------------ the studio

func _build_studio() -> void:
	var w := Node3D.new()
	_vp.add_child(w)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0e0b10")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8a7a90")
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.6
	we.environment = env
	w.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(deg_to_rad(-38), deg_to_rad(-40), 0)
	key.light_color = Color(1.0, 0.86, 0.68)
	key.light_energy = 1.4
	key.shadow_enabled = true
	w.add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-3.0, 2.5, 3.5)
	rim.light_color = Color(0.55, 0.7, 1.0)
	rim.light_energy = 2.0
	rim.omni_range = 9.0
	w.add_child(rim)
	# a worn concrete floor, a turntable and a hanging shop lamp glow
	var floor_mesh := Paint.cyl(5.5, 5.5, 0.05, 32)
	Paint.part(w, floor_mesh, Paint.gouache(Color("#4a4448"), 0.1), Vector3(0, -0.03, 0))
	_stand = Node3D.new()
	w.add_child(_stand)
	Paint.part(_stand, Paint.cyl(2.6, 2.6, 0.06, 40), Paint.gouache(Color("#6a6068"), 0.4), Vector3(0, 0.0, 0))
	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.position = Vector3(5.2, 2.3, 5.4)
	w.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3(0, 0.7, 0))
	_stand.rotation.y = 0.6


## A bar with the current value, and a green gain or red loss for the
## highlighted part laid over it.
class StatBar extends Control:
	var now := 0.0
	var then := 0.0

	func set_values(a: float, b: float) -> void:
		now = a
		then = b
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2(0, size.y * 0.2), Vector2(size.x, size.y * 0.6))
		draw_rect(r, Color(1, 1, 1, 0.1))
		var lo := minf(now, then)
		draw_rect(Rect2(r.position, Vector2(r.size.x * lo, r.size.y)), Color("#e9d8a6"))
		if then > now + 0.002:
			draw_rect(Rect2(r.position + Vector2(r.size.x * now, 0), Vector2(r.size.x * (then - now), r.size.y)), Color("#6fd17a"))
		elif then < now - 0.002:
			draw_rect(Rect2(r.position + Vector2(r.size.x * then, 0), Vector2(r.size.x * (now - then), r.size.y)), Color("#e0625a"))
