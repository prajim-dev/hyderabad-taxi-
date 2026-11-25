extends Node
## Invisible-wall audit: every solid shape the taxi can hit (layer 1, apart
## from the flat ground) must sit inside something you can see. For each
## shape it samples points inside it and checks they fall within the bounds
## of a drawn mesh or multimesh instance. A shape with many uncovered points
## is an invisible wall, a random stop on a kerb or a turn.
## Then it drives the taxi on autopilot through every district and reports
## any sudden stop or crash against something that isn't drawn.
## Run: godot --headless --path . res://tests/collider_audit.tscn  (exit 0 = pass)

const CELL := 24.0
const GROW := 0.35          # visual bounds are padded a little
const MAX_UNCOVERED := 0.25 # share of a shape's touchable surface allowed away from any drawn surface
const DRIVE_S := 14.0

var fails := 0
var _vis := {}              # Vector2i cell -> Array[AABB]


func _ready() -> void:
	# audit the shortest draw distance (the Low preset): that is where a
	# batch's draw range is most likely to hide something solid
	Settings.preset.draw_distance = float(Settings.PRESETS.low.draw_distance)
	var world: Node = load("res://scenes/city/world.tscn").instantiate()
	add_child(world)
	while not world.get("ready_to_play"):
		await get_tree().process_frame
	while Story.is_busy():
		world.dialogue._end()
		await get_tree().process_frame
	for i in 10:
		await get_tree().physics_frame
	# multimesh instance transforms only exist with a real renderer, so the
	# shape check needs a display (CI runs it under xvfb with opengl3)
	if DisplayServer.get_name() == "headless":
		_ok("shape check skipped: run with a display to check every solid shape")
	else:
		_index_visuals(world)
		await _build_visual_space(world)
		_audit_shapes(world)
		_audit_ranges(world)
	if not "--no-drive" in OS.get_cmdline_user_args():
		await _drive_audit(world)
	if _vspace.is_valid():
		_free_visual_space()
	print("== collider audit: %d problem(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func _bad(msg: String) -> void:
	fails += 1
	print("  FAIL " + msg)


func _ok(msg: String) -> void:
	print("  ok   " + msg)


# ------------------------------------------------------------------ visuals

func _add_vis(box: AABB) -> void:
	box = box.grow(GROW)
	if box.size.x > 3000.0 or box.size.z > 3000.0:
		return      # the ground plane and sky cover everything; ignore them
	for x in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
		for z in range(floori(box.position.z / CELL), floori(box.end.z / CELL) + 1):
			var k := Vector2i(x, z)
			if not _vis.has(k):
				_vis[k] = []
			_vis[k].append(box)


func _index_visuals(root: Node) -> void:
	var n := 0
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for c in node.get_children():
			stack.append(c)
		if node is MeshInstance3D and node.mesh:
			_add_vis(node.global_transform * node.mesh.get_aabb())
			n += 1
		if node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
			var mm: MultiMesh = node.multimesh
			var base: AABB = mm.mesh.get_aabb()
			var count := mm.instance_count   # far districts are culled by visible_instance_count; check them all
			for i in count:
				_add_vis(node.global_transform * mm.get_instance_transform(i) * base)
				n += 1
	_ok("indexed %d drawn objects in %d cells" % [n, _vis.size()])


func _covered(p: Vector3) -> bool:
	for box: AABB in _vis.get(Vector2i(floori(p.x / CELL), floori(p.z / CELL)), []):
		if box.has_point(p):
			return true
	return false


# ------------------------------------------------------------------ drawn surfaces

## A separate physics space holding every drawn surface as triangles, so
## coverage is tested against what is really drawn, not against bounding
## boxes: one street mesh spans a whole district, and its box would hide any
## low invisible ledge on the road.
var _vspace: RID
var _vbodies := []
var _vstate: PhysicsDirectSpaceState3D
var _probe := SphereShape3D.new()
var _tri_cache := {}        # Mesh -> ConcavePolygonShape3D


func _tri_shape(m: Mesh) -> Shape3D:
	if not _tri_cache.has(m):
		var s: ConcavePolygonShape3D = m.create_trimesh_shape()
		if s:
			s.backface_collision = true
		_tri_cache[m] = s
	return _tri_cache[m]


func _vis_add(s: Shape3D, xf: Transform3D) -> void:
	if s == null:
		return
	var b := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(b, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_add_shape(b, s.get_rid(), xf)
	PhysicsServer3D.body_set_space(b, _vspace)
	_vbodies.append(b)


func _build_visual_space(root: Node) -> void:
	_vspace = PhysicsServer3D.space_create()
	PhysicsServer3D.space_set_active(_vspace, true)
	var n := 0
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Node3D and not node.visible:
			continue      # a hidden branch draws nothing
		for c in node.get_children():
			stack.append(c)
		if node is MeshInstance3D and node.mesh:
			if (node.global_transform * node.mesh.get_aabb()).size.x > 3000.0:
				continue  # the ground plane
			_vis_add(_tri_shape(node.mesh), node.global_transform)
			n += 1
		elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
			var mm: MultiMesh = node.multimesh
			var s := _tri_shape(mm.mesh)
			for i in mm.instance_count:
				var ixf: Transform3D = mm.get_instance_transform(i)
				if ixf.basis.determinant() == 0.0:
					continue   # a hidden (knocked) copy
				_vis_add(s, node.global_transform * ixf)
				n += 1
	for i in 3:
		await get_tree().physics_frame
	_vstate = PhysicsServer3D.space_get_direct_state(_vspace)
	_probe.radius = 0.3
	_ok("drawn surfaces as triangles: %d objects" % n)


func _free_visual_space() -> void:
	for b in _vbodies:
		PhysicsServer3D.free_rid(b)
	_vbodies.clear()
	PhysicsServer3D.free_rid(_vspace)


## Is a drawn surface within 0.3 m of p, or is p closed in by drawn
## surfaces on every side (inside a building or a pillar)?
func _seen(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform = Transform3D(Basis(), p)
	if not _vstate.intersect_shape(q, 1).is_empty():
		return true
	# inside something drawn (a building, a hill, a rock heap): coming in
	# from outside, from above and from most sides, a drawn outer surface is
	# met before reaching p
	var from_above := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 120.0, p)
	if _vstate.intersect_ray(from_above).is_empty():
		return false
	var sides := 0
	for d in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		if not _vstate.intersect_ray(PhysicsRayQueryParameters3D.create(p + d * 120.0, p)).is_empty():
			sides += 1
	return sides >= 3


# ------------------------------------------------------------------ shapes

## Points on the outside of a shape (in its local space): where the taxi
## would touch it.
static func _surface_points(shape: Shape3D) -> Array:
	var out := []
	var g := [-0.4, 0.0, 0.4]
	if shape is BoxShape3D:
		var h: Vector3 = shape.size * 0.5
		for ax in 3:
			for sg in [-1.0, 1.0]:
				for a in g:
					for b in g:
						var v := Vector3.ZERO
						v[ax] = sg * h[ax]
						v[(ax + 1) % 3] = a * 2.0 * h[(ax + 1) % 3]
						v[(ax + 2) % 3] = b * 2.0 * h[(ax + 2) % 3]
						out.append(v)
	elif shape is SphereShape3D:
		var r: float = shape.radius
		for d in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK,
				Vector3(1, 1, 1), Vector3(-1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)]:
			out.append(d.normalized() * r)
	elif shape is CylinderShape3D or shape is CapsuleShape3D:
		var r: float = shape.radius
		var h: float = shape.height
		for k in 8:
			var a := TAU * k / 8.0
			for y in [-0.35, 0.0, 0.35]:
				out.append(Vector3(cos(a) * r, y * h, sin(a) * r))
		out.append(Vector3(0, h * 0.5, 0))
	elif shape is ConvexPolygonShape3D:
		var hp: PackedVector3Array = shape.points
		var c := Vector3.ZERO
		for q in hp:
			c += q
		c /= maxf(1.0, hp.size())
		for q in hp:
			out.append(c.lerp(q, 0.97))
	elif shape is ConcavePolygonShape3D:
		var f: PackedVector3Array = shape.get_faces()
		var tris := f.size() / 3
		var step := maxi(1, tris / 400)
		for t in range(0, tris, step):
			out.append((f[t * 3] + f[t * 3 + 1] + f[t * 3 + 2]) / 3.0)
	return out


## Can this body stop the taxi? The taxi is on layer 2 and looks at layers
## 1 and 2; a pair touches when either one's mask has the other's layer.
static func _blocks_taxi(body: CollisionObject3D) -> bool:
	return (body.collision_layer & (1 | 2)) != 0 or (body.collision_mask & 2) != 0


func _audit_shapes(root: Node) -> void:
	var checked := 0
	var bad := []
	var hidden := []
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for c in node.get_children():
			stack.append(c)
		if not (node is CollisionShape3D) or node.disabled or node.shape == null:
			continue
		var body := node.get_parent() as CollisionObject3D
		if body == null or body is Area3D or not _blocks_taxi(body):
			continue
		if body is Vehicle and body.is_player:
			continue
		if String(body.name).begins_with("Ground") or node.shape is WorldBoundaryShape3D:
			continue
		# a solid thing that is switched off from view entirely
		if not body.is_visible_in_tree():
			hidden.append("%s (%s) at %s" % [body.name, body.get_class(), body.global_position.round()])
			continue
		if body is RigidBody3D or body is CharacterBody3D or body is AnimatableBody3D or body is Vehicle:
			continue    # moving things (cars, animals, carts) carry their own drawn model
		var pts := _surface_points(node.shape)
		var xf: Transform3D = node.global_transform
		var tried := 0
		var miss := 0
		var where := Vector3.ZERO
		for p in pts:
			var wp: Vector3 = xf * p
			if wp.y < 0.08 or wp.y > 2.4:
				continue    # under the tyres or over the roof
			tried += 1
			if not _seen(wp):
				miss += 1
				where = wp
		if tried == 0:
			continue
		checked += 1
		if float(miss) / float(tried) > MAX_UNCOVERED:
			bad.append("%s/%s (%s) %d%% unseen, e.g. at %s" % [body.name, node.name, node.shape.get_class(), int(100.0 * miss / tried), where.snapped(Vector3(0.1, 0.1, 0.1))])
	if hidden.is_empty():
		_ok("no hidden object can still stop the taxi")
	else:
		_bad("%d hidden objects can still stop the taxi:" % hidden.size())
		for h in hidden.slice(0, 20):
			print("       " + h)
	if bad.is_empty():
		_ok("%d solid shapes, all drawn where the taxi can touch them" % checked)
	else:
		_bad("%d of %d solid shapes are partly invisible:" % [bad.size(), checked])
		var tally := {}
		for b in bad:
			var nm: String = String(b).get_slice("/", 0).rstrip("0123456789_")
			tally[nm] = int(tally.get(nm, 0)) + 1
		print("       by body: ", tally)
		for i in mini(bad.size(), 40):
			print("       " + bad[i])


# ------------------------------------------------------------------ draw ranges

## Godot hides a geometry instance by the camera's distance to the centre
## of its bounds. A batch spread over a big area (one multimesh for the
## whole city) can hide copies right next to the camera, while their
## colliders stay: solid things you can't see. Every batch with a draw range
## must show each of its copies to at least REACH metres from the camera.
const REACH := 60.0

func _audit_ranges(root: Node) -> void:
	var checked := 0
	var bad := []
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for c in node.get_children():
			stack.append(c)
		if not (node is GeometryInstance3D) or node.visibility_range_end <= 0.0:
			continue
		var origins := PackedVector3Array()
		var box := AABB()
		var first := true
		if node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
			var mm: MultiMesh = node.multimesh
			var base: AABB = mm.mesh.get_aabb()
			for i in mm.instance_count:
				var xf: Transform3D = node.global_transform * mm.get_instance_transform(i)
				var ab: AABB = xf * base
				if ab.size.length() < 0.001:
					continue     # a hidden (knocked) copy
				origins.append(ab.get_center())
				box = ab if first else box.merge(ab)
				first = false
		elif node is MeshInstance3D and node.mesh:
			box = node.global_transform * node.mesh.get_aabb()
			origins.append(box.position)
			origins.append(box.end)
			first = false
		if first:
			continue
		checked += 1
		var centre := box.get_center()
		var far := 0.0
		for o in origins:
			far = maxf(far, Vector2(o.x - centre.x, o.z - centre.z).length())
		if far + REACH > node.visibility_range_end:
			bad.append("%s (copies up to %.0f m from the batch centre, range %.0f m)" % [node.get_path(), far, node.visibility_range_end])
	if bad.is_empty():
		_ok("%d drawn batches with a draw range all show their copies within %.0f m" % [checked, REACH])
	else:
		_bad("%d of %d batches can hide copies near the camera:" % [bad.size(), checked])
		for i in mini(bad.size(), 25):
			print("       " + bad[i])


# ------------------------------------------------------------------ driving

func _drive_audit(world: Node) -> void:
	var city: CityBuilder = world.city
	var car: Vehicle = world.car
	car.is_player = false
	var stops := []
	var crashes := []
	var on_crash := func(dv: float, other: Node):
		if other == null or String(other.name).begins_with("Ground"):
			crashes.append("crash with only the ground (%.1f m/s) at %s" % [dv, car.global_position.round()])
		elif not _drawn_near(other, car.global_position):
			crashes.append("hit undrawn %s at %s" % [other.name, car.global_position.round()])
	car.crashed.connect(on_crash)
	for d in city.districts:
		var id: int = city.net.nearest(d.center, float(d.radius))
		if id < 0:
			continue
		var start: Vector3 = city.net.points[id]
		var nbs: Array = city.net.neighbours(id)
		var dir := Vector3.FORWARD
		if nbs.size() > 0:
			dir = (city.net.points[nbs[0]] - start).normalized()
		world.traffic.clear_near(PackedVector3Array([start]), 400.0, Vector3.ZERO, 0.0)
		car.place(start + Vector3(0, 0.8, 0), dir)
		for i in 5:
			await get_tree().physics_frame
		for c in car.get_children():
			if c is AIDriver:
				c.queue_free()
		var goal: Vector3 = d.center + (start - d.center).normalized() * -float(d.radius) * 0.8
		var ai := AIDriver.new()
		ai.car = car
		ai.path = city.net.route(start, goal)
		ai.skill = 1.0
		car.add_child(ai)
		var t := 0.0
		var hist := []
		var win := []
		var ctl := []
		while t < DRIVE_S:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			# real ground speed, not forward speed: a car spinning out on a fast
			# turn loses forward speed without stopping, and that is no ghost
			hist.append(Vector2(car.linear_velocity.x, car.linear_velocity.z).length() * 3.6)
			var touching := {}
			for b in car.get_colliding_bodies() + car.touching:
				if is_instance_valid(b):
					touching[String(b.name)] = b
			win.append(touching)
			ctl.append("t%.1f b%.1f h%d" % [car.throttle, car.brake, int(car.handbrake)])
			if hist.size() > 15:
				hist.pop_front()
				win.pop_front()
				ctl.pop_front()
			# lost 18+ km/h within a quarter second while not braking hard
			if hist.size() == 15 and hist[0] - hist[14] > 18.0:
				var what := {}
				for w in win:
					for k in w:
						what[k] = w[k]
				var visible_hit := false
				for k in what:
					if _drawn_near(what[k], car.global_position):
						visible_hit = true
				if not visible_hit:
					stops.append("%s: %.0f -> %.0f km/h at %s touching [%s] controls %s -> %s" % [d.id, hist[0], hist[14], car.global_position.round(), ", ".join(what.keys()), ctl[0], ctl[14]])
				hist.clear()
				win.clear()
				ctl.clear()
		ai.queue_free()
	car.crashed.disconnect(on_crash)
	if stops.is_empty():
		_ok("no sudden stops against anything unseen on the drive through %d districts" % city.districts.size())
	else:
		_bad("%d sudden stops with nothing visible in the way:" % stops.size())
		for s in stops:
			print("       " + s)
	if crashes.is_empty():
		_ok("no crashes from kerbs, landings or undrawn objects")
	else:
		_bad("%d crashes from kerbs, landings or undrawn objects:" % crashes.size())
		for s in crashes.slice(0, 20):
			print("       " + s)


## Is there something drawn at the contact (near the car, within the body)?
func _drawn_near(body: Node, at: Vector3) -> bool:
	if _vstate == null:
		return true     # headless: no drawn index, so only contact-free stops count
	if body is RigidBody3D or body is CharacterBody3D or body is AnimatableBody3D:
		return true     # moving things (traffic, animals, debris) are always drawn
	if body is Vehicle or body is TrafficCar:
		return true
	for dx in [-2.5, 0.0, 2.5]:
		for dz in [-2.5, 0.0, 2.5]:
			for y in [0.4, 1.0]:
				if _seen(at + Vector3(dx, y, dz)):
					return true
	return false
