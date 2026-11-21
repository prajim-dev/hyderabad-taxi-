class_name StreetLife
extends Node3D
## Cows and hand carts, the slow traffic every Hyderabad driver knows.
## Cows stand or lie at the road edge, chew, swish their tails and now and
## then amble across the road; a honk sends them off at a trot. Fruit and
## vegetable carts are pushed along the left kerb by their vendors. Both are
## solid on the traffic layer, so the taxi bumps them and other drivers brake
## for them. Nobody gets hurt: a cow you nudge moos and walks off, a cart you
## clip spills fruit and its vendor tells you what he thinks of your driving.

signal bumped(kind: String, kmh: float, at: Vector3)

const COWS := 5
const CARTS := 4
const NEAR := 70.0          # spawn at least this far away, out of your face
const FAR := 170.0          # ...and within this
const DROP := 230.0         # recycle beyond this
const COW_STYLES := ["heritage", "fort", "market", "colonial", "campus", "lakefront"]
const CART_STYLES := ["heritage", "fort", "market", "colonial", "lakefront"]
const COW_COLORS := ["#f1ede4", "#e4ddd0", "#cfc6b6", "#8a7a6a", "#5a4a40"]
const FRUIT := ["#e8513a", "#f2c230", "#ff9a3c", "#4f9d4a", "#c9408f", "#7a3a2a"]
const CART_SHOUTS := ["Arre, my tomatoes!", "Andha hai kya? The whole road is yours?", "Slowly, anna! Mangoes are not free!",
	"Kya kar rahe ho? These are fresh bananas!", "Abbe, side se jao na!"]

var city: CityBuilder
var car: Vehicle
var hud: Node
var rng := RandomNumberGenerator.new()
var animals: Array = []     # [{kind, body, state, t, dir, speed, legs, ...}]
var _check_t := 0.0


func setup(c: CityBuilder, taxi: Vehicle, h: Node = null) -> void:
	city = c
	car = taxi
	hud = h
	rng.randomize()


func _physics_process(delta: float) -> void:
	if car == null or not is_instance_valid(car):
		return
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.7
		_recycle()
	for a in animals:
		if a.kind == "cow":
			_cow_step(a, delta)
		else:
			_cart_step(a, delta)


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for a in animals:
		_animate(a, t)


## Count of cows and carts alive now (tests).
func count(kind: String) -> int:
	return animals.filter(func(a): return a.kind == kind).size()


func _recycle() -> void:
	var p := car.global_position
	for i in range(animals.size() - 1, -1, -1):
		var a: Dictionary = animals[i]
		if a.body.global_position.distance_to(p) > DROP:
			a.body.queue_free()
			animals.remove_at(i)
	if count("cow") < COWS:
		_spawn("cow")
	if count("cart") < CARTS:
		_spawn("cart")


## A road point in the right kind of district, far enough off.
func _spot(styles: Array) -> int:
	var p := car.global_position
	for tries in 6:
		var ang := rng.randf() * TAU
		var r := rng.randf_range(NEAR, FAR)
		var want := p + Vector3(cos(ang), 0, sin(ang)) * r
		var id: int = city.net.nearest(want, 40.0)
		if id < 0 or city.net.neighbours(id).is_empty():
			continue
		if city.net.points[id].distance_to(p) < NEAR * 0.8:
			continue
		var dname: String = city.net.district_of[id]
		var style := String(DataDB.district(dname).get("style", "")) if dname != "" else ""
		if style in styles:
			return id
	return -1


