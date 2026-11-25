class_name FareManager
extends Node3D
## Passengers: people wave from the kerb, hop in when you stop beside them,
## chat on the way, and pay a fare plus a tip that depends on how you drove
## for their kind of passenger. Story escorts (Rafiq to Golconda, Deepa's
## shuttle) use the same flow with a named passenger.

signal fare_changed(state: Dictionary)
signal passenger_line(who: String, text: String)
signal safety_event(text: String, penalty: float)
signal ride_summary(summary: Dictionary)
signal passenger_fled(at: Vector3)

var rain_pay := 1.0       # set by the weather: rides picked up in the rain pay more
var raining := false
var city: CityBuilder
var car: Vehicle
var rng := RandomNumberGenerator.new()
var enabled := true
var hails: Array[Node3D] = []
var state := {}          # empty when no passenger
var _spawn_timer := 1.0
var _chat_timer := 0.0
var _stopped_time := 0.0
var dest_marker: Node3D
var safety: RideSafety
var _road := {}
var _road_t := 0.0
var _complain_t := 0.0
var _dish_cache := {}
var _told: Array[String] = []    # anecdotes told lately, so a story isn't retold soon
var _heard: Array[String] = []   # ride lines said lately, so chat doesn't repeat
const ANECDOTE_CHANCE := 0.35


func setup(c: CityBuilder, player: Vehicle) -> void:
	city = c
	car = player
	rng.randomize()
	car.crashed.connect(_on_crash)
	dest_marker = _beam(Color("#f2c230"), 30.0)
	dest_marker.visible = false
	dest_marker.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(dest_marker)


func _beam(col: Color, h: float) -> Node3D:
	var n := Node3D.new()
	# a soft additive beam and a glowing ring on the ground: they read as
	# light at night instead of a flat coloured pillar and disc
	var m := Paint.part(n, Paint.cyl(1.4, 1.4, h, 16), Paint.beam(col), Vector3(0, h * 0.5, 0))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane := PlaneMesh.new()
	plane.size = Vector2(12.0, 12.0)
	var ring := Paint.part(n, plane, Paint.ground_ring(col), Vector3(0, 0.12, 0))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## The closest waving passenger, or null. Story passengers win when near.
