class_name PoliceManager
extends Node3D
## Hyderabad traffic police and patrols, GTA style but desi.
##
## - Traffic constables in khaki and white stand on painted podiums at busy
##   junctions. Blow past one well over the limit and they whistle and radio
##   it in. Knock one over and the whole city hears about it.
## - Wanted level, 0 to 5 police caps. Heat comes from running people over,
##   speeding past cops, ramming police jeeps and reckless chases. It cools
##   off on its own once you drive clean and nobody is chasing you.
## - Patrol jeeps (and interceptors from 3 caps up) chase with sirens and
##   flashing bars, steering for the taxi.
## - Caught: stay slow beside a police car for 3 seconds and you are stopped.
##   You pay a challan (fine), the heat clears. Never a game over.
## - Evaded: get far enough away for long enough and you lose them, which
##   earns street cred.

signal wanted_changed(level: float, state: String)
signal busted(fine: int)
signal evaded(cred: int)
signal officer_line(who: String, text: String)

var officer := {}   # the officer leading the current chase (see data/passengers/personas.json)

var city: CityBuilder
var player: Vehicle
var wanted := 0.0                 # 0..5
var enabled := true
var cops: Array[Vehicle] = []     # chasing cars
var constables: Array = []        # [{node, pos, id, cd}]
var rng := RandomNumberGenerator.new()
var _since_offence := 99.0
var _caught_t := 0.0
var _lost_t := 0.0
var _route_t := 0.0
var _spawn_t := 0.0
var _const_t := 0.0
var _flash_t := 0.0
var _siren_t := 0.0
var _flash := false
var _drivers: Array[AIDriver] = []

const MAX_WANTED := 5.0
const CATCH_DIST := 8.0
const CATCH_TIME := 3.0
const LOSE_DIST := 210.0
const LOSE_TIME := 10.0
const CONSTABLE_RANGE := 260.0


func setup(c: CityBuilder, p: Vehicle) -> void:
	city = c
	player = p
	rng.randomize()
	# old heat cools a lot between sessions
	wanted = clampf(float(GameState.police_heat.get("wanted", 0.0)) * 0.4, 0.0, MAX_WANTED)
	if wanted < 0.6:
		wanted = 0.0


func diff_k() -> float:
	return {"easy": 0.6, "medium": 1.0, "hard": 1.4}.get(GameState.difficulty, 1.0)


func level() -> int:
	return int(ceil(wanted - 0.05)) if wanted > 0.05 else 0


func chasing() -> bool:
	return not cops.is_empty()


## Raise the heat. `amount` is in caps (1.0 = one star).
func add_heat(amount: float, reason: String) -> void:
	if not enabled:
		return
	var before := level()
	wanted = clampf(wanted + amount * diff_k(), 0.0, MAX_WANTED)
	_since_offence = 0.0
	_lost_t = 0.0
	if level() > before:
		GameState.message.emit("Wanted %s  ·  %s" % ["★".repeat(level()), reason], "warn")
		if before == 0:
			Audio.play("whistle")
	_emit()


func clear_heat() -> void:
	wanted = 0.0
	_dismiss_all()
	_emit()


func _emit() -> void:
	var st := ""
	if wanted > 0.05:
		st = "chase" if chasing() else "wanted"
		if _lost_t > 0.5:
			st = "losing"
	GameState.police_heat["wanted"] = wanted
	wanted_changed.emit(wanted, st)


# ------------------------------------------------------------------ hooks from the world

func on_pedestrian_hit(info: Dictionary) -> void:
	if info.get("severe", false):
		add_heat(1.4 if float(info.kmh) > 35.0 else 1.0, "hit a pedestrian")
	else:
		add_heat(0.25, "bumped a pedestrian")


func on_player_crash(strength: float, other: Node) -> void:
	if other is Vehicle and other in cops:
		add_heat(0.7 if strength > 6.0 else 0.3, "rammed a police car")


