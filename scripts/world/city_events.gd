class_name CityEvents
extends Node3D
## City events that close or clog a road for a few minutes, the way
## Hyderabad's streets really fill: Ganesh and Bonalu processions dancing to
## teenmaar drums, wedding baraats with a brass band and a groom on a white
## horse, and VIP convoys that shut a stretch of road behind barricades.
##
## One event runs at a time, a few hundred metres from the taxi. The GPS
## routes around it (RoadNet.set_closed), traffic queues behind it and the
## minimap shows where it is. Driving through a crowd is rude and costs street
## cred and ride safety; waiting patiently earns a small reward. Breaking a VIP
## closure brings the police. Kinds, hours, lines and rewards live in
## data/city/events.json.

signal started(info: Dictionary)
signal ended(kind: String)
signal line(who: String, text: String)
signal offence(reason: String, heat: float)
signal rude(kmh: float, at: Vector3)
signal blessed(text: String)

var city: CityBuilder
var player: Vehicle
var traffic: TrafficManager
var rng := RandomNumberGenerator.new()
var enabled := true
var paused := false            # set by the world during races and story scenes
var crowd_scale := 1.0
var ev := {}                   # the running event, empty when none
var _next_t := 75.0
var _logic_t := 0.0
var _shout_cd := 0.0
var _voice_cd := 0.0

const STEP := 2.0              # path sample spacing, metres
const ANIM_RANGE := 150.0      # figures further than this hold still
const MUSIC_RANGE := 110.0     # inside this the area tune steps aside for the band
const COLORS := {"procession": Color("#e05ab0"), "baraat": Color("#e05ab0"), "convoy": Color("#ff4d4d")}
const SKIN := ["#8c5c3e", "#a87452", "#6b4430", "#c48a62"]


func setup(c: CityBuilder, p: Vehicle, t: TrafficManager = null) -> void:
	city = c
	player = p
	traffic = t
	rng.randomize()
	var cfg: Dictionary = DataDB.events
	_next_t = float(cfg.get("first_delay", 75.0))
	crowd_scale = clampf(float(Settings.preset.get("pedestrians", 28)) / 28.0, 0.5, 1.0)


func active() -> bool:
	return not ev.is_empty()


func kinds() -> Dictionary:
	return DataDB.events.get("kinds", {})


# ------------------------------------------------------------------ schedule

func _physics_process(delta: float) -> void:
	if city == null or player == null:
		return
	_shout_cd = maxf(0.0, _shout_cd - delta)
	_voice_cd = maxf(0.0, _voice_cd - delta)
	if ev.is_empty():
		if not enabled or paused:
			return
		_next_t -= delta
		if _next_t <= 0.0:
			_next_t = 20.0   # try again soon if nothing fits right now
			var k := pick_kind(GameState.time_of_day, GameState.day)
			if k != "" and start(k):
				var gap: Array = DataDB.events.get("gap", [140, 240])
				_next_t = rng.randf_range(float(gap[0]), float(gap[1]))
		return
	ev.t += delta
	match String(ev.type):
		"convoy":
			_convoy_step(delta)
		_:
			_column_step(delta)
	if ev.is_empty():
		return
	_logic_t -= delta
	if _logic_t <= 0.0:
		_logic_t = 0.5
		_update_closure()
		# nobody is watching: wind it up quietly
		if _centre().distance_to(player.global_position) > 750.0:
			ev.far_t = float(ev.far_t) + 0.5
			if float(ev.far_t) > 15.0:
				stop()
		else:
			ev.far_t = 0.0


## Which event suits this hour and day, weighted; "" when none does.
func pick_kind(hour: float, day: int) -> String:
	var pool := []
	var total := 0.0
	for k in kinds():
		var d: Dictionary = kinds()[k]
		if not _in_hours(d.get("hours", []), hour):
			continue
		var days: Array = d.get("days_mod7", [])
		if not days.is_empty() and not (day % 7) in days:
			continue
		var w: float = d.get("weight", 1.0)
		pool.append([k, w])
		total += w
	if pool.is_empty():
		return ""
	var roll := rng.randf() * total
	for e in pool:
		roll -= float(e[1])
		if roll <= 0.0:
			return String(e[0])
	return String(pool[-1][0])


static func _in_hours(spans: Array, hour: float) -> bool:
	for s in spans:
		if hour >= float(s[0]) and hour < float(s[1]):
			return true
	return false