func nearest_hail(from: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for h in hails:
		if not is_instance_valid(h):
			continue
		var d := h.global_position.distance_to(from) * (0.5 if h.has_meta("mission") else 1.0)
		if d < best_d:
			best_d = d
			best = h
	return best


func busy() -> bool:
	return not state.is_empty()


func _physics_process(delta: float) -> void:
	if car == null:
		return
	if not state.is_empty():
		_update_ride(delta)
		return
	if not enabled:
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = 4.0
		_refresh_hails()
	for h in hails:
		if not is_instance_valid(h):
			continue
		var d := car.global_position.distance_to(h.global_position)
		if d < 9.0 and absf(car.speed) < 2.5:
			_stopped_time += delta
			if _stopped_time > 0.6:
				_stopped_time = 0.0
				_board(h)
				return
		elif d < 9.0:
			pass
	if absf(car.speed) > 3.0:
		_stopped_time = 0.0


func _refresh_hails() -> void:
	for h in hails.duplicate():
		if not is_instance_valid(h) or h.global_position.distance_to(car.global_position) > 450.0:
			if is_instance_valid(h):
				h.queue_free()
			hails.erase(h)
	# story escorts first
	for m in Story.active_missions():
		if m.type != "escort":
			continue
		var exists := false
		for h in hails:
			if h.get_meta("mission", "") == m.id:
				exists = true
		if exists:
			continue
		var d := DataDB.district(m.from)
		if d.is_empty():
			continue
		var c := Vector3(float(d.center[0]) * city.S, 0, float(d.center[1]) * city.S)
		var id := city.net.nearest(c + Vector3(30, 0, 30), 300.0)
		if id >= 0:
			_make_hail(id, {"mission": m.id, "type": "elderly", "name": _escort_name(m.id), "to": m.to, "time": float(m.get("time", 240))})
	_maybe_regular()
	var normal := 0
	for h in hails:
		if h.get_meta("mission", "") == "" and not h.has_meta("regular"):
			normal += 1
	# hotspots (rush hour at HITEC City, dinner in Banjara Hills) have more people waving
	var here := city.district_at(car.global_position)
	var busy_here := DataDB.hotspot_pay(String(here.get("id", "")), GameState.time_of_day) > 1.0
	if normal >= (5 if busy_here else 3):
		return
	var ang := rng.randf() * TAU
	var spot := car.global_position + Vector3(cos(ang), 0, sin(ang)) * rng.randf_range(80.0, 260.0)
	var nid := city.net.nearest(spot, 120.0)
	if nid < 0 or city.net.points[nid].y > 1.0:
		return
	var district := city.district_at(city.net.points[nid])
	_make_hail(nid, {"type": _pick_type(district.get("id", ""))})


## The regular due next here, or {}: someone Sameer is getting to know ride
## by ride, who waves from their home area once a day at most.
func regular_due(district_id: String) -> Dictionary:
	for r in DataDB.passengers.get("regulars", []):
		if String(r.get("home", "")) != district_id:
			continue
		var done := regular_rides(String(r.id))
		if done >= Array(r.get("rides", [])).size():
			continue
		if GameState.fares_completed < int(r.get("after_fares", 0)):
			continue
		var met = GameState.regulars.get(String(r.id), {})
		if met is Dictionary and int(met.get("day", -1)) == GameState.day:
			continue
		return r
	return {}


## How many of a regular's rides are done.
static func regular_rides(id: String) -> int:
	var met = GameState.regulars.get(id, {})
	return int(met.get("rides", 0)) if met is Dictionary else 0


func _maybe_regular() -> void:
	for h in hails:
		if is_instance_valid(h) and h.has_meta("regular"):
			return
	var here := city.district_at(car.global_position)
	var r := regular_due(String(here.get("id", "")))
	if r.is_empty() or rng.randf() > 0.3:
		return
	for h in hails:
		if is_instance_valid(h) and h.get_meta("name", "") == r.name:
			return   # already here for a story mission
	var ang := rng.randf() * TAU
	var nid := city.net.nearest(car.global_position + Vector3(cos(ang), 0, sin(ang)) * rng.randf_range(60.0, 160.0), 120.0)
	if nid < 0 or city.net.points[nid].y > 1.0:
		return
	_make_hail(nid, {"regular": String(r.id), "type": String(r.type), "name": String(r.name)})
	GameState.message.emit("%s is waving from the kerb up ahead." % r.name, "info")


func _escort_name(mission_id: String) -> String:
	match mission_id:
		"m_golconda_ride": return "Ustad Rafiq"
		"m_deepa_shuttle": return "Deepa"
		"m_garage_fire": return "Imran"
		"m_naidu_ride": return "Inspector Naidu"
	return "Passenger"


func _pick_type(district_id: String) -> String:
	var types: Dictionary = DataDB.passengers.get("types", {})
	var pool := []
	for k in types:
		var w := 1.0
		if district_id in types[k].get("districts", []):
			w = 4.0
		if k == "vip":
			w *= 0.3 if GameState.chapter >= 3 else 0.0
		# premium passengers book through the app only for well-rated drivers
		var rating := GameState.driver_rating()
		if k in ["vip", "business"] and rating < 4.0:
			w *= 0.2
		elif k in ["family", "elderly", "tourist"] and rating < 3.0:
			w *= 0.5
		# people new to the city turn up everywhere, not just in their district
		if types[k].get("newcomer", false):
			w = maxf(w, 1.5)
		# biryani rush: families and food vloggers head out for dinner together
		if k in ["family", "food_vlogger"] and biryani_rush(district_id):
			w *= 3.0
		for i in int(w * 2):
			pool.append(k)
	if pool.is_empty():
		return "office_worker"
	return pool[rng.randi() % pool.size()]


## True while a biryani rush hotspot is on in this district.
static func biryani_rush(district_id: String) -> bool:
	for h in DataDB.hotspots_at(GameState.time_of_day):
		if h.get("biryani", false) and h.district == district_id:
			return true
	return false


func _make_hail(node_id: int, meta: Dictionary) -> void:
	var p := city.net.points[node_id]
	var nbs := city.net.neighbours(node_id)
	var t := Vector3.FORWARD
	if nbs.size() > 0:
		t = city.net.points[nbs[0]] - p
		t.y = 0
		t = t.normalized()
	var left := Vector3(t.z, 0, -t.x)
	var pos := p + left * (city.net.widths[node_id] * 0.5 + 1.5)
	var n := Node3D.new()
	n.position = pos
	var gold := meta.has("mission")
	var col := Color("#f2c230") if gold else (Color("#b07cf0") if meta.has("regular") else Color("#7fd0c8"))
	# a gouache-painted figure with a raised, waving arm
	var cloth := Paint.gouache(Color.from_hsv(rng.randf(), 0.5, 0.75))
	var skin := Paint.gouache(Color("#a87452"))
	Paint.part(n, Paint.cyl(0.25, 0.3, 1.0, 8), cloth, Vector3(0, 0.9, 0))
	Paint.part(n, Paint.cyl(0.12, 0.12, 0.8, 6), Paint.gouache(Color("#3a3240")), Vector3(0, 0.4, 0))
	Paint.part(n, Paint.sphere(0.18), skin, Vector3(0, 1.6, 0))
	var arm := Paint.part(n, Paint.cyl(0.06, 0.06, 0.6, 6), cloth, Vector3(0.3, 1.6, 0), Vector3(0, 0, -0.5))
	arm.name = "Arm"
	arm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var beam := _beam(col, 22.0 if gold else (14.0 if meta.has("regular") else 8.0))
	n.add_child(beam)
	for k in meta:
		n.set_meta(k, meta[k])
	add_child(n)
	hails.append(n)


func _process(_delta: float) -> void:
	for h in hails:
		if is_instance_valid(h):
			var arm := h.get_node_or_null("Arm")
			if arm:
				arm.rotation.z = -0.5 + sin(Time.get_ticks_msec() * 0.008) * 0.5


func _board(h: Node3D) -> void:
	var type: String = h.get_meta("type", "office_worker")
	var info: Dictionary = DataDB.passengers.types.get(type, {})
	var from := h.global_position
	var dest := Vector3.ZERO
	var dest_name := ""
	var mission: String = h.get_meta("mission", "")
	var arc := _regular_ride(String(h.get_meta("regular", "")))
	if not arc.is_empty():
		var d := DataDB.district(String(arc.to))
		dest = Vector3(float(d.center[0]) * city.S, 0, float(d.center[1]) * city.S)
		dest_name = d.name
	elif mission != "":
		var d := DataDB.district(h.get_meta("to"))
		dest = Vector3(float(d.center[0]) * city.S, 0, float(d.center[1]) * city.S)
		dest_name = d.name
	else:
		var r := _pick_destination(type, from)
		dest = r[0]
		dest_name = r[1]
	var did := city.net.nearest(dest, 300.0)
	if did >= 0:
		dest = city.net.points[did]
	var dist := RoadNet.path_length(city.net.route(from, dest))
	var limit := maxf(60.0, dist / 9.0 * (1.0 + float(info.get("patience", 80)) / 300.0))
	if mission != "":
		limit = float(h.get_meta("time", 240.0))
	var given: String = h.get_meta("name", "")
	var persona := make_persona(type, info, rng, "" if given == "Passenger" else given)
	var pname: String = persona.name
	state = {"type": type, "name": pname, "persona": persona, "dest": dest, "dest_name": dest_name, "distance": dist,
		"time_left": limit, "time_total": limit, "comfort": 1.0, "mission": mission, "meter": float(DataDB.passengers.get("base_flag_fare", 40))}
	if not arc.is_empty():
		state["regular"] = String(h.get_meta("regular"))
		state["arc"] = arc
		state["arc_lines"] = Array(arc.get("ride", [])).duplicate()
	safety = RideSafety.new()
	safety.setup(String(info.get("wants", "")), float(info.get("comfort", 0.5)))
	safety.event.connect(_on_safety_event)
	safety.calm = 1.0 + GameState.addon_sum("calm")
	state["safety"] = safety.score
	state["stars"] = 5
	state["rain"] = rain_pay if mission == "" else 1.0
	state["hotspot"] = DataDB.hotspot_pay(String(city.district_at(from).get("id", "")), GameState.time_of_day) if mission == "" else 1.0
	# Ramzan: racing home for iftar, or out for the night bazaar
	var phase := DataDB.ramzan_phase(GameState.day, GameState.time_of_day) if mission == "" else ""
	if phase != "":
		state["ramzan"] = phase
		var rl: Array = DataDB.ramzan.get(phase + "_lines", [])
		if not rl.is_empty():
			_line(pname, String(rl[rng.randi() % rl.size()]))
	# a parcel of food bought for whoever got in next: they love it
	if GameState.treat != "":
		var dish: Dictionary = _dishes().get(GameState.treat, {})
		state["treat"] = String(dish.get("name", "a snack"))
		GameState.treat = ""
		_line(pname, "For me? %s! Bhai, you are too good." % state.treat)
	hails.erase(h)
	h.queue_free()
	dest_marker.global_position = dest
	dest_marker.visible = true
	Audio.play("pickup")
	GameState.message.emit(intro(persona, info), "info")
	_say("pickup")
	_chat_timer = rng.randf_range(15.0, 25.0) * float(persona.chat)
	fare_changed.emit(state)


## The next ride in a regular's story, or {}.
func _regular_ride(id: String) -> Dictionary:
	if id == "":
		return {}
	for r in DataDB.passengers.get("regulars", []):
		if String(r.id) == id:
			var rides: Array = r.get("rides", [])
			var n := regular_rides(id)
			return rides[n] if n < rides.size() else {}
	return {}


func _dishes() -> Dictionary:
	if _dish_cache.is_empty():
		var c = JSON.parse_string(FileAccess.get_file_as_string("res://data/city/hyderabad.json"))
		if c is Dictionary:
			_dish_cache = c.get("dishes", {})
	return _dish_cache


func _pick_destination(type: String, from: Vector3) -> Array:
	var info: Dictionary = DataDB.passengers.types.get(type, {})
	var wants: String = info.get("wants", "")
	var candidates := []
	if wants == "landmarks":
		for lm in city.landmarks:
			candidates.append([city.landmarks[lm], lm.replace("_", " ").capitalize()])
	elif wants == "food_spots":
		for s in city.services_of("food"):
			candidates.append([s.pos, s.name])
	else:
		for d in city.districts:
			if d.id in info.get("districts", []) or rng.randf() < 0.3:
				var off: Vector3 = Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5)) * d.radius
				candidates.append([d.center + off, d.name])
	candidates = candidates.filter(func(c): return c[0].distance_to(from) > 350.0 and c[0].distance_to(from) < 2400.0)
	if candidates.is_empty():
		var any: Dictionary = city.districts[rng.randi() % city.districts.size()]
		return [any.center, any.name]
	return candidates[rng.randi() % candidates.size()]


