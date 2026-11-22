class_name StreetLife
extends Node3D
## Cows, goats, stray dogs and hand carts, the slow traffic every Hyderabad
## driver knows. Animals call out now and then when you are near (moo, bleat,
## bark). Street dogs doze by the kerb and chase a passing taxi, barking, for a
## few seconds before giving up; a bump makes them yelp and bolt, unhurt.
## Cows stand or lie at the road edge, chew, swish their tails and now and
## then amble across the road; a honk sends them off at a trot. Fruit and
## vegetable carts are pushed along the left kerb by their vendors. Both are
## solid on the traffic layer, so the taxi bumps them and other drivers brake
## for them. A cow you nudge moos and walks off. A cart you clip spills fruit
## and its vendor tells you what he thinks of your driving; hit one hard and it
## breaks apart, planks, wheels and fruit flying, the vendor is knocked flat,
## gets up furious and you pay for the cart. People nearby turn and shout.

signal bumped(kind: String, kmh: float, at: Vector3)
signal commotion(at: Vector3)      # something loud happened here: bystanders react

const COWS := 5
const CARTS := 4
const DOGS := 4
const GOATS := 4
const DOG_STYLES := ["heritage", "fort", "market", "colonial", "campus", "lakefront", "tech", "upscale", "railway"]
const GOAT_STYLES := ["heritage", "fort", "market"]
const DOG_COLORS := ["#c9a06a", "#a8743e", "#3a302a", "#e8e0d0", "#8a6a4a"]
const GOAT_COLORS := ["#f1ede4", "#2e2826", "#8a5a3a", "#d8cfc0"]
const CALLS := {"cow": ["moo", 9.0, 22.0], "goat": ["bleat", 6.0, 16.0], "dog": ["bark", 7.0, 18.0]}
const NEAR := 70.0          # spawn at least this far away, out of your face
const FAR := 170.0          # ...and within this
const DROP := 230.0         # recycle beyond this
const COW_STYLES := ["heritage", "fort", "market", "colonial", "campus", "lakefront"]
const CART_STYLES := ["heritage", "fort", "market", "colonial", "lakefront"]
const COW_COLORS := ["#f1ede4", "#e4ddd0", "#cfc6b6", "#8a7a6a", "#5a4a40"]
const FRUIT := ["#e8513a", "#f2c230", "#ff9a3c", "#4f9d4a", "#c9408f", "#7a3a2a"]
const CART_BREAK_KMH := 18.0   # at or above this the cart is smashed
const WRECK_SHOUTS := ["My whole cart! Who will pay for this?", "Arre baap re, my livelihood!", "Stop! Hey, stop! You're paying for every single mango!",
	"Ya Allah, the whole cart is gone!", "Somebody call the police! Get his number!", "Twenty years I pushed this cart, and you...!"]
const DEBRIS_LIFE := 12.0
const CART_SHOUTS := ["Arre, my tomatoes!", "Are you blind, boss? You own the whole road or what?", "Slowly, anna! Mangoes are not free!",
	"What are you doing? These are fresh bananas, yaar!", "Abbe, go round, na! There's space!"]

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
	var cp := car.global_position
	for a in animals:
		match String(a.kind):
			"cow", "goat":
				_cow_step(a, delta)
			"dog":
				_dog_step(a, delta)
			_:
				_cart_step(a, delta)
		_call(a, delta, cp)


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
		var gone: bool = a.body.global_position.distance_to(p) > DROP
		# a wreck is cleared away once the taxi has left the scene
		if a.state == "wrecked" and a.t <= 0.0 and a.body.global_position.distance_to(p) > 60.0:
			gone = true
		if gone:
			a.body.queue_free()
			animals.remove_at(i)
	if count("cow") < COWS:
		_spawn("cow")
	if count("cart") < CARTS:
		_spawn("cart")
	if count("dog") < DOGS:
		_spawn("dog")
	if count("goat") < GOATS:
		_spawn("goat")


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
	var id := _spot({"cow": COW_STYLES, "cart": CART_STYLES, "dog": DOG_STYLES, "goat": GOAT_STYLES}[kind])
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
	a.call_t = rng.randf_range(2.0, 10.0)
	if kind != "cart":
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var pos := a_pt + left * side * maxf(1.0, half - (1.1 if kind == "cow" else 0.6))
		if not _open_at(pos, 1.2):
			return
		match kind:
			"cow":
				a.body = _make_cow(rng)
			"goat":
				a.body = _make_goat(rng)
			_:
				a.body = _make_dog(rng)
		a.side = side
		a.state = "lie" if rng.randf() < 0.35 else "idle"
		# place before entering the tree: moving a body into place afterwards
		# reads as a huge kinematic shove to anything touching it
		a.body.transform = Transform3D(Basis.looking_at(dir if rng.randf() < 0.5 else -dir, Vector3.UP), to_local(pos))
		add_child(a.body)
	else:
		var pos := a_pt + left * maxf(1.0, half - 1.3)
		if not _open_at(pos, 1.2):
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
			if not _open_at(b.global_position + a.walk_dir * 1.5, 0.6):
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
	if a.state == "wrecked":
		a.t -= delta
		_vendor_step(a, delta)
		return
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
		if not _open_at(b.global_position + dir * 1.8, 0.4):
			# a pole, stall or wall ahead: turn back the way we came
			var f: int = a.from
			a.from = a.to
			a.to = f
			a.erase("half")
			a.state = "stopped"
			a.t = 1.5
			return
		b.global_position += dir * a.speed * delta
		var fwd := -b.global_transform.basis.z
		b.look_at(b.global_position + fwd.lerp(dir, minf(1.0, delta * 2.0)), Vector3.UP)
	a.dir = d


