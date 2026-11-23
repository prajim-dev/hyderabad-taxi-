extends Node
## Whole-map audit: drives the taxi on autopilot through every district and
## checks the objects, people and cars around it. Fails on anything broken:
## people inside walls or floating, cars flipped or sunk, props inside
## buildings or on the carriageway, NaN positions, or the taxi getting stuck.
## Run: godot --headless --path . res://tests/map_audit.tscn  (exit 0 = pass)
## Pass `-- --shots` with a display to save a picture of each district.

const DRIVE_S := 6.0
var fails := 0
var shots := false


func _ready() -> void:
	shots = "--shots" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute("user://shots/audit")
	var world: Node = load("res://scenes/city/world.tscn").instantiate()
	add_child(world)
	while not world.get("ready_to_play"):
		await get_tree().process_frame
	while Story.is_busy():
		world.dialogue._end()
		await get_tree().process_frame
	var city: CityBuilder = world.city
	var car: Vehicle = world.car
	var space := car.get_world_3d().direct_space_state
	_audit_props(world, city, space)
	_audit_services(city, space)
	car.is_player = false
	for d in city.districts:
		await _audit_district(world, city, car, d, space)
	print("== map audit: %d problem(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func _bad(msg: String) -> void:
	fails += 1
	print("  FAIL " + msg)


func _ok(msg: String) -> void:
	print("  ok   " + msg)


func _finite(v: Vector3) -> bool:
	return is_finite(v.x) and is_finite(v.y) and is_finite(v.z)


func _solid_at(space: PhysicsDirectSpaceState3D, p: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = p
	q.collision_mask = 1
	q.collide_with_areas = false
	for hit in space.intersect_point(q, 4):
		var c = hit.collider
		# the ground and road slabs are solid underfoot, not walls
		if c is StaticBody3D and String(c.name).begins_with("Ground"):
			continue
		return true
	return false


func _solid_name(space: PhysicsDirectSpaceState3D, p: Vector3) -> String:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = p
	q.collision_mask = 1
	var names := []
	for hit in space.intersect_point(q, 4):
		names.append(String(hit.collider.name))
	return "/".join(names)


func _audit_props(world: Node, city: CityBuilder, space: PhysicsDirectSpaceState3D) -> void:
	print("== street props")
	var props: StreetProps = world.props
	var inside := 0
	var on_road := 0
	var floating := 0
	var examples := []
	var by_kind := {}
	for p in props.props:
		var xf: Transform3D = p.xf
		var at := xf.origin
		if not _finite(at):
			_bad("prop %s has a broken position" % p.kind)
			continue
		if at.y < -0.3 or at.y > 1.2:
			floating += 1
		if _solid_at(space, at + Vector3(0, 0.35, 0)):
			inside += 1
			if examples.size() < 8:
				examples.append("%s at %s in %s" % [p.kind, at.round(), _solid_name(space, at + Vector3(0, 0.35, 0))])
		# cones and barricades mark police checkpoints on purpose
		if not p.kind in ["cone", "barricade"] and city._box_on_road(at, Basis.IDENTITY, Vector3(0.4, 1, 0.4), -0.6):
			on_road += 1
			by_kind[p.kind] = by_kind.get(p.kind, 0) + 1
	var n: int = props.props.size()
	if not by_kind.is_empty():
		print("  in the carriageway by kind: %s" % by_kind)
	print("  %d props: %d inside solids, %d in the carriageway, %d floating" % [n, inside, on_road, floating])
	if inside > 0:
		_bad("too many props inside walls: %s" % ", ".join(examples))
	else:
		_ok("props stand clear of walls")
	if on_road > n / 100:
		_bad("%d props stand in the carriageway" % on_road)
	else:
		_ok("props keep off the carriageway")
	if floating > 0:
		_bad("%d props float or sink" % floating)
	else:
		_ok("props sit on the ground")


func _audit_services(city: CityBuilder, space: PhysicsDirectSpaceState3D) -> void:
	print("== service stops")
	var blocked := []
	for s in city.services:
		var p: Vector3 = s.pos
		if _solid_at(space, p + Vector3(0, 0.6, 0)):
			blocked.append(s.name)
	if blocked.is_empty():
		_ok("all %d service pads are drivable" % city.services.size())
	else:
		_bad("service pads blocked: %s" % ", ".join(blocked))


func _audit_district(world: Node, city: CityBuilder, car: Vehicle, d: Dictionary, space: PhysicsDirectSpaceState3D) -> void:
	print("== %s" % d.name)
	var id: int = city.net.nearest(d.center, float(d.radius))
	if id < 0:
		_bad("%s has no roads near its centre" % d.name)
		return
	var start: Vector3 = city.net.points[id]
	var nbs: Array = city.net.neighbours(id)
	var dir := Vector3.FORWARD
	if nbs.size() > 0:
		dir = (city.net.points[nbs[0]] - start).normalized()
	car.place(start + Vector3(0, 0.8, 0), dir)
	await get_tree().physics_frame
	world.cam.snap()
	# drive away from the centre towards the far side of the district
	var goal: Vector3 = d.center + (start - d.center).normalized() * -float(d.radius) * 0.7
	for c in car.get_children():
		if c is AIDriver:
			c.queue_free()
	var ai := AIDriver.new()
	ai.car = car
	ai.path = city.net.route(start, goal)
	ai.skill = 0.8
	car.add_child(ai)
	var moved := 0.0
	var last := car.global_position
	var t := 0.0
	var worst_tilt := 1.0
	while t < DRIVE_S:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		moved += car.global_position.distance_to(last)
		last = car.global_position
		worst_tilt = minf(worst_tilt, car.global_transform.basis.y.y)
	ai.queue_free()
	if not _finite(car.global_position) or car.global_position.y < -1.0 or car.global_position.y > 12.0:
		_bad("taxi fell out of the world at %s" % car.global_position)
	elif worst_tilt < 0.3:
		_bad("taxi rolled over (up.y %.2f)" % worst_tilt)
	elif moved < 15.0:
		var touching := []
		for b in car.get_colliding_bodies():
			touching.append(String(b.name))
		_bad("taxi only moved %.0f m in %.0f s (stuck?) near %s, touching %s, route %d points" % [moved, DRIVE_S, car.global_position.round(), touching, ai.path.size()])
	else:
		_ok("taxi drove %.0f m, steady" % moved)
	# people around
	var peds: PedestrianManager = world.peds
	var in_wall := 0
	var odd := 0
	for pd in peds.peds:
		if not is_instance_valid(pd.node):
			continue
		var p: Vector3 = pd.node.global_position
		if not _finite(p) or (pd.state != "flung" and (p.y < -0.3 or p.y > 1.6)):
			odd += 1
		elif pd.state != "flung" and _solid_at(space, p + Vector3(0, 0.9, 0)):
			in_wall += 1
	if in_wall + odd > 0:
		_bad("%d people inside walls, %d floating or sunk (of %d)" % [in_wall, odd, peds.peds.size()])
	else:
		_ok("%d people on their feet in the open" % peds.peds.size())
	# traffic around
	var flipped := 0
	var sunk := 0
	var walled := 0
	var nt := 0
	for tc in world.traffic._cars:
		if not is_instance_valid(tc):
			continue
		nt += 1
		var p: Vector3 = tc.global_position
		if not _finite(p) or p.y < -0.6 or p.y > 6.0:
			sunk += 1
		elif tc.global_transform.basis.y.y < 0.4:
			flipped += 1
		elif _solid_at(space, p + Vector3(0, 1.0, 0)):
			walled += 1
	if flipped > 0:
		# a car the taxi just knocked over is set back on its wheels after
		# 2 s, so only count the ones still on their side after that
		for i in 200:
			await get_tree().physics_frame
		flipped = 0
		for tc in world.traffic._cars:
			if is_instance_valid(tc) and _finite(tc.global_position) and tc.global_transform.basis.y.y < 0.4:
				flipped += 1
	if flipped + sunk + walled > 0:
		_bad("traffic: %d flipped, %d sunk or flying, %d inside walls (of %d)" % [flipped, sunk, walled, nt])
	else:
		_ok("%d traffic vehicles upright on the road" % nt)
	# cows and hand carts
	var lbad := 0
	var nl := 0
	for an in world.life.animals:
		if not is_instance_valid(an.body):
			continue
		nl += 1
		var p: Vector3 = an.body.global_position
		if not _finite(p) or p.y < -0.3 or p.y > 1.5 or _solid_at(space, p + Vector3(0, 0.9, 0)) or city.in_building(p, 0.0):
			lbad += 1
	if lbad > 0:
		_bad("%d of %d cows and carts inside walls or floating" % [lbad, nl])
	else:
		_ok("%d animals and carts in the open" % nl)
	if shots and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://shots/audit/%s.png" % d.id)