func _update_ride(delta: float) -> void:
	state.time_left -= delta
	var info: Dictionary = DataDB.passengers.types.get(state.type, {})
	var comfort_k := float(info.get("comfort", 0.5)) * float(state.get("persona", {}).get("comfort", 1.0))
	# rough driving annoys sensitive passengers
	var lat := car.angular_velocity.y * car.speed
	var soft := 1.0 - clampf(GameState.addon_sum("comfort"), 0.0, 0.6)   # seat covers
	if absf(lat) > 9.0:
		state.comfort = maxf(0.0, state.comfort - delta * 0.08 * comfort_k * soft)
	if info.get("wants", "") in ["gentle", "smooth", "safe"] and car.speed_kmh > 75.0:
		state.comfort = maxf(0.0, state.comfort - delta * 0.04 * soft)
	_road_t -= delta
	if _road_t <= 0.0:
		_road_t = 0.2
		_road = city.net.road_info(car.global_position)
	_complain_t -= delta
	safety.update(car, _road, delta)
	state["safety"] = safety.score
	state["stars"] = safety.stars()
	state["limit"] = safety.limit
	state["over_limit"] = safety.over_limit
	state["wrong_side"] = safety.wrong_side
	var km := RoadNet.path_length(PackedVector3Array([state.dest, car.global_position])) / 1000.0
	state["remaining_km"] = km
	_chat_timer -= delta
	if _chat_timer <= 0.0:
		_chat_timer = rng.randf_range(20.0, 35.0) * float(state.get("persona", {}).get("chat", 1.0))
		_say("ride")
	if car.global_position.distance_to(state.dest) < 12.0 and absf(car.speed) < 3.0:
		_arrive()
		return
	fare_changed.emit(state)


