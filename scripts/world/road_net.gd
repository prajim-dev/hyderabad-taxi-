class_name RoadNet
extends RefCounted
## The drivable road graph: every arterial and street as nodes and edges.
## Used for GPS routes, race routes, traffic and snapping things to roads.

var astar := AStar3D.new()
var points: Array[Vector3] = []
var widths: Array[float] = []
var district_of: Array[String] = []
var limits: Array[int] = []      # speed limit in km/h per point (set by CityBuilder)
var _next_id := 0
var _closures := {}      # tag -> Array[int]: road points shut by a city event
var _grid := {}          # spatial hash: Vector2i -> Array[int]
const CELL := 60.0


func add_point(p: Vector3, width: float, district := "") -> int:
	var id := _next_id
	_next_id += 1
	astar.add_point(id, p)
	points.append(p)
	widths.append(width)
	district_of.append(district)
	limits.append(40)
	var key := _key(p)
	if not _grid.has(key):
		_grid[key] = []
	_grid[key].append(id)
	return id


func connect_points(a: int, b: int) -> void:
	if a != b and not astar.are_points_connected(a, b):
		astar.connect_points(a, b)


func _key(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


## Add a polyline; returns the ids of its points in order.
func add_polyline(pts: PackedVector3Array, width: float, district := "", closed := false) -> Array[int]:
	var ids: Array[int] = []
	for p in pts:
		ids.append(add_point(p, width, district))
	for i in ids.size() - 1:
		connect_points(ids[i], ids[i + 1])
	if closed and ids.size() > 2:
		connect_points(ids[-1], ids[0])
	return ids


func nearest(p: Vector3, max_dist := 400.0) -> int:
	var best := -1
	var bd := max_dist * max_dist
	var k := _key(p)
	var rings := int(ceil(max_dist / CELL))
	for dx in range(-rings, rings + 1):
		for dz in range(-rings, rings + 1):
			var key := Vector2i(k.x + dx, k.y + dz)
			if not _grid.has(key):
				continue
			for id in _grid[key]:
				var d := points[id].distance_squared_to(p)
				if d < bd:
					bd = d
					best = id
	if best == -1 and max_dist < 5000.0 and points.size() > 0:
		return nearest(p, max_dist * 4.0)
	return best


func near_ids(p: Vector3, radius: float) -> Array[int]:
	var out: Array[int] = []
	var k := _key(p)
	var rings := int(ceil(radius / CELL))
	for dx in range(-rings, rings + 1):
		for dz in range(-rings, rings + 1):
			var key := Vector2i(k.x + dx, k.y + dz)
			if _grid.has(key):
				for id in _grid[key]:
					if points[id].distance_to(p) <= radius:
						out.append(id)
	return out


## Join points of different polylines that lie close together (intersections).
func weld(radius: float) -> void:
	for id in points.size():
		for other in near_ids(points[id], radius):
			if other != id and absf(points[other].y - points[id].y) < 2.0:
				connect_points(id, other)


func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := nearest(from)
	var b := nearest(to)
	if a == -1 or b == -1:
		return PackedVector3Array([from, to])
	# start and end always count as open, so a taxi standing in a closure
	# (or a fare dropped inside one) still gets a way out
	var a_shut := astar.is_point_disabled(a)
	var b_shut := astar.is_point_disabled(b)
	astar.set_point_disabled(a, false)
	astar.set_point_disabled(b, false)
	var path := astar.get_point_path(a, b)
	astar.set_point_disabled(a, a_shut)
	astar.set_point_disabled(b, b_shut)
	if path.is_empty() and not _closures.is_empty():
		# no way around: go through the closure rather than nowhere
		_apply_closures(false)
		path = astar.get_point_path(a, b)
		_apply_closures(true)
	if path.is_empty():
		return PackedVector3Array([from, to])
	return path


## Shut (or reopen, with an empty list) the road points an event is using.
## GPS routes go around them; traffic avoids turning into them.
func set_closed(tag: String, ids: Array) -> void:
	_apply_closures(false)
	if ids.is_empty():
		_closures.erase(tag)
	else:
		_closures[tag] = ids.duplicate()
	_apply_closures(true)


func is_closed(id: int) -> bool:
	return id >= 0 and id < points.size() and astar.is_point_disabled(id)


func closed_ids() -> Array:
	var out := []
	for tag in _closures:
		for id in _closures[tag]:
			if not id in out:
				out.append(id)
	return out


func _apply_closures(on: bool) -> void:
	for tag in _closures:
		for id in _closures[tag]:
			astar.set_point_disabled(int(id), on)


## Resample a path into evenly spaced points (for checkpoints and AI lines).
static func resample(path: PackedVector3Array, step: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	if path.size() == 0:
		return out
	out.append(path[0])
	var carry := 0.0
	for i in path.size() - 1:
		var a := path[i]
		var b := path[i + 1]
		var seg := a.distance_to(b)
		var t := step - carry
		while t <= seg:
			out.append(a.lerp(b, t / seg))
			t += step
		carry = seg - (t - step)
	if out[out.size() - 1].distance_to(path[path.size() - 1]) > step * 0.3:
		out.append(path[path.size() - 1])
	return out


static func path_length(path: PackedVector3Array) -> float:
	var l := 0.0
	for i in path.size() - 1:
		l += path[i].distance_to(path[i + 1])
	return l


func random_point(rng: RandomNumberGenerator) -> int:
	return rng.randi() % points.size()


func neighbours(id: int) -> PackedInt64Array:
	return astar.get_point_connections(id)


## Where a position sits relative to the nearest stretch of road.
## Returns {id, dist (m from the centre line), half_width, tangent, side
## (+ = left of the tangent), limit}. Empty when there is no road nearby.
func road_info(p: Vector3, search := 40.0) -> Dictionary:
	var id := nearest(p, search)
	if id < 0:
		return {}
	var best_d := INF
	var best_t := Vector3.FORWARD
	var best_side := 0.0
	var a := points[id]
	for nb in neighbours(id):
		var b := points[nb]
		var ab := Vector3(b.x - a.x, 0, b.z - a.z)
		var len2 := ab.length_squared()
		if len2 < 0.01:
			continue
		var ap := Vector3(p.x - a.x, 0, p.z - a.z)
		var t := clampf(ap.dot(ab) / len2, 0.0, 1.0)
		var closest := Vector3(a.x, 0, a.z) + ab * t
		var d := Vector2(p.x - closest.x, p.z - closest.z).length()
		if d < best_d:
			best_d = d
			best_t = ab.normalized()
			var left := Vector3(best_t.z, 0, -best_t.x)
			best_side = (Vector3(p.x, 0, p.z) - closest).dot(left)
	if best_d == INF:
		best_d = Vector2(p.x - a.x, p.z - a.z).length()
	return {"id": id, "dist": best_d, "half_width": widths[id] * 0.5, "tangent": best_t, "side": best_side, "limit": limits[id]}