func _spawn(kind: String) -> void:
	var id := _spot(COW_STYLES if kind == "cow" else CART_STYLES)
	if id < 0:
		return
	var nb: int = city.net.neighbours(id)[rng.randi() % city.net.neighbours(id).size()]
	var a_pt: Vector3 = city.net.points[id]
	var b_pt: Vector3 = city.net.points[nb]
	var dir := (b_pt - a_pt)
	dir.y = 0
	if dir.length() < 0.5:
		return
	dir = dir.normalized()
	var left := Vector3(dir.z, 0, -dir.x)
	var info: Dictionary = city.net.road_info(a_pt)
	var half: float = float(info.get("half_width", 5.0))
	var a := {"kind": kind, "state": "idle", "t": rng.randf_range(2.0, 8.0), "dir": dir, "speed": 0.0, "from": id, "to": nb}
	if kind == "cow":
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var pos := a_pt + left * side * maxf(1.0, half - 1.1)
		if city.in_building(pos, 1.2):
			return
		a.body = _make_cow(rng)
		a.side = side
		a.state = "lie" if rng.randf() < 0.35 else "idle"
		# place before entering the tree: moving a body into place afterwards
		# reads as a huge kinematic shove to anything touching it
		a.body.transform = Transform3D(Basis.looking_at(dir if rng.randf() < 0.5 else -dir, Vector3.UP), to_local(pos))
		add_child(a.body)
	else:
		var pos := a_pt + left * maxf(1.0, half - 1.3)
		if city.in_building(pos, 1.2):
			return
		a.body = _make_cart(rng)
		a.state = "push"
		a.speed = rng.randf_range(0.9, 1.3)
		a.body.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), to_local(pos))
		add_child(a.body)
	a.body.set_meta("life", kind)
	animals.append(a)


# ------------------------------------------------------------------ behaviour

func _cow_step(a: Dictionary, delta: float) -> void:
	a.t -= delta
	match a.state:
		"idle", "lie":
			a.speed = 0.0
			if a.t <= 0.0:
				# mostly stay put; sometimes wander across the road
				if rng.randf() < 0.35:
					_cow_cross(a, 0.7)
				else:
					a.state = "lie" if rng.randf() < 0.3 else "idle"
					a.t = rng.randf_range(6.0, 14.0)
		"walk":
			var b: Node3D = a.body
			var step: Vector3 = a.walk_dir * a.speed * delta
			if city.in_building(b.global_position + a.walk_dir * 1.5, 0.6):
				a.t = 0.0
			else:
				b.global_position += step
			if a.t <= 0.0:
				a.state = "idle"
				a.t = rng.randf_range(8.0, 16.0)


## Walk across (or off) the road, facing the way she goes.
func _cow_cross(a: Dictionary, speed: float, away_from := Vector3.INF) -> void:
	var left := Vector3(a.dir.z, 0, -a.dir.x)
	var to_centre: Vector3 = -left * float(a.get("side", 1.0))
	var go := to_centre
	if away_from != Vector3.INF:
		var off: Vector3 = a.body.global_position - away_from
		off.y = 0
		# off the carriageway, on the side away from the horn
		go = left if off.dot(left) > 0.0 else -left
	a.walk_dir = go.normalized()
	a.side = -float(a.get("side", 1.0)) if away_from == Vector3.INF else (1.0 if go.dot(left) > 0.0 else -1.0)
	a.state = "walk"
	a.speed = speed
	a.t = 9.0 / speed if away_from == Vector3.INF else 4.0
	var b: Node3D = a.body
	b.look_at(b.global_position + a.walk_dir, Vector3.UP)


func _cart_step(a: Dictionary, delta: float) -> void:
	var b: Node3D = a.body
	if a.state == "stopped":
		a.t -= delta
		if a.t <= 0.0:
			a.state = "push"
		return
	var to_pt: Vector3 = city.net.points[a.to]
	var flat := to_pt - b.global_position
	flat.y = 0
	if flat.length() < 6.0:
		# next stretch of road, keep to the left kerb
		var nbs: PackedInt64Array = city.net.neighbours(a.to)
		var nxt := -1
		for n in nbs:
			if n != a.from:
				nxt = n
				break
		if nxt < 0:
			nxt = a.from
		a.from = a.to
		a.to = nxt
		a.erase("half")
	var d: Vector3 = city.net.points[a.to] - city.net.points[a.from]
	d.y = 0
	if d.length() < 0.1:
		return
	d = d.normalized()
	var left := Vector3(d.z, 0, -d.x)
	if not a.has("half"):
		# the road's width, looked up once per stretch of road
		a.half = float(city.net.road_info(city.net.points[a.from].lerp(city.net.points[a.to], 0.5), 20.0).get("half_width", 5.0))
	var half: float = a.half
	var lane: Vector3 = city.net.points[a.from] + left * maxf(1.0, half - 1.3)
	# steer along the kerb line
	var along := (b.global_position - lane).dot(d)
	var target := lane + d * (along + 3.0)
	var move := target - b.global_position
	move.y = 0
	if move.length() > 0.01:
		var dir := move.normalized()
		b.global_position += dir * a.speed * delta
		var fwd := -b.global_transform.basis.z
		b.look_at(b.global_position + fwd.lerp(dir, minf(1.0, delta * 2.0)), Vector3.UP)
	a.dir = d