func _on_crash(strength: float, _other: Node) -> void:
	if state.is_empty() or strength < 5.0:
		return
	var info: Dictionary = DataDB.passengers.types.get(state.type, {})
	state.comfort = maxf(0.0, state.comfort - strength * 0.02 * (0.5 + float(info.get("comfort", 0.5))))
	if safety:
		safety.on_crash(strength)
	# a serious smash: the passenger has had enough and bolts without paying
	var serious: float = {"easy": 22.0, "medium": 17.0, "hard": 13.0}.get(GameState.difficulty, 17.0)
	if strength >= serious and state.mission == "":
		_bail()
		return
	if rng.randf() < 0.5:
		_line(state.name, ["Arre! Careful!", "Bhai, slowly!", "My back!", "Are you trying to kill me?"][rng.randi() % 4])
		_complain_t = 6.0


func _bail() -> void:
	var who: String = state.name
	_line(who, ["That's it, I'm getting out! Keep your fare!", "Ya Allah! Let me out, let me OUT!", "I'm walking. Don't follow me!"][rng.randi() % 3])
	Audio.play("door_slam")
	GameState.add_ride_rating(1)
	GameState.add_reputation(-2, "%s fled after the crash" % who)
	ride_summary.emit({"name": who, "dest": state.dest_name, "base": 0, "safety_bonus": 0, "tip": 0, "total": 0,
		"stars": 1, "safety": 0, "on_time": false, "worst": "crashing", "rating": GameState.driver_rating(), "fled": true})
	passenger_fled.emit(car.global_position)
	state = {}
	safety = null
	dest_marker.visible = false
	fare_changed.emit(state)