func is_cop(n: Node) -> bool:
	return n is Vehicle and n in cops


# ------------------------------------------------------------------ loop

func _physics_process(delta: float) -> void:
	if not enabled or player == null or city == null:
		return
	_since_offence += delta
	_flash_t += delta
	if _flash_t > 0.22:
		_flash_t = 0.0
		_flash = not _flash
		for c in cops:
			_lights(c, _flash)
	_update_constables(delta)
	if wanted <= 0.05:
		if not cops.is_empty():
			_dismiss_all()
		return
	# heat cools only when you are not being chased and haven't offended lately
	var nearest := _nearest_cop_dist()
	if _since_offence > 12.0 and (cops.is_empty() or nearest > 120.0):
		wanted = maxf(0.0, wanted - delta * 0.06)
		if wanted <= 0.05:
			wanted = 0.0
			GameState.message.emit("The police have lost interest.", "info")
			_dismiss_all()
			_emit()
			return
	_spawn_t -= delta
	var want_cops := clampi(level(), 1, 4) if GameState.difficulty != "easy" else clampi(level(), 1, 2)
	if _spawn_t <= 0.0 and cops.size() < want_cops:
		# a random spot can miss the road (lake, flyover): try again shortly
		_spawn_t = 4.0 if _spawn_cop() else 0.3
	_route_t -= delta
	if _route_t <= 0.0:
		_route_t = 1.5
		for i in cops.size():
			_drivers[i].path = _chase_path(cops[i])
			_drivers[i].index = 0
			_drivers[i].finished = false
	# siren for the closest car
	_siren_t -= delta
	if _siren_t <= 0.0 and nearest < 160.0:
		_siren_t = 1.95
		var c := _nearest_cop()
		if c:
			Audio.play_at("siren", c, -4.0 - nearest / 30.0)
	# caught: slow, and a police car right beside you
	if nearest < CATCH_DIST and player.speed_kmh < 12.0:
		_caught_t += delta
		if _caught_t >= CATCH_TIME:
			_bust()
			return
	else:
		_caught_t = maxf(0.0, _caught_t - delta * 2.0)
	# evaded: far from every car for long enough
	if not cops.is_empty() and nearest > LOSE_DIST:
		_lost_t += delta
		if _lost_t >= LOSE_TIME:
			_evade()
			return
	else:
		_lost_t = maxf(0.0, _lost_t - delta)
	# despawn cars that fell far behind or got stuck off the map
	for i in range(cops.size() - 1, -1, -1):
		var c := cops[i]
		if c.global_position.distance_to(player.global_position) > 420.0 or c.global_position.y < -20.0:
			_remove_cop(i)
	_emit()


func caught_progress() -> float:
	return clampf(_caught_t / CATCH_TIME, 0.0, 1.0)


func lose_progress() -> float:
	return clampf(_lost_t / LOSE_TIME, 0.0, 1.0)


func _nearest_cop() -> Vehicle:
	var best: Vehicle = null
	var bd := INF
	for c in cops:
		var d := c.global_position.distance_to(player.global_position)
		if d < bd:
			bd = d
			best = c
	return best


func _nearest_cop_dist() -> float:
	var c := _nearest_cop()
	return c.global_position.distance_to(player.global_position) if c else INF


func _chase_path(c: Vehicle) -> PackedVector3Array:
	var path := city.net.route(c.global_position, player.global_position)
	if path.size() < 2:
		path = PackedVector3Array([c.global_position, player.global_position])
	path.append(player.global_position)
	return path


