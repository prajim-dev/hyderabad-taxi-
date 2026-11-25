class_name RaceManager
extends Node3D
## Street races against the 30 rivals. Puts a glowing start marker in each
## crew's district for the rival you can challenge next, builds the route on
## the real road graph, spawns the rival with its personality, runs the
## countdown, checkpoints, laps, positions and rubber-banding, and pays out.
## Twelve race types: sprint, circuit, checkpoint, time_trial, no_collision,
## pursuit, top_speed, endurance, combat, drift, escape, elimination.

signal challenge_offered(rival: Dictionary)
signal race_started(info: Dictionary)
signal race_updated(info: Dictionary)
signal race_ended(won: bool, info: Dictionary)
signal countdown(n: int)

var city: CityBuilder
var player: Vehicle
var active := false
var info := {}
var markers := {}            # rival id -> Node3D
var _rivals: Array[Vehicle] = []
var _drivers: Array[AIDriver] = []
var _path := PackedVector3Array()
var _checkpoints := PackedVector3Array()
var _cp_index := 0
var _lap := 1
var _laps := 1
var _time := 0.0
var _countdown := 0.0
var _gate: Node3D
var _next_gate: Node3D
var _offer_cd := 0.0
var _drift_score := 0.0
var _caught_time := 0.0
var _eliminated: Array = []
var _offered_id := ""

## Special routes for rivals whose challenge names real places.
const ROUTES := {
	"r04": ["old_city", "secunderabad"], "r09": ["madhapur", "hitec_city"], "r10": ["madhapur", "hitec_city", "madhapur"],
	"r13": ["@pvnr_expressway"], "r15": ["banjara_hills", "tank_bund"], "r20": ["jubilee_hills", "golconda"],
	"r23": ["gachibowli", "financial_district"], "r24": ["@orr"], "r26": ["old_city", "financial_district"],
	"r27": ["@orr"], "r28": ["@pvnr_expressway"], "r29": ["@tank_bund_road"], "r30": ["old_city", "@orr_link_oc", "old_city"],
}
const LAPS := {"circuit": 3, "endurance": 3, "elimination": 3}


func setup(c: CityBuilder, p: Vehicle) -> void:
	city = c
	player = p
	player.crashed.connect(_on_player_crash)
	_gate = _make_gate(Color("#f2c230"))
	_next_gate = _make_gate(Color("#7fd0c8"))
	_next_gate.scale = Vector3(0.6, 0.6, 0.6)
	add_child(_gate)
	add_child(_next_gate)
	_gate.visible = false
	_next_gate.visible = false
	refresh_markers()
	Story.chapter_changed.connect(func(_c): refresh_markers())


func _make_gate(col: Color) -> Node3D:
	var n := Node3D.new()
	var mat := Paint.glow(col, 1.6)
	for x in [-7.0, 7.0]:
		var post := Paint.part(n, Paint.box(Vector3(0.6, 7.0, 0.6)), mat, Vector3(x, 3.5, 0))
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var top := Paint.part(n, Paint.box(Vector3(14.6, 0.6, 0.6)), mat, Vector3(0, 7.0, 0))
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var veil := Paint.part(n, Paint.box(Vector3(14.0, 6.6, 0.05)), Paint.glow(col, 0.4), Vector3(0, 3.5, 0))
	veil.transparency = 0.8
	return n


# ------------------------------------------------------------------ markers