## Room for an animal or cart here: no building, wall, pole or stall
## (anything static on the world layer other than the ground itself).
func _open_at(p: Vector3, margin: float) -> bool:
	if city.in_building(p, margin):
		return false
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space == null:
		return true
	var q := PhysicsPointQueryParameters3D.new()
	q.position = Vector3(p.x, 0.9, p.z)
	q.collision_mask = 1
	q.collide_with_areas = false
	for hit in space.intersect_point(q, 4):
		var c = hit.collider
		if c is StaticBody3D and not String(c.name).begins_with("Ground"):
			return false
	return true


## The player honked: nearby cows get off the road at a trot.
func on_horn(from: Vector3) -> int:
	var moved := 0
	for a in animals:
		if a.kind in ["cow", "goat", "dog"] and a.body.global_position.distance_to(from) < 28.0 and a.state != "walk":
			_cow_cross(a, {"cow": 1.6, "goat": 2.2, "dog": 4.0}[a.kind], from)
			moved += 1
	return moved


## Animals call out now and then while the taxi is close enough to hear.
func _call(a: Dictionary, delta: float, cp: Vector3) -> void:
	if not CALLS.has(a.kind):
		return
	a.call_t = float(a.get("call_t", 5.0)) - delta
	if a.call_t > 0.0:
		return
	var c: Array = CALLS[a.kind]
	a.call_t = rng.randf_range(c[1], c[2])
	if a.body.global_position.distance_to(cp) < 45.0 and Audio.is_cached(c[0]):
		Audio.play_at(c[0], a.body, -8.0, rng.randf_range(0.9, 1.1))


## A street dog: dozes or sits by the kerb; a taxi going past wakes it and it
## gives chase, barking, for a few seconds, then trots back.
func _dog_step(a: Dictionary, delta: float) -> void:
	var b: Node3D = a.body
	var cp := car.global_position
	match String(a.state):
		"chase":
			a.t -= delta
			var to := cp - b.global_position
			to.y = 0
			if a.t <= 0.0 or to.length() > 30.0:
				a.state = "idle"
				a.t = rng.randf_range(10.0, 20.0)
				a.cool = 25.0
				return
			if to.length() > 4.0:
				var step := to.normalized() * minf(7.5, to.length()) * delta
				if _open_at(b.global_position + step * 6.0, 0.4):
					b.global_position += step
				b.look_at(b.global_position + to.normalized(), Vector3.UP)
			a.speed = 7.0
			a.bark_t = float(a.get("bark_t", 0.0)) - delta
			if a.bark_t <= 0.0:
				a.bark_t = rng.randf_range(0.6, 1.3)
				if Audio.is_cached("bark"):
					Audio.play_at("bark", b, -6.0, rng.randf_range(0.95, 1.15))
		"walk":
			_cow_step(a, delta)
		_:
			a.speed = 0.0
			a.cool = maxf(0.0, float(a.get("cool", 0.0)) - delta)
			var off := b.global_position - cp
			off.y = 0
			if a.cool <= 0.0 and off.length() < 14.0 and car.speed_kmh > 15.0 and rng.randf() < 2.4 * delta:
				a.state = "chase"
				a.t = rng.randf_range(3.0, 5.5)
			else:
				_cow_step(a, delta)


