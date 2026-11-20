class_name RoadNet
extends RefCounted
## The drivable road graph: every arterial and street as nodes and edges.
## Used for GPS routes, race routes, traffic and snapping things to roads.

var astar := AStar3D.new()
var points: Array[Vector3] = []
var widths: Array[float] = []
var district_of: Array[String] = []
var _next_id := 0
var _grid := {}          # spatial hash: Vector2i -> Array[int]
const CELL := 60.0


func add_point(p: Vector3, width: float, district := "") -> int:
	var id := _next_id
	_next_id += 1
	astar.add_point(id, p)
	points.append(p)
	widths.append(width)
	district_of.append(district)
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
	var path := astar.get_point_path(a, b)
	if path.is_empty():
		return PackedVector3Array([from, to])
	return path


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