func refresh_markers() -> void:
	for id in markers:
		if is_instance_valid(markers[id]):
			markers[id].queue_free()
	markers.clear()
	for rv in Story.available_rivals():
		var route := build_route(rv)
		if route.size() < 2:
			continue
		var m := Node3D.new()
		var col := Color(rv.get("color", "#c4473e"))
		var beam := Paint.part(m, Paint.cyl(2.0, 2.0, 40.0, 12), Paint.glow(col, 1.5), Vector3(0, 20, 0))
		beam.transparency = 0.5
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Paint.part(m, Paint.cyl(9.0, 9.0, 0.05, 32), Paint.glow(col, 0.8), Vector3(0, 0.09, 0)).transparency = 0.3
		var label := Label3D.new()
		label.text = "%s\n%s" % [rv.name, rv.challenge]
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 64
		label.pixel_size = 0.02
		label.outline_size = 12
		label.position = Vector3(0, 9.0, 0)
		label.no_depth_test = false
		m.add_child(label)
		m.position = route[0]
		m.set_meta("rival", rv.id)
		add_child(m)
		markers[rv.id] = m


func marker_positions() -> Array:
	var out := []
	for id in markers:
		if is_instance_valid(markers[id]):
			out.append({"id": id, "pos": markers[id].global_position, "color": DataDB.rival(id).get("color", "#c4473e")})
	return out


func _physics_process(delta: float) -> void:
	if player == null:
		return
	if active:
		_update_race(delta)
		return
	_offer_cd = maxf(0.0, _offer_cd - delta)
	for id in markers:
		var m: Node3D = markers[id]
		if not is_instance_valid(m):
			continue
		if player.global_position.distance_to(m.global_position) < 10.0 and absf(player.speed) < 3.0 and _offer_cd <= 0.0:
			_offer_cd = 6.0
			_offered_id = id
			challenge_offered.emit(DataDB.rival(id))
			return


# ------------------------------------------------------------------ routes

func _district_center(id: String) -> Vector3:
	for d in city.districts:
		if d.id == id:
			return d.center
	return Vector3.ZERO


func _arterial(id: String) -> PackedVector3Array:
	for a in city.arterials:
		if a.id == id:
			return a.pts
	return PackedVector3Array()


func build_route(rv: Dictionary) -> PackedVector3Array:
	var crew := {}
	for c in DataDB.crews:
		if c.id == rv.crew:
			crew = c
	var home := _district_center(crew.get("district", "old_city"))
	var seed_off := Vector3(float(hash(rv.id) % 200 - 100), 0, float(hash(rv.id + "z") % 200 - 100)) * 0.8
	var path := PackedVector3Array()
	if ROUTES.has(rv.id):
		var stops: Array = ROUTES[rv.id]
		var waypoints := []
		for s in stops:
			if String(s).begins_with("@"):
				var art := _arterial(String(s).substr(1))
				if art.size() > 1:
					if waypoints.is_empty():
						waypoints.append(art[0])
					waypoints.append(art[art.size() / 2])
					waypoints.append(art[art.size() - 1])
			else:
				waypoints.append(_district_center(s) + (seed_off if waypoints.is_empty() else Vector3.ZERO))
		for i in waypoints.size() - 1:
			var leg := city.net.route(waypoints[i], waypoints[i + 1])
			if path.size() > 0 and leg.size() > 0:
				leg.remove_at(0)
			path.append_array(leg)
	else:
		var type: String = rv.get("type", "sprint")
		var start := home + seed_off
		if type in ["circuit", "endurance", "elimination", "drift"]:
			var R := 140.0 if type != "endurance" else 260.0
			var corners := []
			for k in 4:
				var a := TAU * k / 4.0 + float(hash(rv.id) % 10) * 0.1
				corners.append(home + Vector3(cos(a), 0, sin(a)) * R)
			corners.append(corners[0])
			for i in corners.size() - 1:
				var leg2 := city.net.route(corners[i], corners[i + 1])
				if path.size() > 0 and leg2.size() > 0:
					leg2.remove_at(0)
				path.append_array(leg2)
		else:
			var ang := float(hash(rv.id) % 628) / 100.0
			var end := start + Vector3(cos(ang), 0, sin(ang)) * 850.0
			path = city.net.route(start, end)
	return _clean(path)