## Someone on foot got hit with a passenger aboard. A real hit at speed and
## most passengers want out right there.
func on_pedestrian(info: Dictionary) -> void:
	if state.is_empty() or safety == null:
		return
	var kmh: float = info.get("kmh", 0.0)
	var severe: bool = info.get("severe", false)
	safety.on_pedestrian(kmh, severe)
	if severe and state.mission == "" and (kmh > 28.0 or rng.randf() < 0.4):
		_bail()
	elif rng.randf() < 0.7:
		_line(state.name, ["Stop! You hit someone!", "Ya Allah! Is he OK?!", "Bhai, what are you doing?!", "I'm reporting this ride!"][rng.randi() % 4])
		_complain_t = 6.0


## Road hazards report here (potholes, speed breakers, puddles).
func on_hazard(kind: String, kmh: float) -> void:
	if state.is_empty() or safety == null:
		return
	safety.on_hazard(kind, kmh)


func _on_safety_event(kind: String, penalty: float, text: String) -> void:
	safety_event.emit(text, penalty)
	if _complain_t > 0.0 or penalty < 2.0:
		return
	var lines: Array = DataDB.passengers.get("safety_lines", {}).get(kind, [])
	if lines.is_empty() or rng.randf() > 0.6:
		return
	_complain_t = 8.0
	_line(state.get("name", "Passenger"), lines[rng.randi() % lines.size()])


