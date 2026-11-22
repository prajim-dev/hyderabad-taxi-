class_name PedestrianManager
extends Node3D
## People on foot: office goers, students, vendors with head baskets, burqa-clad
## shoppers, labourers, elderly walkers, kids, women in saris and tourists, in
## the mix each district would have. They walk the kerbs, jaywalk across the
## road the way Hyderabad does, and dive out of the way of a speeding taxi
## (less often on Hard).
##
## Hits are never gory. A slow nudge makes them stagger and shout. A real hit
## knocks them flat: in a race they burst into a gouache paint splat that stays
## on the road, and they get up dizzy a few seconds later. In taxi mode it is a
## serious safety event, the police take notice, and a passenger may bolt.

signal hit(info: Dictionary)   # {kmh, pos, type, label, severe: bool}

var city: CityBuilder
var player: Vehicle
var max_peds := 20
var enabled := true
var race_mode := false           # set while a race runs: hits leave paint splats
var always_dodge := false        # rush mode: everyone leaps clear
var rng := RandomNumberGenerator.new()
var peds: Array = []             # Array[Dictionary]
var _spawn_t := 0.0
var _frame := 0
var _types := {}
var _weights_by_style := {}

const SIDEWALK := 0.75           # metres beyond the road edge: the kerb side of the footpath
const DESPAWN := 190.0
const DIZZY_TIME := 4.0
# how each kind of person sounds: [female, age]
const VOICES := {"burqa_shopper": [true, 35], "sari_woman": [true, 46], "salwar_woman": [true, 28], "elderly": [false, 70],
	"sherwani_elder": [false, 66], "kid": [false, 9], "student": [false, 20], "techie": [false, 27], "chai_boy": [false, 14],
	"office_goer": [false, 34], "labourer": [false, 40], "vendor": [false, 45], "tourist": [true, 30]}
# what bystanders say when something happens in front of them
const WITNESS := ["Arre! Did you see that?", "Somebody stop that taxi!", "Oho, what a mess!", "Call the police, yaar!",
	"Bhai, are you okay?", "What driving, yaar! Unbelievable!", "Someone get his number plate!"]
static var _last_voice := -10.0


func setup(c: CityBuilder, p: Vehicle, count: int) -> void:
	city = c
	player = p
	max_peds = count
	rng.randomize()
	_types = DataDB.people.get("types", {})


func clear() -> void:
	for pd in peds:
		if is_instance_valid(pd.node):
			pd.node.queue_free()
	peds.clear()


func count_state(st: String) -> int:
	var n := 0
	for pd in peds:
		if pd.state == st:
			n += 1
	return n


## Is someone on foot in the road ahead? Traffic stops for them.
func blocking(p: Vector3, dir: Vector3, dist := 10.0) -> bool:
	for pd in peds:
		if pd.state in ["down", "flung"]:
			continue
		var d: Vector3 = pd.pos - p
		d.y = 0
		var along := d.dot(dir)
		if along > 1.0 and along < dist and absf(d.dot(Vector3(dir.z, 0, -dir.x))) < 1.8:
			return true
	return false


# ------------------------------------------------------------------ spawning

func _physics_process(delta: float) -> void:
	if not enabled or player == null or city == null or _types.is_empty():
		return
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = 0.35
		_cull()
		if peds.size() < max_peds:
			_spawn()
	var car_pos := player.global_position
	var car_vel := player.linear_velocity
	var car_x := player.global_transform
	var kmh := player.speed_kmh
	_frame += 1
	for i in peds.size():
		var pd: Dictionary = peds[i]
		# people far from the taxi only need an update every few frames
		var far: bool = pd.pos.distance_squared_to(car_pos) > 4900.0 and pd.state != "flung"
		if far:
			if (_frame + i) % 4 != 0:
				continue
			_update(pd, delta * 4.0, car_pos, car_vel, car_x, kmh)
		else:
			_update(pd, delta, car_pos, car_vel, car_x, kmh)


func _cull() -> void:
	var p := player.global_position
	for pd in peds.duplicate():
		if pd.pos.distance_to(p) > DESPAWN and pd.state != "flung":
			pd.node.queue_free()
			peds.erase(pd)