func _spawn_cop() -> bool:
	# come from behind or the side, out of sight, on a ground-level road
	var p := player.global_position
	var back := player.global_transform.basis.z
	back.y = 0
	var ang := atan2(back.x, back.z) + rng.randf_range(-1.2, 1.2)
	var spot := p + Vector3(sin(ang), 0, cos(ang)) * rng.randf_range(110.0, 170.0)
	var id := city.net.nearest(spot, 80.0)
	if id < 0 or city.net.points[id].y > 0.5 or city.in_lake(city.net.points[id]):
		return false
	var pos := city.net.points[id]
	if pos.distance_to(p) < 70.0:
		return false
	var interceptor := level() >= 3 and rng.randf() < 0.6
	var c := Vehicle.new()
	c.name = "Police"
	c.collision_layer = 2
	c.collision_mask = 1 | 2
	add_child(c)
	c.setup("police_interceptor" if interceptor else "police_jeep")
	c.hazards = city.hazards
	c.power_scale = {"easy": 0.85, "medium": 0.98, "hard": 1.08}.get(GameState.difficulty, 1.0)
	var dir := (p - pos)
	dir.y = 0
	c.place(pos + Vector3(0, 0.8, 0), dir.normalized())
	var ai := AIDriver.new()
	ai.car = c
	ai.personality = "aggressive"
	ai.skill = 0.8 + 0.05 * level()
	ai.chase_target = player
	c.add_child(ai)
	ai.path = _chase_path(c)
	cops.append(c)
	_drivers.append(ai)
	if cops.size() == 1:
		GameState.message.emit("Police on your tail! Lose them or pull over.", "warn")
		var list: Array = DataDB.personas.get("police", {}).get("officers", [])
		if not list.is_empty():
			officer = list[randi() % list.size()]
			officer_say("start")
	return true


func _lights(c: Vehicle, phase: bool) -> void:
	if not is_instance_valid(c) or c.visual == null:
		return
	var r := c.visual.get_node_or_null("LightRed")
	var b := c.visual.get_node_or_null("LightBlue")
	if r:
		r.visible = phase
	if b:
		b.visible = not phase


func _remove_cop(i: int) -> void:
	if is_instance_valid(cops[i]):
		cops[i].queue_free()
	cops.remove_at(i)
	_drivers.remove_at(i)


func _dismiss_all() -> void:
	for i in range(cops.size() - 1, -1, -1):
		_remove_cop(i)
	_caught_t = 0.0
	_lost_t = 0.0


func _bust() -> void:
	var lvl := level()
	var fine := int(round((400 + 600 * lvl) * {"easy": 0.6, "medium": 1.0, "hard": 1.5}.get(GameState.difficulty, 1.0) / 50.0)) * 50
	fine = mini(fine, maxi(GameState.cash, 0))
	if fine > 0:
		GameState.add_cash(-fine, "Challan paid to the traffic police")
	GameState.add_reputation(-1, "Pulled over by the police")
	Audio.play("whistle")
	officer_say("caught")
	busted.emit(fine)
	clear_heat()


func _evade() -> void:
	var cred := 1 + level()
	GameState.add_reputation(cred, "Lost the police")
	Audio.play("win", -6.0)
	officer_say("lost")
	evaded.emit(cred)
	clear_heat()


# ------------------------------------------------------------------ traffic constables

func _update_constables(delta: float) -> void:
	_const_t -= delta
	if _const_t <= 0.0:
		_const_t = 1.0
		_refresh_constables()
	var kmh := player.speed_kmh
	for k in constables:
		k.cd = maxf(0.0, float(k.cd) - delta)
		var fig: Node3D = k.node
		var d: float = player.global_position.distance_to(k.pos)
		# directing traffic: one arm waves, then points at you if you come close
		var arm: Node3D = fig.get_node("ArmR")
		if d < 30.0:
			fig.look_at(Vector3(player.global_position.x, fig.global_position.y, player.global_position.z), Vector3.UP, true)
			arm.rotation.x = -1.5
		else:
			arm.rotation.x = -1.3 + sin(Time.get_ticks_msec() * 0.004 + float(k.id)) * 0.9
		if d < 22.0 and k.cd <= 0.0:
			var lim := city.speed_limit_at(player.global_position)
			if kmh > lim * 1.35 + 5.0:
				k.cd = 8.0
				Audio.play_at("whistle", fig, 0.0)
				add_heat(0.5 if kmh < lim * 1.8 else 1.0, "speeding past a traffic cop (%d in a %d)" % [int(kmh), lim])
		# run the constable over: a big deal, but he gets up (forgiving)
		if d < 1.6 and kmh > 8.0 and k.cd < 7.0 and not k.get("down", false):
			k.down = true
			k.cd = 10.0
			fig.rotation.x = -PI * 0.5
			Effects.burst(self, "dust", k.pos, player.linear_velocity)
			Audio.play_at("bump", fig, 0.0, 1.2)
			add_heat(2.0, "hit a traffic constable")
			var tw := fig.create_tween()
			tw.tween_interval(4.0)
			tw.tween_property(fig, "rotation:x", 0.0, 0.6)
			tw.tween_callback(func(): k.down = false)