## Start an event of `kind`. With `at_id` it starts on that road point,
## otherwise somewhere ahead of the taxi. Returns false when no road fits.
func start(kind: String, at_id := -1) -> bool:
	if not ev.is_empty() or not kinds().has(kind):
		return false
	var def: Dictionary = kinds()[kind]
	var type: String = def.get("type", "procession")
	var length: float = def.get("length", 220.0)
	var ids: Array = []
	if at_id >= 0:
		ids = _trace(at_id, length)
	else:
		for i in 30:
			var id := _spot(type)
			if id < 0:
				continue
			ids = _trace(id, length)
			if _length(ids) >= length * 0.75:
				break
			ids = []
	if ids.size() < 2:
		return false
	var raw := PackedVector3Array()
	for id in ids:
		raw.append(city.net.points[id])
	var path := RoadNet.resample(raw, STEP)
	var id_s: Array = []
	var acc := 0.0
	for i in ids.size():
		if i > 0:
			acc += city.net.points[ids[i - 1]].distance_to(city.net.points[ids[i]])
		id_s.append(acc)
	var half := 99.0
	for id in ids:
		half = minf(half, city.net.widths[id] * 0.5)
	var dist_name := ""
	var dd := city.district_at(city.net.points[ids[ids.size() / 2]])
	if not dd.is_empty():
		dist_name = String(dd.get("name", ""))
	var root := Node3D.new()
	root.name = "Event_" + kind
	add_child(root)
	ev = {
		"kind": kind, "def": def, "type": type, "title": String(def.get("title", kind)),
		"district": dist_name if dist_name != "" else "the city",
		"ids": ids, "id_s": id_s, "path": path, "total": RoadNet.path_length(path),
		"half": maxf(2.0, half - 0.8), "root": root, "members": [], "t": 0.0, "far_t": 0.0,
		"speed": float(def.get("speed", 1.0)), "head": 0.0, "col": 0.0,
		"blessed": false, "patience": 0.0, "rude_cd": 0.0, "offended": false,
		"music": null, "focus": null, "closed": [],
	}
	match type:
		"convoy":
			_build_convoy()
		"baraat":
			_build_baraat()
		_:
			_build_procession(kind)
	if type != "convoy":
		_column_step(0.0)   # stand everyone in place before the first frame is drawn
	_update_closure()
	var alert: String = String(def.get("alert", "{district}")).format({"district": ev.district})
	ev.alert = alert
	started.emit(ev)
	return true


func stop() -> void:
	if ev.is_empty():
		return
	var kind := String(ev.kind)
	city.net.set_closed("event", [])
	if is_instance_valid(ev.root):
		ev.root.queue_free()
	ev = {}
	ended.emit(kind)


## A road point a few hundred metres off, ahead of the taxi if possible.
func _spot(type: String) -> int:
	var p := player.global_position
	var fwd := -player.global_transform.basis.z
	var base := atan2(fwd.x, fwd.z)
	var ang := base + rng.randf_range(-1.2, 1.2) if rng.randf() < 0.75 else rng.randf() * TAU
	var dist := rng.randf_range(220.0, 420.0)
	var spot := p + Vector3(sin(ang), 0, cos(ang)) * dist
	var id := city.net.nearest(spot, 90.0)
	if id < 0 or city.net.points[id].y > 1.0:
		return -1
	if city.net.points[id].distance_to(p) < 160.0:
		return -1
	var need := 12.0 if type == "convoy" else 10.0
	if city.net.widths[id] < need:
		return -1
	return id


## Walk the road graph from `start_id`, keeping as straight as the roads
## allow, until the path is `length` metres long.
func _trace(start_id: int, length: float) -> Array:
	var net := city.net
	var out: Array = [start_id]
	var seen := {start_id: true}
	var dir := Vector3.ZERO
	var got := 0.0
	var cur := start_id
	while got < length and out.size() < 80:
		var best := -1
		var best_dot := -2.0
		for nb in net.neighbours(cur):
			var n := int(nb)
			if seen.has(n) or net.points[n].y > 1.0:
				continue
			var d := net.points[n] - net.points[cur]
			d.y = 0
			if d.length() < 0.5:
				continue
			var dot := 1.0 if dir == Vector3.ZERO else d.normalized().dot(dir)
			if dot > best_dot:
				best_dot = dot
				best = n
		if best < 0 or best_dot < 0.3:
			break
		var step := net.points[best] - net.points[cur]
		step.y = 0
		dir = step.normalized()
		got += step.length()
		seen[best] = true
		out.append(best)
		cur = best
	return out


func _length(ids: Array) -> float:
	var l := 0.0
	for i in ids.size() - 1:
		l += city.net.points[ids[i]].distance_to(city.net.points[ids[i + 1]])
	return l


# ------------------------------------------------------------------ path helpers

func at(s: float) -> Vector3:
	var path: PackedVector3Array = ev.path
	var f := clampf(s / STEP, 0.0, float(path.size() - 1))
	var i := mini(int(f), path.size() - 2)
	return path[i].lerp(path[i + 1], f - i)


func tangent(s: float) -> Vector3:
	var a := at(s - 1.5)
	var b := at(s + 1.5)
	var d := b - a
	d.y = 0
	return d.normalized() if d.length() > 0.01 else Vector3.FORWARD


func _place(n: Node3D, s: float, side: float) -> void:
	var t := tangent(s)
	var left := Vector3(t.z, 0, -t.x)
	n.position = at(s) + left * side
	n.rotation.y = atan2(-t.x, -t.z)


func _centre() -> Vector3:
	if ev.type == "convoy":
		return at(float(ev.total) * 0.5)
	return at(float(ev.head) - float(ev.col) * 0.5)


## Road points the event is standing on right now: the whole stretch for a
## convoy, the moving column (with a little margin) for a procession.
func _update_closure() -> void:
	var ids: Array = ev.ids
	var id_s: Array = ev.id_s
	var closed := []
	var lo := 0.0
	var hi := INF
	if ev.type != "convoy":
		lo = float(ev.head) - float(ev.col) - 14.0
		hi = float(ev.head) + 14.0
	elif String(ev.get("phase", "")) == "open":
		lo = 1e9
	for i in ids.size():
		var s: float = id_s[i]
		if s >= lo and s <= hi:
			closed.append(ids[i])
	ev.closed = closed
	city.net.set_closed("event", closed)