func _spawn() -> void:
	var p := player.global_position
	# mostly ahead of the car so people are there when you arrive
	var fwd := -player.global_transform.basis.z
	fwd.y = 0
	var ang: float = rng.randf() * TAU
	if rng.randf() < 0.75:
		ang = atan2(fwd.x, fwd.z) + rng.randf_range(-1.3, 1.3)
	var spot := p + Vector3(sin(ang), 0, cos(ang)) * rng.randf_range(45.0, 150.0)
	var id := city.net.nearest(spot, 60.0)
	if id < 0:
		return
	var rp := city.net.points[id]
	if rp.y > 0.5 or city.in_lake(rp) or rp.distance_to(p) < 35.0:
		return
	var nbs := city.net.neighbours(id)
	if nbs.is_empty():
		return
	var did := city.net.district_of[id]
	var style := "default"
	if did != "":
		style = String(DataDB.district(did).get("style", "default"))
	var tname := _pick_type(style)
	var def: Dictionary = _types[tname]
	var fig := FigureBuilder.person(def, rng)
	add_child(fig)
	var to := int(nbs[rng.randi() % nbs.size()])
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var pd := {
		"node": fig, "type": tname, "def": def, "state": "walk", "from": id, "to": to, "side": side,
		"pos": _kerb(id, to, side, rng.randf_range(0.0, 0.8)), "speed": float(def.get("speed", 1.3)) * rng.randf_range(0.85, 1.15),
		"t": 0.0, "phase": rng.randf() * TAU, "checked": false, "target": Vector3.ZERO, "vel": Vector3.ZERO,
		"color": _paint_color(def), "dizzy": null, "cooldown": 0.0,
	}
	pd.safe = pd.pos
	pd.target = _kerb_end(pd)
	if _blocked(pd.pos):
		fig.queue_free()     # that bit of footpath is inside a landmark
		return
	fig.position = pd.pos
	fig.reset_physics_interpolation()
	peds.append(pd)


func _pick_type(style: String) -> String:
	var total := 0.0
	var w := {}
	for k in _types:
		var ws: Dictionary = _types[k].get("weights", {})
		var v: float = float(ws.get(style, ws.get("default", 1.0)))
		w[k] = v
		total += v
	var r := rng.randf() * total
	for k in w:
		r -= float(w[k])
		if r <= 0.0:
			return k
	return _types.keys()[0]


func _paint_color(def: Dictionary) -> Color:
	var tops: Array = def.get("top", ["#e8513a"])
	var c := Color(String(tops[rng.randi() % tops.size()]))
	# a dark outfit still leaves a bright splat: it's paint, after all
	if c.get_luminance() < 0.25:
		c = Color(["#e8513a", "#c9408f", "#3e6fc4", "#f2c230"][rng.randi() % 4])
	return c


## A point on the kerb of the segment a -> b, a fraction `f` along it.
func _kerb(a: int, b: int, side: float, f: float) -> Vector3:
	var pa := city.net.points[a]
	var pb := city.net.points[b]
	var t := pb - pa
	t.y = 0
	var l := t.length()
	t = t / maxf(l, 0.01)
	var left := Vector3(t.z, 0, -t.x)
	var half := city.net.widths[a] * 0.5
	var p := pa + t * l * f + left * side * (half + SIDEWALK)
	p.y = 0.0
	return p


func _kerb_end(pd: Dictionary) -> Vector3:
	return _kerb(pd.from, pd.to, pd.side, 1.0)


# ------------------------------------------------------------------ behaviour