func _clean(path: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in path:
		if out.size() == 0 or out[out.size() - 1].distance_to(p) > 2.0:
			out.append(p)
	return out


# ------------------------------------------------------------------ race flow

func accept_challenge() -> void:
	if _offered_id == "":
		return
	start_race(_offered_id)


func decline_challenge() -> void:
	_offered_id = ""
	_offer_cd = 8.0


func start_race(rival_id: String) -> void:
	var rv := DataDB.rival(rival_id)
	var route := build_route(rv)
	if route.size() < 2:
		GameState.message.emit("That route is blocked today. Try again later.", "warn")
		return
	var type: String = rv.get("type", "sprint")
	active = true
	_path = RoadNet.resample(route, 10.0)
	_checkpoints = RoadNet.resample(route, 70.0)
	if _checkpoints.size() > 1:
		_checkpoints.remove_at(0)
	_cp_index = 0
	_lap = 1
	_laps = LAPS.get(type, 1)
	if "five laps" in rv.challenge:
		_laps = 5
	elif "three laps" in rv.challenge:
		_laps = 3
	_time = 0.0
	_drift_score = 0.0
	_caught_time = 0.0
	_eliminated.clear()
	info = {"rival": rv, "type": type, "laps": _laps, "lap": 1, "position": 1, "racers": 1, "time": 0.0,
		"cp": 0, "cp_total": _checkpoints.size(), "target_time": 0.0, "score": 0.0, "status": "countdown", "rubber": 1.0}
	for m in markers.values():
		if is_instance_valid(m):
			m.visible = false
	# line up
	var start := _path[0]
	var dir := (_path[mini(3, _path.size() - 1)] - start)
	dir.y = 0
	dir = dir.normalized()
	var left := Vector3(dir.z, 0, -dir.x)
	player.place(start + left * 2.5 + Vector3(0, 0.6, 0), dir)
	var count := 1
	if type == "elimination":
		count = 3
	if type in ["time_trial", "no_collision", "drift"] and rival_id != "r29":
		count = 0
	for i in count:
		var spawn := start - left * 2.5 - dir * (8.0 * i) + Vector3(0, 0.6, 0)
		if type == "pursuit":
			spawn = _path[mini(6, _path.size() - 1)] + Vector3(0, 0.6, 0)
		elif type == "escape":
			spawn = start - dir * 30.0 + Vector3(0, 0.6, 0)
		_spawn_rival(rv, spawn, dir, i, rival_id == "r29")
	info.racers = 1 + _rivals.size()
	if type == "time_trial" or rival_id == "r29":
		info.target_time = RoadNet.path_length(route) / (float(DataDB.vehicle("rival_sport").max_speed_kmh) / 3.6 * 0.5 * float(rv.get("power", 0.9)))
	elif type == "no_collision":
		info.target_time = RoadNet.path_length(route) / 9.0
	elif type == "drift":
		info.target_time = 75.0
	player.damage_scale = 0.5 if type == "combat" else 1.0
	_countdown = 3.99
	player.set_physics_process(false)
	_show_gates()
	Audio.music("race")
	race_started.emit(info)


func _spawn_rival(rv: Dictionary, pos: Vector3, dir: Vector3, i: int, ghost: bool) -> void:
	var car := Vehicle.new()
	car.collision_layer = 0 if ghost else 2
	car.collision_mask = 1 if ghost else 1 | 2
	add_child(car)
	car.setup("rival_sport")
	car.hazards = city.hazards
	# body and paint from the rival's description
	var desc: String = String(rv.get("car", "")).to_lower()
	var body := "coupe"
	if "auto" in desc:
		body = "auto"
	elif "ambassador" in desc or "classic" in desc or rv.id == "r29":
		body = "classic"
	elif "hatch" in desc:
		body = "hatch"
	elif "sedan" in desc or "suv" in desc:
		body = "sedan"
	car.stats["body"] = body
	car.stats["colors"] = {"body": rv.get("color", "#c4473e"), "top": rv.get("color", "#c4473e"), "trim": "#1d1a24"}
	car._build()
	car.power_scale = float(rv.get("power", 0.9)) * {"easy": 0.88, "medium": 1.0, "hard": 1.1}.get(GameState.difficulty, 1.0)
	car.place(pos, dir)
	if ghost:
		for mi in car.visual.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).transparency = 0.55
	var ai := AIDriver.new()
	ai.car = car
	ai.path = _path
	ai.loop = _laps > 1
	ai.personality = rv.get("personality", "clean")
	ai.skill = clampf(float(rv.get("power", 0.9)), 0.6, 1.0)
	if info.type in ["combat", "escape"]:
		ai.chase_target = player
		ai.personality = "aggressive"
	car.add_child(ai)
	car.set_physics_process(false)
	_rivals.append(car)
	_drivers.append(ai)