# ------------------------------------------------------------------ building

func _member(fig: Node3D, offset: float, side: float, role: String) -> Dictionary:
	ev.root.add_child(fig)
	var m := {"node": fig, "off": offset, "side": side, "home": side, "role": role, "dodge": 0.0, "phase": rng.randf() * TAU}
	ev.members.append(m)
	return m


func _person(top: Array, bottom: Array, extra := "", bake := true) -> Node3D:
	return FigureBuilder.person({"top": top, "bottom": bottom, "skin": SKIN, "extra": extra, "bake": bake}, rng)


func _count(n: int) -> int:
	return maxi(3, int(round(n * crowd_scale)))


func _build_procession(kind: String) -> void:
	var def: Dictionary = ev.def
	var out: Array = def.get("outfits", [["#f2a630"], ["#f4f1ea"]])
	var tops: Array = out[0]
	var bottoms: Array = out[1]
	var half: float = ev.half
	var crowd := _count(int(def.get("crowd", 16)))
	var off := 0.0
	if kind == "bonalu":
		# Potharaju leads: turmeric-smeared, red waistcloth, a whip
		var pr := FigureBuilder.person({"top": ["#e0b040"], "bottom": ["#c4473e"], "skin": ["#d9a640"], "extra": "lungi", "bake": false}, rng)
		Paint.part(pr.get_node("ArmR"), Paint.cyl(0.015, 0.01, 1.2, 4), Paint.gouache(Color("#3a2a20"), 0.2), Vector3(0, -1.1, -0.2))
		FigureBuilder.bake(pr)
		_member(pr, 0.0, 0.0, "lead")
		off = 3.0
	# the dappu drummers up front
	for i in 4:
		var d := _person(["#f4f1ea", "#e8513a"], ["#26232e"], "", false)
		Paint.part(d, Paint.cyl(0.26, 0.26, 0.05, 12), Paint.gouache(Color("#d9c08a"), 0.3), Vector3(0, 1.15, -0.28), Vector3(PI * 0.5, 0, 0))
		FigureBuilder.bake(d)
		_member(d, off + float(i / 2) * 1.6, (-1.0 if i % 2 == 0 else 1.0) * minf(1.2, half), "drum")
	off += 5.0
	# dancers (or, at Bonalu, women carrying bonam pots on their heads)
	var rows := maxi(2, crowd - 6)
	for i in rows:
		var fig: Node3D
		var role := "dance"
		if kind == "bonalu" and i % 3 != 2:
			fig = _person(tops, tops, "sari", false)
			Paint.part(fig, Paint.sphere(0.2, 0.32, 10), Paint.gouache(Color("#c89a3a"), 0.75), Vector3(0, 1.92, 0))
			Paint.part(fig, Paint.cyl(0.07, 0.11, 0.12, 8), Paint.gouache(Color("#4f9d4a"), 0.2), Vector3(0, 2.12, 0))
			Paint.part(fig, Paint.sphere(0.05, -1.0, 6), Paint.glow(Color("#ffc46a"), 2.5), Vector3(0, 2.22, 0))
			FigureBuilder.bake(fig)
			role = "bonam"
		else:
			fig = _person(tops, bottoms, "", true)
		var side := rng.randf_range(-half, half) * 0.85
		_member(fig, off + i * (16.0 / rows), side, role)
	off += 19.0
	# the float: a decorated flatbed with the idol (Ganesh) or the goddess's ghatam (Bonalu)
	var fl := _float(kind)
	_member(fl, off + 3.5, 0.0, "float")
	ev.focus = fl
	off += 8.0
	for i in 3:
		_member(_person(tops, bottoms), off + i * 1.8, rng.randf_range(-half, half) * 0.7, "walk")
	ev.col = off + 6.0
	ev.head = ev.col
	_attach_music(fl, String(def.get("music", "street_teenmaar")))