## The passenger remarks on a city event the taxi is passing.
func remark(kind: String) -> void:
	if state.is_empty():
		return
	var lines: Array = DataDB.passengers.get("event_lines", {}).get(kind, [])
	if lines.is_empty():
		return
	_line(String(state.get("name", "Passenger")), String(lines[rng.randi() % lines.size()]))


func _arrive() -> void:
	var info: Dictionary = DataDB.passengers.types.get(state.type, {})
	var per_km := float(DataDB.passengers.get("base_fare_per_km", 22))
	var base: float = float(DataDB.passengers.get("base_flag_fare", 40)) + state.distance / 1000.0 * per_km * float(info.get("pay", 1.0))
	base *= float(state.get("hotspot", 1.0)) * float(state.get("rain", 1.0))
	var on_time: bool = state.time_left > 0.0
	var mult: float = safety.fare_multiplier() if safety else 1.0
	var fare: float = base * mult
	if info.get("wants", "") == "on_time" and not on_time:
		fare *= 0.7
	var tip_share: float = float(info.get("tip", 0.1)) * state.comfort * (safety.tip_factor() if safety else 1.0)
	# extras: music, roof carrier, fog lamps at night, a treat on the back seat
	var tip_k := (1.0 + GameState.addon_sum("tip")) * float(state.get("persona", {}).get("tip", 1.0))
	if GameState.time_of_day >= 19.0 or GameState.time_of_day < 6.0:
		tip_k += GameState.addon_sum("night_tip")
	if state.has("treat"):
		tip_k += 0.5
	var tip: float = base * tip_share * tip_k * (1.0 if on_time else 0.2)
	var stars: int = safety.stars() if safety else 5
	if not on_time:
		stars = maxi(1, stars - 1)
	# dropped home before the iftar azaan: a little extra to break the fast
	var iftar := 0
	if state.get("ramzan", "") == "iftar" and on_time and DataDB.ramzan_phase(GameState.day, GameState.time_of_day) == "iftar":
		iftar = int(DataDB.ramzan.get("iftar_bonus", 80))
		_line(String(state.name), String(DataDB.ramzan.get("iftar_thanks", "Shukriya, bhai!")))
	var total := int(round(fare + tip)) + iftar
	var summary := {"name": state.name, "dest": state.dest_name, "base": int(round(base)), "safety_bonus": int(round(base * mult - base)),
		"tip": int(round(tip)), "total": total, "stars": stars, "safety": int(safety.score if safety else 100.0),
		"on_time": on_time, "worst": safety.worst() if safety else "", "hotspot": float(state.get("hotspot", 1.0)), "rain": float(state.get("rain", 1.0)), "iftar": iftar}
	_say("drop")
	if state.has("regular"):
		var rid := String(state.regular)
		var n := regular_rides(rid) + 1
		GameState.regulars[rid] = {"rides": n, "day": GameState.day}
		GameState.add_reputation(2)
		var total_rides := 0
		for r in DataDB.passengers.get("regulars", []):
			if String(r.id) == rid:
				total_rides = Array(r.get("rides", [])).size()
		GameState.message.emit("%s: ride %d of %d together" % [state.name, n, total_rides] if n < total_rides else "%s's story is complete. They'll remember you." % state.name, "rep")
	Audio.play("cash")
	GameState.add_cash(total, "Fare from %s%s" % [state.name, " + tip" if tip > 1.0 else ""])
	GameState.fares_completed += 1
	GameState.add_ride_rating(stars)
	summary["rating"] = GameState.driver_rating()
	GameState.add_xp(int((30 + state.distance / 40.0) * (0.6 + 0.1 * stars)))
	GameState.add_reputation(1 if stars >= 4 else 0)
	var mission: String = state.mission
	state = {}
	safety = null
	dest_marker.visible = false
	fare_changed.emit(state)
	ride_summary.emit(summary)
	Story.report("fare")
	if mission != "":
		Story.report("escort:" + mission)