func _update(pd: Dictionary, delta: float, car_pos: Vector3, car_vel: Vector3, car_x: Transform3D, kmh: float) -> void:
	var fig: Node3D = pd.node
	pd.cooldown = maxf(0.0, float(pd.cooldown) - delta)
	var rel: Vector3 = pd.pos - car_pos
	rel.y = 0
	var near := rel.length_squared() < 1600.0
	match String(pd.state):
		"walk", "cross":
			_walk(pd, delta)
			if near:
				_react(pd, rel, car_vel, kmh)
		"wait":
			pd.t -= delta
			pd.phase += delta
			FigureBuilder.idle_pose(fig, float(pd.phase))
			# watch the taxi go by
			if near:
				var face := atan2(-(car_pos.x - pd.pos.x), -(car_pos.z - pd.pos.z))
				fig.rotation.y = lerp_angle(fig.rotation.y, face, minf(1.0, delta * 4.0))
			if pd.t <= 0.0:
				pd.state = "cross"
		"dive":
			# a real leap: up and sideways in a short arc, arms thrown up,
			# then a roll on landing
			pd.t -= delta
			pd.pos += pd.vel * delta
			pd.vel.x *= 1.0 - minf(1.0, delta * 2.2)
			pd.vel.z *= 1.0 - minf(1.0, delta * 2.2)
			pd.vel.y -= 16.0 * delta
			if pd.pos.y < 0.0:
				pd.pos.y = 0.0
				pd.vel.y = 0.0
			var k := clampf(float(pd.t) / 0.55, 0.0, 1.0)
			FigureBuilder.leap_pose(fig, k)
			var roll_dir := signf(pd.vel.dot(fig.global_transform.basis.x) + 0.001)
			fig.rotation.z = lerpf(fig.rotation.z, (0.7 if k > 0.3 else 0.0) * roll_dir, delta * 10.0)
			if pd.t <= 0.0:
				fig.rotation.z = 0.0
				pd.pos.y = 0.0
				FigureBuilder.leap_pose(fig, 0.0)
				pd.state = "shout"
				pd.t = 1.6
				_shout(pd)
		"shout", "stagger":
			pd.t -= delta
			# shake a fist at the taxi
			fig.look_at(Vector3(car_pos.x, fig.global_position.y, car_pos.z), Vector3.UP, true)
			var arm: Node3D = fig.get_node("ArmR")
			arm.rotation.x = -2.6 + sin(Time.get_ticks_msec() * 0.02) * 0.3
			if pd.state == "stagger":
				pd.pos += pd.vel * delta
				pd.vel *= 1.0 - minf(1.0, delta * 4.0)
			if pd.t <= 0.0:
				arm.rotation.x = 0.0
				pd.state = "walk"
				pd.checked = false
				pd.target = _kerb_end(pd)
		"flung":
			pd.vel.y -= 14.0 * delta
			pd.pos += pd.vel * delta
			fig.rotation.x = lerpf(fig.rotation.x, -PI * 0.5, delta * 6.0)
			fig.rotation.y += delta * 6.0
			FigureBuilder.flail_pose(fig, Time.get_ticks_msec() / 1000.0)
			if pd.pos.y <= 0.0 and pd.vel.y < 0.0:
				pd.pos.y = 0.0
				pd.state = "down"
				pd.t = DIZZY_TIME
				pd.vel = Vector3.ZERO
				fig.rotation.x = -PI * 0.5
				FigureBuilder.leap_pose(fig, 0.0)
				Effects.burst(self, "dust", pd.pos, Vector3.ZERO, 0.6)
				_add_dizzy(pd)
		"down":
			pd.t -= delta
			if pd.dizzy and is_instance_valid(pd.dizzy):
				pd.dizzy.rotation.y += delta * 5.0
			if pd.t <= 1.0:
				fig.rotation.x = lerpf(fig.rotation.x, 0.0, delta * 4.0)
			if pd.t <= 0.0:
				fig.rotation = Vector3(0, fig.rotation.y, 0)
				if pd.dizzy and is_instance_valid(pd.dizzy):
					pd.dizzy.queue_free()
				pd.dizzy = null
				pd.state = "stagger"
				pd.vel = Vector3.ZERO
				pd.t = 2.2
				pd.cooldown = 3.0
				_shout(pd, true)   # back on their feet and furious
				# back onto the nearest kerb
				pd.side = 1.0 if (pd.pos - city.net.points[pd.from]).dot(_left_of(pd)) > 0.0 else -1.0
	# a leap, a stagger or a fling can carry someone into a wall or pillar:
	# keep them on the last open spot instead
	if pd.state in ["dive", "stagger", "flung", "down"]:
		if _blocked(pd.pos):
			var safe: Vector3 = pd.get("safe", pd.pos)
			pd.pos = Vector3(safe.x, pd.pos.y, safe.z)
			pd.vel = Vector3(0, pd.vel.y, 0)
		else:
			pd.safe = pd.pos
	elif pd.state == "walk" or pd.state == "cross":
		pd.safe = pd.pos
	fig.position = pd.pos
	if near and rel.length_squared() < 16.0 and not pd.state in ["flung", "down"] and float(pd.cooldown) <= 0.0:
		_check_hit(pd, car_pos, car_vel, car_x, kmh)


func _left_of(pd: Dictionary) -> Vector3:
	var t: Vector3 = city.net.points[pd.to] - city.net.points[pd.from]
	t.y = 0
	t = t.normalized()
	return Vector3(t.z, 0, -t.x)