func _float(kind: String) -> Node3D:
	var root := Node3D.new()
	var bed := Paint.gouache(Color("#e07a2e"), 0.4)
	var cloth := Paint.gouache(Color("#c4473e"), 0.2)
	var gold := Paint.gouache(Color("#e0b040"), 0.8)
	var marigold := Paint.gouache(Color("#f2a630"), 0.3)
	var tyre := Paint.gouache(Color("#26232e"), 0.3)
	# a flatbed truck: cab, deck draped in cloth, wheels
	Paint.part(root, Paint.box(Vector3(2.3, 1.6, 1.8)), bed, Vector3(0, 1.3, -2.6))
	Paint.part(root, Paint.box(Vector3(2.0, 0.6, 0.06)), Paint.glass(), Vector3(0, 1.75, -3.52))
	Paint.part(root, Paint.box(Vector3(2.4, 0.5, 5.0)), cloth, Vector3(0, 0.95, 0.8))
	for z in [-2.6, 2.4]:
		for x in [-1.1, 1.1]:
			Paint.part(root, Paint.cyl(0.45, 0.45, 0.3, 12), tyre, Vector3(x, 0.45, z), Vector3(0, 0, PI * 0.5))
	# marigold garlands along the deck
	for i in 9:
		Paint.part(root, Paint.sphere(0.12, -1.0, 6), marigold, Vector3(-1.22, 1.1, -1.6 + i * 0.55))
		Paint.part(root, Paint.sphere(0.12, -1.0, 6), marigold, Vector3(1.22, 1.1, -1.6 + i * 0.55))
	# a canopy on four poles
	for x in [-1.0, 1.0]:
		for z in [-1.2, 2.8]:
			Paint.part(root, Paint.cyl(0.04, 0.04, 2.8, 5), gold, Vector3(x, 2.6, z))
	Paint.part(root, Paint.box(Vector3(2.4, 0.12, 4.4)), Paint.gouache(Color("#c9408f"), 0.2), Vector3(0, 4.0, 0.8))
	var lamp := Paint.part(root, Paint.box(Vector3(2.3, 0.06, 4.3)), Paint.glow(Color("#ffd27a"), 1.6), Vector3(0, 3.92, 0.8))
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind == "ganesh":
		# a seated, stylised idol: round belly, broad ears, a trunk, a tall crown
		var skin := Paint.gouache(Color("#e8834a"), 0.5)
		var dhoti := Paint.gouache(Color("#f2c230"), 0.5)
		Paint.part(root, Paint.cyl(0.8, 0.95, 0.5, 14), dhoti, Vector3(0, 1.45, 0.8))
		Paint.part(root, Paint.sphere(0.62, 1.1, 14), skin, Vector3(0, 2.1, 0.8))
		Paint.part(root, Paint.sphere(0.42, 0.8, 12), skin, Vector3(0, 2.95, 0.75))
		for x in [-0.45, 0.45]:
			Paint.part(root, Paint.cyl(0.32, 0.32, 0.06, 12), skin, Vector3(x, 2.95, 0.85), Vector3(PI * 0.5, 0, 0))
		var trunk := Paint.part(root, Paint.cyl(0.07, 0.14, 0.7, 8), skin, Vector3(0.08, 2.62, 0.38))
		trunk.rotation = Vector3(0.35, 0, 0.3)
		Paint.part(root, Paint.cyl(0.05, 0.3, 0.6, 10), gold, Vector3(0, 3.5, 0.75))
		for x in [-0.7, 0.7]:
			Paint.part(root, Paint.cyl(0.11, 0.12, 0.6, 8), skin, Vector3(x, 2.25, 0.6), Vector3(0.6, 0, 0))
	else:
		# the ghatam: a tall brass pot crowned with neem leaves and a lamp
		Paint.part(root, Paint.sphere(0.55, 0.9, 14), gold, Vector3(0, 1.75, 0.8))
		Paint.part(root, Paint.cyl(0.22, 0.32, 0.4, 12), gold, Vector3(0, 2.35, 0.8))
		Paint.part(root, Paint.sphere(0.45, 0.6, 10), Paint.gouache(Color("#4f9d4a"), 0.2), Vector3(0, 2.7, 0.8))
		Paint.part(root, Paint.sphere(0.09, -1.0, 6), Paint.glow(Color("#ffc46a"), 3.0), Vector3(0, 3.05, 0.8))
		Paint.part(root, Paint.cyl(0.9, 0.9, 0.08, 14), Paint.gouache(Color("#f4f1ea"), 0.2), Vector3(0, 1.22, 0.8))
	return root


func _build_baraat() -> void:
	var def: Dictionary = ev.def
	var out: Array = def.get("outfits", [["#c9408f"], ["#26232e"]])
	var half: float = ev.half
	var crowd := _count(int(def.get("crowd", 14)))
	var red := Paint.gouache(Color("#b8323a"), 0.3)
	var brass := Paint.gouache(Color("#d4a640"), 0.85)
	# the band: red coats, white trousers, brass horns
	for i in 6:
		var b := _person(["#b8323a"], ["#f4f1ea"], "", false)
		Paint.part(b.get_node("Head"), Paint.cyl(0.14, 0.15, 0.14, 10), red, Vector3(0, 0.2, 0))
		if i % 3 == 2:
			Paint.part(b, Paint.cyl(0.22, 0.22, 0.32, 12), brass, Vector3(0, 1.05, -0.3), Vector3(PI * 0.5, 0, 0))
		else:
			Paint.part(b, Paint.cyl(0.12, 0.03, 0.5, 8), brass, Vector3(0.05, 1.5, -0.42), Vector3(PI * 0.5, 0, 0))
		FigureBuilder.bake(b)
		_member(b, float(i / 3) * 1.8, (float(i % 3) - 1.0) * minf(1.5, half), "band")
	# light bearers along both sides with glowing lamp stands
	var n_lights := 4 if crowd_scale < 0.8 else 6
	for i in n_lights:
		var l := _person(["#f4f1ea"], ["#f4f1ea"], "", false)
		Paint.part(l, Paint.cyl(0.03, 0.03, 1.4, 5), brass, Vector3(0, 2.2, 0))
		var g := Paint.part(l, Paint.box(Vector3(0.6, 0.35, 0.3)), Paint.glow(Color("#fff0c0"), 3.0), Vector3(0, 3.0, 0))
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		FigureBuilder.bake(l)
		_member(l, 2.0 + float(i / 2) * 7.0, (-1.0 if i % 2 == 0 else 1.0) * half, "light")
	# the dancing relatives
	var dancers := maxi(3, crowd - 8)
	for i in dancers:
		var extra := "sari" if i % 3 == 0 else ("sherwani" if i % 3 == 1 else "salwar")
		_member(_person(out[0], out[1], extra), 5.0 + i * (10.0 / dancers), rng.randf_range(-half, half) * 0.7, "dance")
	# the groom on a white horse, turban and sehra
	var horse := _horse()
	_member(horse, 19.0, 0.0, "horse")
	ev.focus = horse
	for i in 3:
		_member(_person(out[0], out[1], "sherwani" if i == 0 else "salwar"), 23.0 + i * 1.6, rng.randf_range(-1.6, 1.6), "walk")
	ev.col = 28.0
	ev.head = ev.col
	_attach_music(horse, String(def.get("music", "street_band")))