## The taxi hit one of us (wired from the car's crash signal).
func on_hit(body: Node, kmh: float) -> void:
	for a in animals:
		if a.body != body:
			continue
		var at: Vector3 = a.body.global_position
		if a.kind in ["cow", "goat", "dog"]:
			var cry: String = {"cow": "moo", "goat": "bleat", "dog": "yelp"}[a.kind]
			Audio.play_at(cry, a.body, -6.0, rng.randf_range(0.9, 1.08))
			_cow_cross(a, {"cow": 1.4, "goat": 2.4, "dog": 5.0}[a.kind], car.global_position)
		elif kmh >= CART_BREAK_KMH and a.state != "wrecked":
			_wreck(a, kmh)
		elif a.state != "wrecked":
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


## Smash a cart: it comes apart in real pieces, the fruit sprays, the vendor
## is knocked flat and the taxi's owner pays for the damage.
func _wreck(a: Dictionary, kmh: float) -> void:
	var b: AnimatableBody3D = a.body
	a.state = "wrecked"
	a.t = 25.0
	b.collision_layer = 0          # the pieces are what you hit now
	var at := b.global_position
	var vel := car.linear_velocity
	for c in b.get_children():
		if c is MeshInstance3D or (c is Node3D and c in b.get_meta("legs", [])):
			c.visible = false
	_debris(b, vel, kmh)
	var parent := get_parent()
	Effects.burst(parent, "fruit", at + Vector3(0, 0.8, 0), vel * 0.4, 2.6)
	Effects.burst(parent, "dust", at, vel * 0.2, 1.2)
	Audio.play_at("crash", b, -9.0, 1.35)
	Audio.play_at("knock", b, -2.0, 0.75)
	# the vendor is thrown clear and lands on his back
	a.vs = "flung"
	a.vv = vel * 0.3 + Vector3(0, clampf(kmh / 10.0, 3.0, 6.0), 0)
	a.shouts = 0
	var pay := clampi(int(kmh * 12.0) / 50 * 50, 250, 900)
	if GameState.spend(pay, "the vendor's cart"):
		GameState.message.emit("You paid ₹%d for the fruit cart you wrecked." % pay, "warn")
	commotion.emit(at)