func cancel() -> void:
	if state.is_empty():
		return
	_line(state.name, "Stop here, I'll walk!")
	state = {}
	safety = null
	dest_marker.visible = false
	fare_changed.emit(state)


## A personal name for passengers who carry a names list, e.g. "Anjali (from Kochi)".
static func passenger_name(info: Dictionary, r: RandomNumberGenerator) -> String:
	var names: Array = info.get("names", [])
	var label: String = info.get("name", "Passenger")
	if names.is_empty():
		return label
	var n: String = names[r.randi() % names.size()]
	var from: String = info.get("from", "")
	return "%s (from %s)" % [n, from] if from != "" else "%s (%s)" % [n, label]


## Splits a "question||Sameer's answer" chat line into its two halves.
## A regular's own lines, in order. Returns false once they have said all
## they came to say on this ride (then they chat like anyone else).
func _say_arc(kind: String) -> bool:
	var text := ""
	if kind == "pickup" or kind == "drop":
		text = String(state.arc.get(kind, ""))
	elif kind == "ride" and not Array(state.arc_lines).is_empty():
		text = String(state.arc_lines.pop_front())
	if text == "":
		return kind == "ride" and rng.randf() < 0.5   # quieter once the story is told
	var who: String = state.get("name", "Passenger")
	var parts := split_line(text)
	_line(who, parts[0])
	if parts.size() > 1:
		var answer := parts[1]
		get_tree().create_timer(3.2).timeout.connect(func():
			if not state.is_empty() and state.get("name", "") == who:
				_line("Sameer", answer))
	return true


## A line from the list that hasn't been said lately (remembering the last
## `keep`), so a long ride doesn't hear the same thing twice.
func _fresh(lines: Array, recent: Array[String], keep: int) -> String:
	var pool := lines.filter(func(l): return not recent.has(String(l)))
	if pool.is_empty():
		pool = lines
	var pick := String(pool[rng.randi() % pool.size()])
	recent.append(pick)
	while recent.size() > keep:
		recent.pop_front()
	return pick


## Tell a little true story about the part of town the taxi is in: either
## the passenger asks and Sameer answers, or Sameer tells it and the passenger
## reacts. Returns false when there is nothing new to tell here.
func tell_anecdote() -> bool:
	if state.is_empty() or city == null or car == null:
		return false
	var here := city.district_at(car.global_position)
	if here.is_empty():
		return false
	var lines: Array = DataDB.anecdotes.get(String(here.id), [])
	var fresh := lines.filter(func(l): return not _told.has(String(l)))
	if fresh.is_empty():
		return false
	var pick := String(fresh[rng.randi() % fresh.size()])
	_told.append(pick)
	while _told.size() > 40:
		_told.pop_front()
	var who: String = state.get("name", "Passenger")
	if pick.begins_with("Sameer: "):
		_line("Sameer", pick.substr(8))
		var re: Array = DataDB.anecdotes.get("_reactions", [])
		if not re.is_empty() and rng.randf() < 0.7:
			var r := String(re[rng.randi() % re.size()])
			get_tree().create_timer(3.4).timeout.connect(func():
				if not state.is_empty() and state.get("name", "") == who:
					_line(who, r))
		return true
	var parts := split_line(pick)
	_line(who, parts[0])
	if parts.size() > 1:
		var answer := parts[1]
		get_tree().create_timer(3.2).timeout.connect(func():
			if not state.is_empty() and state.get("name", "") == who:
				_line("Sameer", answer))
	return true