func _horse() -> Node3D:
	var root := Node3D.new()
	var white := Paint.gouache(Color("#f1ede4"), 0.3)
	var gold := Paint.gouache(Color("#d4a640"), 0.8)
	var saddle := Paint.gouache(Color("#b8323a"), 0.3)
	Paint.part(root, Paint.box(Vector3(0.55, 0.65, 1.7)), white, Vector3(0, 1.35, 0))
	var neck := Paint.part(root, Paint.box(Vector3(0.32, 0.8, 0.35)), white, Vector3(0, 1.85, -0.85))
	neck.rotation.x = -0.5
	Paint.part(root, Paint.box(Vector3(0.28, 0.3, 0.65)), white, Vector3(0, 2.2, -1.2))
	for z in [-0.65, 0.65]:
		for x in [-0.18, 0.18]:
			var leg := Node3D.new()
			leg.name = "Leg"
			leg.position = Vector3(x, 1.05, z)
			root.add_child(leg)
			Paint.part(leg, Paint.cyl(0.07, 0.06, 1.05, 6), white, Vector3(0, -0.52, 0))
	Paint.part(root, Paint.box(Vector3(0.75, 0.08, 1.0)), saddle, Vector3(0, 1.7, 0))
	for i in 6:
		Paint.part(root, Paint.sphere(0.05, -1.0, 5), gold, Vector3(0.38, 1.6, -0.45 + i * 0.18))
		Paint.part(root, Paint.sphere(0.05, -1.0, 5), gold, Vector3(-0.38, 1.6, -0.45 + i * 0.18))
	var groom := FigureBuilder.person({"top": ["#f1e3c6"], "bottom": ["#f1e3c6"], "skin": SKIN, "extra": "sherwani", "bake": false}, rng)
	var head := groom.get_node("Head")
	Paint.part(head, Paint.sphere(0.17, 0.2, 10), Paint.gouache(Color("#c4473e"), 0.4), Vector3(0, 0.18, 0.02))
	for i in 7:
		Paint.part(head, Paint.cyl(0.008, 0.008, 0.3, 3), gold, Vector3(-0.12 + i * 0.04, -0.02, -0.15))
	FigureBuilder.bake(groom)
	groom.position = Vector3(0, 1.0, 0.05)
	groom.name = "Groom"
	root.add_child(groom)
	var hl: Node3D = groom.get_node("Hips/LegL")
	var hr: Node3D = groom.get_node("Hips/LegR")
	hl.rotation.z = -0.5
	hr.rotation.z = 0.5
	hl.rotation.x = -0.8
	hr.rotation.x = -0.8
	return root


func _build_convoy() -> void:
	var def: Dictionary = ev.def
	ev.phase = "warn"
	ev.phase_t = float(def.get("warn_seconds", 22.0))
	ev.speed = float(def.get("speed", 15.0))
	ev.head = 0.0
	ev.cars = []
	ev.barricades = []
	ev.cops = []
	ev.stopped_t = 0.0
	ev.inside = false
	ev.waited = 0.0
	var total: float = ev.total
	for e in [[4.0, 1.0], [total - 4.0, -1.0]]:
		_barricade(float(e[0]), float(e[1]))
	# clear the stretch so nothing is caught inside when the convoy comes
	if traffic:
		traffic.clear_near(ev.path, 8.0, player.global_position, 60.0)
	ev.col = 5 * 13.0
	ev.focus = null