func _show_gates() -> void:
	if _cp_index >= _checkpoints.size():
		_gate.visible = false
		_next_gate.visible = false
		return
	_place_gate(_gate, _cp_index)
	_gate.visible = true
	var nxt := _cp_index + 1
	if nxt < _checkpoints.size():
		_place_gate(_next_gate, nxt)
		_next_gate.visible = true
	else:
		_next_gate.visible = false


func _place_gate(g: Node3D, i: int) -> void:
	var p := _checkpoints[i]
	var prev := _checkpoints[i - 1] if i > 0 else _path[0]
	var d := p - prev
	d.y = 0
	if d.length() < 0.1:
		d = Vector3.FORWARD
	g.global_transform = Transform3D(Basis.looking_at(d.normalized(), Vector3.UP), p)


func current_target() -> Variant:
	if not active:
		return null
	if info.type == "pursuit" and _rivals.size() > 0:
		return _rivals[0].global_position
	if _cp_index < _checkpoints.size():
		return _checkpoints[_cp_index]
	return null


func _update_race(delta: float) -> void:
	if _countdown > 0.0:
		var before := int(_countdown)
		_countdown -= delta
		if int(_countdown) != before or _countdown <= 0.0:
			var n := maxi(0, int(ceil(_countdown)))
			countdown.emit(n)
			Audio.play("go" if n == 0 else "beep")
		if _countdown <= 0.0:
			info.status = "racing"
			player.set_physics_process(true)
			for r in _rivals:
				r.set_physics_process(true)
		return
	_time += delta
	info.time = _time
	var type: String = info.type
	# checkpoints
	if _cp_index < _checkpoints.size():
		var cp := _checkpoints[_cp_index]
		if Vector2(player.global_position.x - cp.x, player.global_position.z - cp.z).length() < 11.0 and absf(player.global_position.y - cp.y) < 6.0:
			_cp_index += 1
			Audio.play("chime")
			if _cp_index >= _checkpoints.size():
				if _lap < _laps:
					_lap += 1
					_cp_index = 0
					_lap_eliminate()
				else:
					_finish(_player_wins_at_finish())
					return
			_show_gates()
	# player off the route for too long: race abandoned
	var nearest_cp := _checkpoints[mini(_cp_index, _checkpoints.size() - 1)]
	if player.global_position.distance_to(nearest_cp) > 500.0:
		GameState.message.emit("You left the race route.", "warn")
		_finish(false)
		return
	# progress and positions
	var my_prog := float((_lap - 1) * _checkpoints.size() + _cp_index)
	var pos := 1
	for i in _rivals.size():
		if _rivals[i] in _eliminated:
			continue
		var ai := _drivers[i]
		var rival_prog := ai.progress / maxf(1.0, float(_path.size()) / _checkpoints.size())
		if rival_prog > my_prog + 0.3:
			pos += 1
		# gentle rubber-banding so races stay close but fair
		var gap := clampf((my_prog - rival_prog) * 0.04, -0.12, 0.15)
		var band := 1.0 + gap * (0.6 if GameState.difficulty == "easy" else 1.0)
		ai.car.power_scale = float(info.rival.get("power", 0.9)) * band
		if ai.finished and type not in ["pursuit", "escape"]:
			_finish(false)
			return
	info.position = pos
	info.lap = _lap
	info.cp = _cp_index
	# type rules
	match type:
		"time_trial", "no_collision":
			if _time > float(info.target_time):
				_finish(false)
				return
		"drift":
			if player.drifting:
				_drift_score += absf(player.speed) * delta * 10.0
			info.score = _drift_score
			if _drift_score >= 5000.0:
				_finish(true)
				return
			if _time > float(info.target_time):
				_finish(false)
				return
		"pursuit":
			if _rivals.size() > 0 and player.global_position.distance_to(_rivals[0].global_position) < 9.0:
				_finish(true)
				return
			if _drivers.size() > 0 and _drivers[0].finished:
				_finish(false)
				return
		"escape":
			if _rivals.size() > 0 and player.global_position.distance_to(_rivals[0].global_position) < 7.0:
				_caught_time += delta
				if _caught_time > 2.0:
					_finish(false)
					return
			else:
				_caught_time = maxf(0.0, _caught_time - delta)
	race_updated.emit(info)