## Planks, wheels, handles and fruit as loose bodies that tumble and settle.
## They sit on the props layer: they bounce off the road and get shoved
## by cars, but never knock a car about.
func _debris(b: Node3D, vel: Vector3, kmh: float) -> void:
	var xf := b.global_transform
	var wood: Material = null
	var dark := Paint.gouache(Color("#2a2420"), 0.2)
	for c in b.get_children():
		if c is MeshInstance3D and wood == null:
			wood = (c as MeshInstance3D).material_override
	var pieces := [
		[Paint.box(Vector3(0.95, 0.08, 0.7)), wood, Vector3(0, 0.75, -0.6)],
		[Paint.box(Vector3(0.95, 0.08, 0.7)), wood, Vector3(0, 0.75, 0.1)],
		[Paint.box(Vector3(0.95, 0.08, 0.6)), wood, Vector3(0, 0.75, 0.75)],
		[Paint.box(Vector3(0.05, 0.14, 1.9)), wood, Vector3(-0.47, 0.85, 0)],
		[Paint.box(Vector3(0.05, 0.14, 1.9)), wood, Vector3(0.47, 0.85, 0)],
		[Paint.cyl(0.42, 0.42, 0.06, 14), dark, Vector3(-0.55, 0.42, 0.1)],
		[Paint.cyl(0.42, 0.42, 0.06, 14), dark, Vector3(0.55, 0.42, 0.1)],
	]
	for i in 8:
		pieces.append([Paint.sphere(0.11, -1.0, 8), Paint.gouache(Color(FRUIT[rng.randi() % FRUIT.size()]), 0.4), Vector3(rng.randf_range(-0.3, 0.3), 0.95, rng.randf_range(-0.8, 0.8))])
	var push := Vector3(vel.x, 0, vel.z) * 0.55
	for pc in pieces:
		var rb := RigidBody3D.new()
		rb.collision_layer = 8
		rb.collision_mask = 1 | 2 | 8
		rb.mass = 4.0 if pc[0] is BoxMesh else (6.0 if pc[0] is CylinderMesh else 0.3)
		var cs := CollisionShape3D.new()
		if pc[0] is SphereMesh:
			var sph := SphereShape3D.new()
			sph.radius = 0.11
			cs.shape = sph
		elif pc[0] is CylinderMesh:
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.42
			cyl.height = 0.06
			cs.shape = cyl
		else:
			var bx := BoxShape3D.new()
			bx.size = (pc[0] as BoxMesh).size
			cs.shape = bx
		if pc[0] is CylinderMesh:
			cs.rotation = Vector3(0, 0, PI / 2)
		rb.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = pc[0]
		mi.material_override = pc[1]
		if pc[0] is CylinderMesh:
			mi.rotation = Vector3(0, 0, PI / 2)
		rb.add_child(mi)
		rb.transform = Transform3D(xf.basis, xf * (pc[2] as Vector3))   # placed before entering the tree
		add_child(rb)
		var spread := Vector3(rng.randf_range(-1.5, 1.5), rng.randf_range(2.0, 4.5) * clampf(kmh / 30.0, 0.7, 1.6), rng.randf_range(-1.5, 1.5))
		rb.linear_velocity = push + spread
		rb.angular_velocity = Vector3(rng.randf_range(-6, 6), rng.randf_range(-6, 6), rng.randf_range(-6, 6))
		get_tree().create_timer(DEBRIS_LIFE + rng.randf() * 3.0, false).timeout.connect(rb.queue_free)


## The vendor after a smash: thrown, flat on his back, then up and furious.
func _vendor_step(a: Dictionary, delta: float) -> void:
	var v: Node3D = a.body.get_node_or_null("Vendor")
	if v == null or not a.has("vs"):
		return
	var t := Time.get_ticks_msec() * 0.001
	match String(a.vs):
		"flung":
			a.vv.y -= 14.0 * delta
			v.position += (a.body.global_transform.basis.inverse() * (a.vv as Vector3)) * delta
			v.rotation.x = lerpf(v.rotation.x, -PI * 0.5, delta * 6.0)
			FigureBuilder.flail_pose(v, t)
			if v.position.y <= 0.0 and a.vv.y < 0.0:
				v.position.y = 0.0
				a.vs = "down"
				a.vt = 2.6
				v.rotation.x = -PI * 0.5
				FigureBuilder.leap_pose(v, 0.0)
				Effects.burst(get_parent(), "dust", v.global_position, Vector3.ZERO, 0.6)
		"down":
			a.vt -= delta
			if a.vt <= 0.8:
				v.rotation.x = lerpf(v.rotation.x, 0.0, delta * 5.0)
			if a.vt <= 0.0:
				v.rotation.x = 0.0
				a.vs = "angry"
				a.vt = 0.0
		"angry":
			# on his feet, shaking a fist at the taxi, shouting now and then
			FigureBuilder.idle_pose(v, t)
			var face := car.global_position
			face.y = v.global_position.y
			if face.distance_to(v.global_position) > 0.5:
				v.look_at(face, Vector3.UP, true)
			var arm: Node3D = v.get_node_or_null("ArmR")
			if arm:
				arm.rotation.x = -2.6 + sin(t * 20.0) * 0.3
			a.vt -= delta
			if a.vt <= 0.0 and int(a.shouts) < 3 and v.global_position.distance_to(car.global_position) < 40.0:
				a.vt = 3.5
				a.shouts = int(a.shouts) + 1
				var line: String = WRECK_SHOUTS[rng.randi() % WRECK_SHOUTS.size()]
				if hud and hud.has_method("say"):
					hud.say("Fruit vendor", line)
				Voice.speak(line, Voice.profile(false, 45, 1.2, v.get_instance_id()))


# ------------------------------------------------------------------ looks