func _walk(pd: Dictionary, delta: float) -> void:
	var fig: Node3D = pd.node
	var to_t: Vector3 = pd.target - pd.pos
	to_t.y = 0
	var run := 1.6 if pd.state == "cross" else 1.0
	var step: float = float(pd.speed) * run * delta
	if to_t.length() <= step + 0.05:
		pd.pos = pd.target
		_next_leg(pd)
		return
	var dir := to_t.normalized()
	# landmark walls and pillars stand on some footpaths (the Charminar's
	# legs, gateways): look a step ahead now and then and turn back
	pd.look_t = float(pd.get("look_t", 0.0)) - delta
	if pd.look_t <= 0.0:
		pd.look_t = 0.4
		if _blocked(pd.pos + dir * 0.7):
			var f: int = pd.from
			pd.from = pd.to
			pd.to = f
			pd.target = _kerb_end(pd)
			return
	pd.pos += dir * step
	fig.rotation.y = lerp_angle(fig.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, delta * 8.0))
	pd.phase += step * 3.4 / float(pd.def.get("scale", 1.0))
	FigureBuilder.walk_pose(fig, pd.phase, 0.55 if run > 1.0 else 0.4)


func _next_leg(pd: Dictionary) -> void:
	var was_crossing: bool = pd.state == "cross"
	pd.state = "walk"
	pd.checked = false
	if was_crossing:
		pd.side = -float(pd.side)
		pd.target = _kerb_end(pd)
		return
	# at the end of a block: cross the road (often mid-block, Hyderabad style) or carry on
	var nbs := city.net.neighbours(pd.to)
	var cross_chance := 0.3
	if not nbs.is_empty() and rng.randf() > cross_chance:
		var prev: int = pd.from
		pd.from = pd.to
		var choices := []
		for nb in nbs:
			if int(nb) != prev:
				choices.append(int(nb))
		pd.to = int(choices[rng.randi() % choices.size()]) if not choices.is_empty() else prev
		if city.net.points[pd.to].y > 0.5:
			pd.to = prev
		pd.target = _kerb_end(pd)
	else:
		# step off the kerb and cross; look first unless in a hurry
		var other: Vector3 = pd.pos + _left_of(pd) * -float(pd.side) * (city.net.widths[pd.from] + SIDEWALK * 2.0)
		pd.target = other
		var careful: float = float(pd.def.get("dodge", 0.6))
		if rng.randf() < careful and _car_coming(pd.pos):
			pd.state = "wait"
			pd.t = rng.randf_range(1.0, 2.5)
		else:
			pd.state = "cross"