## The player honked: nearby cows get off the road at a trot.
func on_horn(from: Vector3) -> int:
	var moved := 0
	for a in animals:
		if a.kind == "cow" and a.body.global_position.distance_to(from) < 28.0 and a.state != "walk":
			_cow_cross(a, 1.6, from)
			moved += 1
	return moved


## The taxi hit one of us (wired from the car's crash signal).
func on_hit(body: Node, kmh: float) -> void:
	for a in animals:
		if a.body != body:
			continue
		var at: Vector3 = a.body.global_position
		if a.kind == "cow":
			Audio.play_at("moo", a.body, -6.0, rng.randf_range(0.9, 1.05))
			_cow_cross(a, 1.4, car.global_position)
		else:
			a.state = "stopped"
			a.t = 4.0
			Effects.burst(get_parent(), "fruit", at + Vector3(0, 0.6, 0), car.linear_velocity * 0.3, clampf(kmh / 25.0, 0.6, 2.0))
			Audio.play_at("knock", a.body, -4.0)
			if hud and hud.has_method("say"):
				var line: String = CART_SHOUTS[rng.randi() % CART_SHOUTS.size()]
				hud.say("Fruit vendor", line)
				Voice.speak(line, Voice.profile(false, rng.randi_range(30, 60), 1.15, rng.randi()))
		bumped.emit(a.kind, kmh, at)
		return


# ------------------------------------------------------------------ looks

func _animate(a: Dictionary, t: float) -> void:
	var b: Node3D = a.body
	var legs: Array = b.get_meta("legs", [])
	var moving: bool = a.state in ["walk", "push"]
	var ph := t * (5.0 if a.get("speed", 0.0) > 1.2 else 3.2) + float(b.get_instance_id() % 97)
	if a.kind == "cow":
		var body: Node3D = b.get_node("Body")
		var lie: bool = a.state == "lie"
		body.position.y = lerpf(body.position.y, 0.0 if not lie else -0.55, 0.05)
		for i in legs.size():
			var leg: Node3D = legs[i]
			leg.rotation.x = sin(ph + (PI if i % 2 == 0 else 0.0) + (PI * 0.5 if i >= 2 else 0.0)) * 0.45 if moving else 0.0
			leg.visible = not lie or body.position.y > -0.3
		var head: Node3D = b.get_node("Body/Head")
		head.rotation.x = 0.0 if moving else 0.25 + sin(t * 1.3 + ph) * 0.08   # grazing, chewing
		var tail: Node3D = b.get_node("Body/Tail")
		tail.rotation.z = sin(t * 2.3 + ph) * 0.35
	else:
		var vendor: Node3D = b.get_node_or_null("Vendor")
		if vendor:
			if moving:
				FigureBuilder.walk_pose(vendor, ph, 0.6)
			else:
				FigureBuilder.idle_pose(vendor, t)
		for w in legs:
			w.rotation.x = -t * a.speed * 2.0 if moving else w.rotation.x