func _animate(a: Dictionary, t: float) -> void:
	var b: Node3D = a.body
	var legs: Array = b.get_meta("legs", [])
	var moving: bool = a.state in ["walk", "push"]
	var ph := t * (5.0 if a.get("speed", 0.0) > 1.2 else 3.2) + float(b.get_instance_id() % 97)
	if a.kind in ["cow", "goat", "dog"]:
		var body: Node3D = b.get_node("Body")
		var lie: bool = a.state == "lie"
		var drop: float = {"cow": -0.55, "goat": -0.3, "dog": -0.22}[a.kind]
		body.position.y = lerpf(body.position.y, 0.0 if not lie else drop, 0.05)
		if a.kind == "dog" and a.state == "chase":
			moving = true
			ph = t * 11.0
		for i in legs.size():
			var leg: Node3D = legs[i]
			leg.rotation.x = sin(ph + (PI if i % 2 == 0 else 0.0) + (PI * 0.5 if i >= 2 else 0.0)) * 0.45 if moving else 0.0
			leg.visible = not lie or body.position.y > drop * 0.55
		var head: Node3D = b.get_node("Body/Head")
		head.rotation.x = 0.0 if moving else 0.25 + sin(t * 1.3 + ph) * 0.08   # grazing, chewing
		var tail: Node3D = b.get_node("Body/Tail")
		tail.rotation.z = sin(t * (9.0 if a.kind == "dog" else 2.3) + ph) * 0.35
	else:
		var vendor: Node3D = b.get_node_or_null("Vendor")
		if vendor and a.state != "wrecked":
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
	# a rounded barrel and haunches over the box frame, so she isn't a crate on legs
	Paint.part(body, Paint.sphere(0.5, 1.0, 12), hide, Vector3(0, 0.98, 0.05), Vector3.ZERO, Vector3(0.68, 0.66, 1.5))
	Paint.part(body, Paint.sphere(0.3, 0.6, 10), hide, Vector3(0, 1.08, 0.62), Vector3.ZERO, Vector3(1.05, 1.0, 0.9))
	if r.randf() < 0.4:
		# patches on a pale cow
		var patch := Paint.gouache(Color("#3a302a"), 0.2)
		for i in 3:
			var sd := -1.0 if i % 2 == 0 else 1.0
			Paint.part(body, Paint.box(Vector3(0.02, r.randf_range(0.18, 0.3), r.randf_range(0.2, 0.4))), patch, Vector3(sd * 0.345, 1.0 + r.randf_range(-0.1, 0.12), r.randf_range(-0.4, 0.5)))
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.2, -0.85)
	body.add_child(head)
	Paint.part(head, Paint.box(Vector3(0.3, 0.32, 0.55)), hide, Vector3(0, -0.05, -0.25))
	Paint.part(head, Paint.box(Vector3(0.26, 0.18, 0.12)), Paint.gouache(Color("#c99a8a"), 0.3), Vector3(0, -0.13, -0.55))   # soft pink muzzle
	for s2 in [-1, 1]:
		Paint.part(head, Paint.sphere(0.035, -1.0, 6), dark, Vector3(s2 * 0.15, 0.02, -0.3))
		Paint.part(head, Paint.sphere(0.02, -1.0, 5), dark, Vector3(s2 * 0.05, -0.14, -0.615))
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


## A four-legged animal built like the cow: Body, Body/Head, Body/Tail, legs.
static func _quad(name: String, size: Vector3, hide: Material, leg_h: float, leg_r: float, coll: Vector3) -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.name = name
	b.sync_to_physics = false
	b.collision_layer = 2
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = coll
	cs.shape = box
	cs.position = Vector3(0, coll.y * 0.5 + 0.05, 0)
	b.add_child(cs)
	var body := Node3D.new()
	body.name = "Body"
	b.add_child(body)
	Paint.part(body, Paint.box(size), hide, Vector3(0, leg_h + size.y * 0.5, 0))
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, leg_h + size.y * 0.9, -size.z * 0.55)
	body.add_child(head)
	var tail := Node3D.new()
	tail.name = "Tail"
	tail.position = Vector3(0, leg_h + size.y * 0.8, size.z * 0.5)
	body.add_child(tail)
	var legs := []
	for z in [-size.z * 0.36, size.z * 0.36]:
		for sd in [-1, 1]:
			var leg := Node3D.new()
			leg.position = Vector3(sd * size.x * 0.32, leg_h, z)
			body.add_child(leg)
			Paint.part(leg, Paint.cyl(leg_r, leg_r * 0.85, leg_h, 6), hide, Vector3(0, -leg_h * 0.5, 0))
			legs.append(leg)
	b.set_meta("legs", legs)
	return b