func _refresh_constables() -> void:
	var p := player.global_position
	for k in constables.duplicate():
		if k.pos.distance_to(p) > CONSTABLE_RANGE + 60.0:
			k.root.queue_free()
			constables.erase(k)
	if constables.size() >= 3:
		return
	# junctions with three or more roads, on ground level, near the player
	for id in city.net.near_ids(p, CONSTABLE_RANGE):
		if constables.size() >= 3:
			return
		if city.net.neighbours(id).size() < 3 or city.net.points[id].y > 0.5 or city.net.district_of[id] == "":
			continue
		if city.net.points[id].distance_to(p) < 90.0:
			continue
		if hash(id) % 5 != 0:
			continue   # not every junction has a constable
		var taken := false
		for k in constables:
			if k.id == id or k.pos.distance_to(city.net.points[id]) < 120.0:
				taken = true
				break
		if not taken:
			_place_constable(id)


func _place_constable(id: int) -> void:
	var root := Node3D.new()
	var at := city.net.points[id]
	# a small painted podium with a striped umbrella, in the middle of the junction
	var off := Vector3(city.net.widths[id] * 0.5 + 0.8, 0, 0)
	root.position = at + off
	Paint.part(root, Paint.cyl(0.55, 0.6, 0.3, 10), Paint.gouache(Color("#e9e4d8"), 0.2), Vector3(0, 0.15, 0))
	Paint.part(root, Paint.cyl(0.04, 0.04, 2.3, 5), Paint.gouache(Color("#3a3240"), 0.3), Vector3(0.4, 1.3, 0))
	var umb := Paint.part(root, Paint.cyl(0.02, 0.95, 0.35, 8), Paint.gouache(Color("#e8513a"), 0.3), Vector3(0.4, 2.45, 0))
	umb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Paint.part(root, Paint.cyl(0.96, 0.96, 0.08, 8), Paint.gouache(Color("#f4f1ea"), 0.3), Vector3(0.4, 2.26, 0))
	var fig := FigureBuilder.traffic_cop(rng)
	fig.position = Vector3(0, 0.3, 0)
	root.add_child(fig)
	add_child(root)
	constables.append({"root": root, "node": fig, "pos": root.position, "id": id, "cd": 0.0, "down": false})


## Positions for the minimap.
func marker_positions() -> Array:
	var out := []
	for c in cops:
		out.append({"pos": c.global_position, "color": Color("#e8513a") if _flash else Color("#3e6fc4"), "size": 6.0})
	for k in constables:
		out.append({"pos": k.pos, "color": Color("#b39b6a"), "size": 3.5})
	return out


## The chasing officer says one of their lines, in their own voice.
func officer_say(kind: String) -> void:
	if officer.is_empty():
		return
	var lines: Array = officer.get(kind, [])
	if lines.is_empty():
		return
	var text: String = lines[randi() % lines.size()]
	officer_line.emit(String(officer.name), text)
	Voice.speak(text, Voice.profile(bool(officer.female), int(officer.age), 1.05, hash(officer.name)))