func _barricade(s: float, facing: float) -> void:
	var t := tangent(s)
	var left := Vector3(t.z, 0, -t.x)
	var w: float = float(ev.half) + 0.8
	var yellow := Paint.gouache(Color("#f2c230"), 0.3)
	var black := Paint.gouache(Color("#26232e"), 0.3)
	for side in [-1.0, 1.0]:
		var b := RigidBody3D.new()
		b.name = "Barricade"
		b.mass = 30.0
		b.collision_layer = 8
		b.collision_mask = 1 | 2 | 8
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(w - 0.3, 1.0, 0.4)
		cs.shape = box
		cs.position = Vector3(0, 0.5, 0)
		b.add_child(cs)
		var segs := int((w - 0.3) / 0.5)
		for i in segs:
			Paint.part(b, Paint.box(Vector3(0.5, 0.22, 0.08)), yellow if i % 2 == 0 else black, Vector3(-(w - 0.3) * 0.5 + 0.25 + i * 0.5, 0.85, 0))
		for x in [-(w - 0.3) * 0.5 + 0.1, (w - 0.3) * 0.5 - 0.1]:
			Paint.part(b, Paint.box(Vector3(0.08, 1.0, 0.4)), black, Vector3(x, 0.5, 0))
		# place before adding, so physics never sees it at the origin
		b.position = at(s) + left * side * w * 0.5 + Vector3(0, 0.05, 0)
		b.rotation.y = atan2(-t.x, -t.z)
		ev.root.add_child(b)
		ev.barricades.append(b)
	# a constable at the kerb, waving traffic away
	var cop := FigureBuilder.traffic_cop(rng)
	ev.root.add_child(cop)
	cop.position = at(s - facing * 3.0) + left * (w + 0.6)
	cop.rotation.y = atan2(t.x * facing, t.z * facing)
	ev.cops.append({"node": cop, "s": s, "facing": facing})


func _convoy_cars() -> void:
	var looks := [
		["suv", {"body": "#f4f1ea", "top": "#2f4f7a", "trim": "#26232e"}, "police"],
		["suv", {"body": "#f4f1ea", "top": "#f4f1ea", "trim": "#cfcfcf"}, "vip"],
		["sedan", {"body": "#26232e", "top": "#26232e", "trim": "#cfcfcf"}, "vip"],
		["suv", {"body": "#f4f1ea", "top": "#f4f1ea", "trim": "#cfcfcf"}, "vip"],
		["suv", {"body": "#f4f1ea", "top": "#2f4f7a", "trim": "#26232e"}, "police"],
	]
	for i in looks.size():
		var lk: Array = looks[i]
		var b := AnimatableBody3D.new()
		b.name = "Convoy"
		b.sync_to_physics = false
		b.collision_layer = 2
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.9, 1.6, 4.2)
		cs.shape = box
		cs.position = Vector3(0, 1.0, 0)
		b.add_child(cs)
		var vis := CarBuilder.build(String(lk[0]), lk[1], 0.36, 2.7, 1.6)
		b.add_child(vis)
		b.set_meta("wheels", vis.get_meta("wheels"))
		var beacons := []
		for x in ([-0.35, 0.35] if lk[2] == "police" else [0.0]):
			var col := Color("#ff3030") if x <= 0.0 else Color("#3070ff")
			var bc := Paint.part(b, Paint.box(Vector3(0.3, 0.12, 0.2)), Paint.glow(col, 4.0), Vector3(x, 1.85, -0.3))
			bc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			beacons.append(bc)
		b.set_meta("beacons", beacons)
		_place(b, 0.0, 0.0)
		b.visible = false
		b.collision_layer = 0
		ev.root.add_child(b)
		ev.cars.append({"body": b, "off": i * 13.0, "spin": 0.0})
	_attach_music(ev.cars[0].body, "")


func _attach_music(n: Node3D, cue: String) -> void:
	ev.music_cue = cue
	ev.music_host = n
	_try_music()


func _try_music() -> void:
	var cue: String = ev.get("music_cue", "")
	if cue == "" or ev.music != null:
		return
	# never synthesise on the main thread: wait for the worker to finish it
	if not Audio.is_cached(cue):
		return
	var host: Node3D = ev.music_host
	if not is_instance_valid(host):
		return
	var p := AudioStreamPlayer3D.new()
	p.bus = "Music"
	p.stream = Audio.stream(cue)
	p.volume_db = -2.0
	p.unit_size = 18.0
	p.max_distance = 220.0
	p.position = Vector3(0, 2.0, 0)
	host.add_child(p)
	p.play()
	ev.music = p


# ------------------------------------------------------------------ processions