static func _make_cow(r: RandomNumberGenerator) -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.name = "Cow"
	b.sync_to_physics = false
	b.collision_layer = 2
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 1.4, 2.3)
	cs.shape = box
	cs.position = Vector3(0, 0.9, 0)
	b.add_child(cs)
	var hide := Paint.gouache(Color(COW_COLORS[r.randi() % COW_COLORS.size()]), 0.25)
	var dark := Paint.gouache(Color("#3a302a"), 0.2)
	var horn := Paint.gouache(Color(["#e8513a", "#f2c230", "#3e6fc4", "#d8d0c0"][r.randi() % 4]), 0.3)   # painted horns
	var body := Node3D.new()
	body.name = "Body"
	b.add_child(body)
	# forward is -z: chest, hump and head at the front
	Paint.part(body, Paint.box(Vector3(0.62, 0.62, 1.55)), hide, Vector3(0, 1.0, 0.05))
	Paint.part(body, Paint.sphere(0.36, 0.5), hide, Vector3(0, 1.32, -0.45))      # zebu hump
	Paint.part(body, Paint.box(Vector3(0.3, 0.42, 0.55)), hide, Vector3(0, 0.66, -0.45))   # dewlap
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.2, -0.85)
	body.add_child(head)
	Paint.part(head, Paint.box(Vector3(0.3, 0.32, 0.55)), hide, Vector3(0, -0.05, -0.25))
	Paint.part(head, Paint.box(Vector3(0.26, 0.18, 0.12)), dark, Vector3(0, -0.13, -0.55))
	for s in [-1, 1]:
		Paint.part(head, Paint.cyl(0.02, 0.05, 0.32, 6), horn, Vector3(s * 0.13, 0.22, -0.1), Vector3(0, 0, -s * 0.5))
		Paint.part(head, Paint.box(Vector3(0.16, 0.05, 0.1)), hide, Vector3(s * 0.22, 0.04, -0.08))   # ears
	var tail := Node3D.new()
	tail.name = "Tail"
	tail.position = Vector3(0, 1.22, 0.83)
	body.add_child(tail)
	Paint.part(tail, Paint.cyl(0.025, 0.025, 0.7, 5), hide, Vector3(0, -0.35, 0.02))
	Paint.part(tail, Paint.sphere(0.06, 0.16), dark, Vector3(0, -0.72, 0.02))
	var legs := []
	for z in [-0.5, 0.55]:
		for s in [-1, 1]:
			var leg := Node3D.new()
			leg.position = Vector3(s * 0.2, 0.75, z)
			body.add_child(leg)
			Paint.part(leg, Paint.cyl(0.07, 0.06, 0.75, 6), hide, Vector3(0, -0.37, 0))
			Paint.part(leg, Paint.cyl(0.07, 0.07, 0.08, 6), dark, Vector3(0, -0.72, 0))
			legs.append(leg)
	b.set_meta("legs", legs)
	return b


static func _make_cart(r: RandomNumberGenerator) -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.name = "HandCart"
	b.sync_to_physics = false
	b.collision_layer = 2
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 1.1, 2.9)
	cs.shape = box
	cs.position = Vector3(0, 0.55, 0.25)
	b.add_child(cs)
	var wood := Paint.gouache(Color(["#8a5a32", "#3e6fc4", "#2f8f8a", "#c23b2e"][r.randi() % 4]), 0.2)
	var dark := Paint.gouache(Color("#2a2420"), 0.2)
	Paint.part(b, Paint.box(Vector3(0.95, 0.1, 2.0)), wood, Vector3(0, 0.75, 0))
	for s in [-1, 1]:
		Paint.part(b, Paint.box(Vector3(0.05, 0.14, 2.0)), wood, Vector3(s * 0.47, 0.85, 0))
		Paint.part(b, Paint.cyl(0.025, 0.025, 0.8, 5), dark, Vector3(s * 0.3, 0.8, 1.35), Vector3(PI / 2, 0, 0))   # push handles
	var legs := []
	for s in [-1, 1]:
		var w := Node3D.new()
		w.position = Vector3(s * 0.55, 0.42, 0.1)
		b.add_child(w)
		Paint.part(w, Paint.cyl(0.42, 0.42, 0.06, 14), dark, Vector3.ZERO, Vector3(0, 0, PI / 2))
		Paint.part(w, Paint.box(Vector3(0.07, 0.7, 0.05)), wood, Vector3.ZERO)
		legs.append(w)
	b.set_meta("legs", legs)
	# a heap of fruit or vegetables
	var heap := Paint.gouache(Color(FRUIT[r.randi() % FRUIT.size()]), 0.3)
	var heap2 := Paint.gouache(Color(FRUIT[r.randi() % FRUIT.size()]), 0.3)
	for i in 6:
		Paint.part(b, Paint.sphere(r.randf_range(0.2, 0.3), 0.32), heap if i % 2 == 0 else heap2, Vector3(r.randf_range(-0.28, 0.28), 0.9, -0.8 + i * 0.3))
	# the vendor walks behind, pushing
	var vendor_def: Dictionary = DataDB.people.get("types", {}).get("vendor", {})
	var v := FigureBuilder.person(vendor_def, r)
	v.name = "Vendor"
	v.position = Vector3(0, 0, 1.6)
	b.add_child(v)
	return b