## Is there a wall or pillar (not the ground) at chest height here?
func _blocked(p: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var q := PhysicsPointQueryParameters3D.new()
	q.position = Vector3(p.x, 0.9, p.z)
	q.collision_mask = 1
	for hit in get_world_3d().direct_space_state.intersect_point(q, 4):
		if not String(hit.collider.name).begins_with("Ground"):
			return true
	return false


func _car_coming(p: Vector3) -> bool:
	var rel := player.global_position - p
	rel.y = 0
	return rel.length() < 30.0 and player.speed_kmh > 20.0


## Someone in the taxi's path decides, once, whether they dive clear.
func _react(pd: Dictionary, rel: Vector3, car_vel: Vector3, kmh: float) -> void:
	if pd.checked or kmh < 18.0:
		return
	var v := Vector3(car_vel.x, 0, car_vel.z)
	var speed := v.length()
	if speed < 1.0:
		return
	var dir := v / speed
	var along := rel.dot(dir)
	var lateral := rel.dot(Vector3(dir.z, 0, -dir.x))
	var tta := along / speed
	if along < 0.0 or tta > 1.4 or absf(lateral) > 2.4:
		return
	pd.checked = true
	var chance: float = float(pd.def.get("dodge", 0.6)) * {"easy": 1.25, "medium": 1.0, "hard": 0.75}.get(GameState.difficulty, 1.0)
	if always_dodge or rng.randf() < chance:
		# leap away from the car's line
		var away := Vector3(dir.z, 0, -dir.x) * (1.0 if lateral >= 0.0 else -1.0)
		pd.state = "dive"
		pd.t = 0.55
		pd.vel = away * 6.5 + Vector3(0, 3.6, 0)
		if rng.randf() < 0.5:
			Audio.play_at("whoosh", pd.node, -8.0, 1.4)
		_vocal(pd, "gasp" if rng.randf() < 0.6 else "hey", -6.0)
	else:
		# frozen like a deer in the headlights
		pd.state = "wait"
		pd.t = 1.2
		_vocal(pd, "gasp", -8.0)


func _check_hit(pd: Dictionary, car_pos: Vector3, car_vel: Vector3, car_x: Transform3D, kmh: float) -> void:
	if kmh < 5.0 or absf(pd.pos.y - car_pos.y) > 2.5:
		return
	var local: Vector3 = car_x.affine_inverse() * (pd.pos + Vector3(0, 0.6, 0))
	if absf(local.x) > 1.15 or absf(local.z) > 2.5:
		return
	var fig: Node3D = pd.node
	var severe := kmh >= 14.0
	if not severe:
		pd.state = "stagger"
		pd.t = 1.6
		pd.vel = Vector3(car_vel.x, 0, car_vel.z).normalized() * 2.5
		pd.cooldown = 2.0
		_shout(pd)
		Audio.play_at("knock", fig, -4.0, 1.3)
		_vocal(pd, "hey", -4.0)
	else:
		pd.state = "flung"
		var v := Vector3(car_vel.x, 0, car_vel.z)
		pd.vel = v * 0.55 + Vector3(0, clampf(kmh / 12.0, 2.5, 7.0), 0) + Vector3(v.z, 0, -v.x).normalized() * rng.randf_range(-1.5, 1.5)
		pd.pos.y = 0.3
		pd.cooldown = 6.0
		if race_mode:
			Effects.burst(self, "splat", pd.pos, v, clampf(kmh / 50.0, 0.8, 2.0))
			Effects.splat_decal(self, pd.pos + v.normalized() * 2.5, pd.color, clampf(kmh / 18.0, 2.0, 5.0))
			Audio.play_at("splat", fig, 0.0, rng.randf_range(0.9, 1.1))
		else:
			Effects.burst(self, "dust", pd.pos, v)
			Audio.play_at("bump", fig, 0.0, 1.2)
	if severe:
		alarm(pd.pos, 24.0, pd)
	hit.emit({"kmh": kmh, "pos": pd.pos, "type": pd.type, "label": String(pd.def.get("label", "Pedestrian")), "severe": severe})


## A non-verbal sound from this person (gasp, "ae!", laugh), pitched for
## their age and gender so a crowd never sounds like one voice.
func _vocal(pd: Dictionary, sound: String, volume_db: float) -> void:
	if not Audio.is_cached(sound) or pd.node == null:
		return
	var v: Array = VOICES.get(pd.type, [false, 35])
	var pitch := 1.0
	if bool(v[0]):
		pitch = 1.45
	if int(v[1]) < 15:
		pitch = 1.75
		if sound == "laugh":
			sound = "kid_laugh"
			pitch = 1.0
	elif int(v[1]) > 60:
		pitch *= 0.88
	Audio.play_at(sound, pd.node, volume_db, pitch * rng.randf_range(0.94, 1.06))


func _shout(pd: Dictionary, voiced := false, lines: Array = []) -> void:
	if lines.is_empty():
		lines = pd.def.get("shout", [])
	if lines.is_empty() or player == null:
		return
	if pd.pos.distance_to(player.global_position) < 25.0:
		var line: String = lines[rng.randi() % lines.size()]
		GameState.message.emit("%s: \"%s\"" % [String(pd.def.get("label", "Passer-by")), line], "info")
		# spoken too, but never two people talking over each other
		var now := Time.get_ticks_msec() * 0.001
		if voiced and now - _last_voice > 2.5:
			_last_voice = now
			var v: Array = VOICES.get(pd.type, [false, 35])
			Voice.speak(line, Voice.profile(bool(v[0]), int(v[1]), 1.15, pd.node.get_instance_id()))


## Something happened at `at` (a person knocked down, a cart smashed): people
## close by stop, turn to the taxi and shake their fists; one of them speaks up.
## Returns how many reacted.
func alarm(at: Vector3, radius := 22.0, except: Variant = null) -> int:
	var n := 0
	for pd in peds:
		if (except != null and pd == except) or not pd.state in ["walk", "wait", "cross"]:
			continue
		if pd.pos.distance_to(at) > radius:
			continue
		pd.state = "shout"
		pd.t = rng.randf_range(1.8, 3.2)
		if n == 0:
			_shout(pd, true, WITNESS)
		n += 1
	return n


func _add_dizzy(pd: Dictionary) -> void:
	var ring := Node3D.new()
	var gold := Paint.glow(Color("#f2c230"), 1.6)
	for i in 3:
		var a := TAU * i / 3.0
		Paint.part(ring, Paint.sphere(0.07, -1.0, 6), gold, Vector3(cos(a) * 0.3, 0, sin(a) * 0.3))
	add_child(ring)
	ring.position = pd.pos + Vector3(0, 0.55, 0)
	pd.dizzy = ring