func _column_step(delta: float) -> void:
	var pp := player.global_position
	var kmh := absf(player.speed_kmh)
	ev.rude_cd = maxf(0.0, float(ev.rude_cd) - delta)
	# the head keeps walking, but the whole column waits for a taxi parked in its way
	var blocked := false
	var front := at(float(ev.head))
	var tf := tangent(float(ev.head))
	var to_p := pp - front
	to_p.y = 0
	if to_p.length() < 6.0 and to_p.dot(tf) > 0.0 and kmh < 4.0:
		blocked = true
	if not blocked:
		ev.head = float(ev.head) + float(ev.speed) * delta
	if float(ev.head) - float(ev.col) > float(ev.total):
		stop()
		return
	if ev.music == null:
		_try_music()
	var near := _centre().distance_to(pp) < ANIM_RANGE
	var t: float = ev.t
	var half: float = ev.half
	for m in ev.members:
		var n: Node3D = m.node
		var s := float(ev.head) - float(m.off)
		var side: float = m.side
		# keep clear of the taxi: step aside, leap if it's coming fast
		var mp := n.position
		var d := Vector2(pp.x - mp.x, pp.z - mp.z).length()
		var reach := 4.5 if m.role == "float" or m.role == "horse" else 2.6
		if d < reach and kmh > 6.0:
			if m.role != "float":
				var tt := tangent(s)
				var left := Vector3(tt.z, 0, -tt.x)
				var away := -signf((pp - mp).dot(left))
				if away == 0.0:
					away = 1.0
				m.side = clampf(side + away * delta * 6.0, -half - 1.5, half + 1.5)
				m.dodge = 1.0
			if kmh > 18.0 and float(ev.rude_cd) <= 0.0:
				_rude(kmh, mp)
		else:
			m.dodge = maxf(0.0, float(m.dodge) - delta * 1.5)
			if float(m.dodge) <= 0.0:
				m.side = lerpf(float(m.side), float(m.home), delta * 0.6)
		_place(n, s, float(m.side))
		if not near:
			continue
		match String(m.role):
			"float":
				pass
			"horse":
				var gait := t * 3.0
				var legs := n.get_children().filter(func(c): return c.name.begins_with("Leg"))
				for i in legs.size():
					legs[i].rotation.x = sin(gait + i * PI * 0.5) * 0.3
				n.position.y += absf(sin(gait)) * 0.04
			_:
				if float(m.dodge) > 0.5:
					FigureBuilder.leap_pose(n, 1.0)
				elif m.role == "drum":
					FigureBuilder.dance_pose(n, t + float(m.phase), 2.2, 2)
				elif m.role in ["dance", "lead"]:
					FigureBuilder.dance_pose(n, t + float(m.phase), 2.2, 1 if ev.type == "baraat" else 0)
				else:
					FigureBuilder.walk_pose(n, t * 4.0 + float(m.phase), 0.35)
					if m.role == "bonam":
						n.get_node("ArmR").rotation.x = -2.9
						n.get_node("ArmR").rotation.z = 0.2
	_patience(delta, kmh)
	if not blocked and _shout_cd <= 0.0 and near and rng.randf() < delta * 0.25:
		_shout(false)


## Waiting it out (crawling behind, or pulled over beside) earns a small reward.
func _patience(delta: float, kmh: float) -> void:
	if ev.blessed:
		return
	var f: Node3D = ev.focus
	var p := player.global_position
	var close := false
	if is_instance_valid(f):
		close = f.global_position.distance_to(p) < 16.0
	if close and kmh < 12.0:
		ev.patience = float(ev.patience) + delta
	if float(ev.patience) >= 5.0:
		_bless()


func _bless() -> void:
	ev.blessed = true
	var b: Dictionary = ev.def.get("bless", {})
	if b.has("energy"):
		GameState.energy = minf(100.0, GameState.energy + float(b.energy))
	if b.has("cash"):
		GameState.add_cash(int(b.cash), "tip")
	if b.has("rep"):
		GameState.add_reputation(int(b.rep), "patience")
	Audio.play("chime", -6.0, 1.2)
	blessed.emit(String(b.get("text", "")))


func _rude(kmh: float, at_pos: Vector3) -> void:
	ev.rude_cd = 4.0
	GameState.add_reputation(-5, "rude driving")
	rude.emit(kmh, at_pos)
	_shout(true)
	if kmh > 32.0 and not ev.offended:
		ev.offended = true
		offence.emit("Drove into a %s" % String(ev.title).to_lower(), 0.6)


func _shout(angry: bool) -> void:
	var lines: Array = ev.def.get("angry" if angry else "shouts", [])
	if lines.is_empty():
		return
	_shout_cd = 3.0 if angry else 9.0
	var text: String = lines[rng.randi() % lines.size()]
	var who := "Constable" if ev.type == "convoy" else ("Someone in the crowd" if ev.type == "procession" else "Groom's uncle")
	line.emit(who, text)
	if _voice_cd <= 0.0:
		_voice_cd = 3.0
		var female: bool = ev.kind == "bonalu" and not angry
		Voice.speak(text, Voice.profile(female, 45 if angry else 30, 1.1, hash(text)))


## A honk near the crowd gets told off (no penalty: it's a horn, not a crime).
func on_horn(from: Vector3) -> void:
	if ev.is_empty() or _shout_cd > 0.0:
		return
	if _centre().distance_to(from) < float(ev.col) * 0.5 + 25.0:
		_shout(ev.type == "convoy")


# ------------------------------------------------------------------ VIP convoy

func _convoy_step(delta: float) -> void:
	var pp := player.global_position
	var kmh := absf(player.speed_kmh)
	ev.phase_t = float(ev.phase_t) - delta
	# constables wave their arms while the road is shut
	for c in ev.cops:
		var n: Node3D = c.node
		if n.global_position.distance_to(pp) < ANIM_RANGE:
			FigureBuilder.idle_pose(n, ev.t)
			if ev.phase != "open":
				n.get_node("ArmR").rotation.x = -1.6 + sin(float(ev.t) * 3.0) * 0.5
	var inside := _inside_closure(pp)
	if inside and not ev.inside and ev.phase != "open":
		offence.emit("Broke a VIP road closure", 1.2)
		_shout(true)
	ev.inside = inside
	if not inside and ev.phase != "open" and not ev.blessed:
		var near_bar := false
		for c in ev.cops:
			if at(float(c.s)).distance_to(pp) < 40.0:
				near_bar = true
		if near_bar and kmh < 5.0:
			ev.waited = float(ev.waited) + delta
			if float(ev.waited) > 4.0:
				_bless()
	match String(ev.phase):
		"warn":
			if float(ev.phase_t) <= 0.0:
				ev.phase = "pass"
				_convoy_cars()
				_shout(false)
		"pass":
			_drive_convoy(delta, pp)
		"hold":
			if float(ev.phase_t) <= 0.0:
				ev.phase = "open"
				ev.phase_t = 6.0
				_update_closure()
				for b in ev.barricades:
					if is_instance_valid(b):
						b.queue_free()
				ev.barricades = []
		"open":
			if float(ev.phase_t) <= 0.0:
				stop()