static func _make_dog(r: RandomNumberGenerator) -> AnimatableBody3D:
	var hide := Paint.gouache(Color(DOG_COLORS[r.randi() % DOG_COLORS.size()]), 0.15)
	var dark := Paint.gouache(Color("#2a2220"), 0.2)
	var b := _quad("Dog", Vector3(0.26, 0.26, 0.7), hide, 0.34, 0.035, Vector3(0.35, 0.6, 0.8))
	var head: Node3D = b.get_node("Body/Head")
	Paint.part(head, Paint.box(Vector3(0.2, 0.2, 0.24)), hide, Vector3(0, 0.02, -0.06))
	Paint.part(head, Paint.box(Vector3(0.12, 0.1, 0.14)), hide, Vector3(0, -0.04, -0.24))
	Paint.part(head, Paint.box(Vector3(0.05, 0.04, 0.03)), dark, Vector3(0, -0.01, -0.32))
	for sd in [-1, 1]:
		Paint.part(head, Paint.sphere(0.018, -1.0, 5), dark, Vector3(sd * 0.06, 0.06, -0.17))
	# a deep chest and a tucked waist; some community dogs wear a collar
	var torso: Node3D = b.get_node("Body")
	Paint.part(torso, Paint.sphere(0.2, 0.4, 10), hide, Vector3(0, 0.5, -0.18), Vector3.ZERO, Vector3(0.75, 0.85, 1.0))
	if r.randf() < 0.35:
		Paint.part(head, Paint.cyl(0.085, 0.085, 0.04, 8), Paint.gouache(Color(["#c4473e", "#3e6fc4", "#f2c230"][r.randi() % 3]), 0.4), Vector3(0, -0.06, 0.05), Vector3(0.4, 0, 0))
	for sd in [-1, 1]:
		Paint.part(head, Paint.prism(Vector3(0.07, 0.1, 0.03)), hide, Vector3(sd * 0.07, 0.15, -0.02))
	var tail: Node3D = b.get_node("Body/Tail")
	Paint.part(tail, Paint.cyl(0.02, 0.03, 0.3, 5), hide, Vector3(0, 0.1, 0.08), Vector3(-0.7, 0, 0))
	return b


static func _make_goat(r: RandomNumberGenerator) -> AnimatableBody3D:
	var hide := Paint.gouache(Color(GOAT_COLORS[r.randi() % GOAT_COLORS.size()]), 0.12)
	var dark := Paint.gouache(Color("#2a2420"), 0.2)
	var horn := Paint.gouache(Color("#8a7a62"), 0.3)
	var b := _quad("Goat", Vector3(0.32, 0.34, 0.8), hide, 0.42, 0.035, Vector3(0.4, 0.8, 0.95))
	var head: Node3D = b.get_node("Body/Head")
	Paint.part(head, Paint.box(Vector3(0.16, 0.2, 0.28)), hide, Vector3(0, 0.06, -0.1))
	Paint.part(head, Paint.box(Vector3(0.05, 0.12, 0.05)), dark, Vector3(0, -0.1, -0.2))
	for sd in [-1, 1]:
		Paint.part(head, Paint.sphere(0.02, -1.0, 5), dark, Vector3(sd * 0.075, 0.1, -0.12))
	var torso: Node3D = b.get_node("Body")
	Paint.part(torso, Paint.sphere(0.25, 0.5, 10), hide, Vector3(0, 0.6, 0), Vector3.ZERO, Vector3(0.7, 0.72, 1.6))
	for sd in [-1, 1]:
		Paint.part(head, Paint.cyl(0.01, 0.025, 0.16, 5), horn, Vector3(sd * 0.05, 0.22, -0.02), Vector3(0.6, 0, 0))
		Paint.part(head, Paint.box(Vector3(0.14, 0.04, 0.06)), hide, Vector3(sd * 0.13, 0.08, -0.04))
	var tail: Node3D = b.get_node("Body/Tail")
	Paint.part(tail, Paint.box(Vector3(0.05, 0.12, 0.04)), hide, Vector3(0, 0.04, 0.02))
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