func _player_wins_at_finish() -> bool:
	match info.type:
		"time_trial", "no_collision":
			return _time <= float(info.target_time)
		"drift":
			return _drift_score >= 5000.0
		"pursuit":
			return false
		"escape":
			return true
	return info.position == 1


func _lap_eliminate() -> void:
	if info.type != "elimination":
		return
	# last place at the end of a lap is out
	if info.position == info.racers - _eliminated.size():
		_finish(false)
		return
	var worst: Vehicle = null
	var worst_prog := INF
	for i in _rivals.size():
		if _rivals[i] in _eliminated:
			continue
		if _drivers[i].progress < worst_prog:
			worst_prog = _drivers[i].progress
			worst = _rivals[i]
	if worst:
		_eliminated.append(worst)
		worst.visible = false
		worst.set_physics_process(false)
		# out of the race and out of sight: it must not be solid either. A pair
		# touches when either one's mask has the other's layer, so clear both
		worst.collision_layer = 0
		worst.collision_mask = 0
		worst.freeze = true
		GameState.message.emit("A rival is eliminated!", "race")


func _on_player_crash(strength: float, _other: Node) -> void:
	if not active or info.get("status", "") != "racing":
		return
	if info.type == "no_collision" and strength > 4.0:
		GameState.message.emit("You spilled the chai!", "warn")
		_finish(false)


func _finish(won: bool) -> void:
	if not active:
		return
	active = false
	info.status = "won" if won else "lost"
	var rv: Dictionary = info.rival
	player.damage_scale = 1.0
	player.set_physics_process(true)
	for r in _rivals:
		if is_instance_valid(r):
			r.queue_free()
	_rivals.clear()
	_drivers.clear()
	_gate.visible = false
	_next_gate.visible = false
	Audio.music("")
	if won:
		Audio.play("win")
		Audio.play("cheer", -6.0)
		var first := not GameState.rivals_beaten.has(rv.id)
		var reward := int(rv.get("reward", 5000)) if first else int(int(rv.get("reward", 5000)) * 0.35)
		reward = int(reward * (1.0 + GameState.addon_sum("race_bonus")))
		GameState.add_cash(reward, "Beat %s" % rv.name)
		GameState.add_reputation(int(20 + reward / 1000) if first else 8, "race win")
		GameState.add_xp(150 + reward / 50)
		GameState.stats.races_won += 1
		if first:
			Story.on_rival_beaten(rv.id)
	else:
		Audio.play("lose")
		GameState.add_reputation(-3)
		GameState.stats.races_lost += 1
		GameState.message.emit("Lost to %s. Rematch any time." % rv.name, "race")
	race_ended.emit(won, info)
	SaveSystem.autosave()
	refresh_markers()


func abandon() -> void:
	if active:
		_finish(false)