func _drive_convoy(delta: float, pp: Vector3) -> void:
	var lead: Dictionary = ev.cars[0]
	var lead_pos := at(float(ev.head))
	var to_p := pp - lead_pos
	to_p.y = 0
	var halted := to_p.length() < 18.0 and to_p.dot(tangent(float(ev.head))) > 0.0
	if halted:
		ev.stopped_t = float(ev.stopped_t) + delta
		if float(ev.stopped_t) > 3.0 and not ev.offended:
			ev.offended = true
			offence.emit("Blocked a VIP convoy", 1.0)
			_shout(true)
	else:
		ev.stopped_t = 0.0
		ev.head = float(ev.head) + float(ev.speed) * delta
	var blink := int(float(ev.t) * 4.0) % 2 == 0
	for c in ev.cars:
		var b: AnimatableBody3D = c.body
		var s := float(ev.head) - float(c.off)
		_place(b, clampf(s, 0.0, float(ev.total)), -0.5)
		b.visible = s > -2.0 and s < float(ev.total) + 2.0
		# a convoy car still waiting to set off, or already gone, is parked
		# out of sight at the route's end: it must not be solid there
		b.collision_layer = 2 if b.visible else 0
		if not halted:
			c.spin = float(c.spin) + float(ev.speed) * delta / 0.36
			for w in b.get_meta("wheels"):
				w.get_node("Spin").rotation.x = -float(c.spin)
		var bc: Array = b.get_meta("beacons")
		for i in bc.size():
			bc[i].visible = blink if i % 2 == 0 else not blink
	ev.siren_t = float(ev.get("siren_t", 0.0)) - delta
	if float(ev.siren_t) <= 0.0 and lead.body.global_position.distance_to(pp) < 220.0:
		ev.siren_t = 3.0
		Audio.play_at("siren", lead.body, -10.0)
	if float(ev.head) - float(ev.col) > float(ev.total):
		for c in ev.cars:
			c.body.queue_free()
		ev.cars = []
		ev.phase = "hold"
		ev.phase_t = float(ev.def.get("hold_seconds", 25.0)) * 0.4


func _inside_closure(p: Vector3) -> bool:
	if ev.is_empty() or ev.type != "convoy":
		return false
	var path: PackedVector3Array = ev.path
	var best := INF
	var best_s := 0.0
	for i in range(0, path.size(), 2):
		var d := Vector2(p.x - path[i].x, p.z - path[i].z).length()
		if d < best:
			best = d
			best_s = i * STEP
	return best < float(ev.half) + 1.0 and best_s > 8.0 and best_s < float(ev.total) - 8.0 and p.y < 3.0


# ------------------------------------------------------------------ queries

## True when something of the event stands within `dist` ahead of `p` along
## `dir`: traffic queues behind processions and stops at the barricades.
func blocking(p: Vector3, dir: Vector3, dist := 12.0) -> bool:
	if ev.is_empty():
		return false
	var pts := []
	if ev.type == "convoy":
		if ev.phase == "open":
			return false
		for c in ev.cops:
			pts.append(at(float(c.s)))
		for c in ev.get("cars", []):
			pts.append(c.body.global_position)
	else:
		var s := float(ev.head)
		while s > float(ev.head) - float(ev.col):
			pts.append(at(s))
			s -= 5.0
	var left := Vector3(dir.z, 0, -dir.x)
	for q in pts:
		var d: Vector3 = q - p
		d.y = 0
		var along := d.dot(dir)
		if along > 0.5 and along < dist and absf(d.dot(left)) < float(ev.half) + 2.0:
			return true
	return false


## Inside this distance the area's tune steps aside for the event's band.
func music_near(p: Vector3) -> bool:
	return not ev.is_empty() and ev.music != null and _centre().distance_to(p) < MUSIC_RANGE


## Distance from `p` to the event, INF when none is running.
func distance_to(p: Vector3) -> float:
	return INF if ev.is_empty() else _centre().distance_to(p)


## Dots for the minimap: the column (pink) or the closed road (red).
func marker_positions() -> Array:
	var out := []
	if ev.is_empty():
		return out
	var col: Color = COLORS.get(String(ev.type), Color.WHITE)
	if ev.type == "convoy":
		if ev.phase == "open":
			return out
		var s := 0.0
		while s <= float(ev.total):
			out.append({"pos": at(s), "color": col, "size": 3.0})
			s += 14.0
		for c in ev.get("cars", []):
			out.append({"pos": c.body.global_position, "color": Color("#ffffff"), "size": 4.0})
	else:
		var s := float(ev.head) - float(ev.col)
		while s <= float(ev.head):
			out.append({"pos": at(s), "color": col, "size": 3.5})
			s += 7.0
		out.append({"pos": at(float(ev.head)), "color": col, "size": 6.0})
	return out