static func split_line(line: String) -> PackedStringArray:
	var parts := line.split("||", false, 1)
	if parts.size() < 2:
		return PackedStringArray([line])
	return parts


## A spoken line: shown on screen and, with voices on, read out in the
## speaker's own voice (the passenger's, or Sameer's).
func _line(who: String, text: String) -> void:
	passenger_line.emit(who, text)
	if who == "Sameer":
		Voice.speak(text, Voice.sameer())
	elif not state.is_empty() and state.has("persona"):
		Voice.speak(text, state.persona.voice)


## Who got in: a name, gender, age and mood for this passenger. The mood
## changes how much they talk, how rough driving bothers them and the tip.
static func make_persona(type: String, info: Dictionary, r: RandomNumberGenerator, given_name := "") -> Dictionary:
	var who: Dictionary = DataDB.personas.get("who", {}).get(type, {"female": 0.5, "age": [25, 50], "moods": ["chatty", "quiet"]})
	var female: bool = r.randf() < float(who.get("female", 0.5))
	var ages: Array = who.get("age", [25, 50])
	var age := r.randi_range(int(ages[0]), int(ages[1]))
	var moods: Array = who.get("moods", ["quiet"])
	var mood_id: String = moods[r.randi() % moods.size()]
	var known: Array = DataDB.personas.get("known", {}).get(given_name, [])
	if known.size() == 3:
		female = bool(known[0])
		age = int(known[1])
		mood_id = String(known[2])
	var mood: Dictionary = DataDB.personas.get("moods", {}).get(mood_id, {})
	var name := given_name
	if name == "":
		if not info.get("names", []).is_empty():
			name = passenger_name(info, r)
		else:
			var band := "young" if age < 30 else ("elder" if age >= 60 else "adult")
			var pool: Array = DataDB.personas.get("names", {}).get(("f_" if female else "m_") + band, [])
			name = pool[r.randi() % pool.size()] if not pool.is_empty() else String(info.get("name", "Passenger"))
	return {"name": name, "female": female, "age": age, "mood": mood_id, "mood_label": String(mood.get("label", mood_id)),
		"chat": float(mood.get("chat", 1.0)), "comfort": float(mood.get("comfort", 1.0)), "tip": float(mood.get("tip", 1.0)),
		"voice": Voice.profile(female, age, float(mood.get("rate", 1.0)), r.randi())}


## One-line introduction for the pickup toast: "Priya, 27 · Office worker · on a call".
static func intro(p: Dictionary, info: Dictionary) -> String:
	return "%s, %d · %s · %s" % [String(p.name).get_slice(" (", 0), int(p.age), String(info.get("name", "Passenger")), p.mood_label]


func _say(kind: String) -> void:
	if state.has("arc") and _say_arc(kind):
		return
	var info: Dictionary = DataDB.passengers.types.get(state.get("type", ""), {})
	var lines: Array = info.get("lines", {}).get(kind, [])
	if kind == "ride" and raining and rng.randf() < 0.3:
		var wl: Array = DataDB.personas.get("weather", {}).get("rain", [])
		if not wl.is_empty():
			_line(state.get("name", "Passenger"), String(wl[rng.randi() % wl.size()]))
			return
	if kind == "ride" and state.has("persona") and rng.randf() < 0.45:
		var ml: Array = DataDB.personas.get("moods", {}).get(String(state.persona.mood), {}).get("lines", [])
		if not ml.is_empty():
			lines = ml
	if kind == "ride" and rng.randf() < ANECDOTE_CHANCE and tell_anecdote():
		return
	if lines.is_empty():
		return
	var who: String = state.get("name", "Passenger")
	var parts := split_line(_fresh(lines, _heard, 12))
	_line(who, parts[0])
	if parts.size() > 1:
		# Sameer answers newcomers' questions about the city a moment later
		var answer := parts[1]
		get_tree().create_timer(3.2).timeout.connect(func():
			if not state.is_empty() and state.get("name", "") == who:
				_line("Sameer", answer))
