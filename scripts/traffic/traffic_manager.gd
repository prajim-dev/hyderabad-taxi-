class_name TrafficManager
extends Node3D
## Keeps a ring of traffic around the player: autos, hatchbacks, sedans,
## city buses and trucks, in the mix you'd see on that kind of road.

var net: RoadNet
var target: Node3D
var max_cars := 12
var enabled := true
var rng := RandomNumberGenerator.new()
var _timer := 0.0
var _cars: Array[TrafficCar] = []

const MIX := {
	"heritage": {"auto": 0.36, "bike": 0.2, "hatch": 0.16, "sedan": 0.06, "van": 0.06, "pickup": 0.06, "bus": 0.07, "truck": 0.03},
	"market": {"auto": 0.3, "bike": 0.24, "hatch": 0.16, "sedan": 0.08, "suv": 0.04, "van": 0.04, "pickup": 0.04, "bus": 0.08, "truck": 0.02},
	"tech": {"auto": 0.14, "bike": 0.14, "hatch": 0.24, "sedan": 0.2, "suv": 0.14, "van": 0.04, "bus": 0.07, "truck": 0.03},
	"default": {"auto": 0.22, "bike": 0.16, "hatch": 0.2, "sedan": 0.13, "suv": 0.07, "van": 0.05, "pickup": 0.05, "bus": 0.08, "truck": 0.04},
}


func setup(road_net: RoadNet, follow: Node3D, count: int) -> void:
	net = road_net
	target = follow
	max_cars = count
	rng.randomize()


func _physics_process(delta: float) -> void:
	if not enabled or target == null or net == null:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.5
	var p := target.global_position
	for c in _cars.duplicate():
		if not is_instance_valid(c) or c.global_position.distance_to(p) > 340.0 or c.global_position.y < -20.0:
			if is_instance_valid(c):
				c.queue_free()
			_cars.erase(c)
	if _cars.size() < max_cars:
		_spawn(p)
	_update_engines(p)


## Only the nearest few vehicles run an engine sound, so the street hums
## around the taxi without spending voices on cars you can't hear.
const ENGINE_VOICES := 6

func _update_engines(p: Vector3) -> void:
	var near := _cars.filter(func(c): return is_instance_valid(c) and c.global_position.distance_to(p) < 60.0)
	near.sort_custom(func(a, b): return a.global_position.distance_squared_to(p) < b.global_position.distance_squared_to(p))
	for i in near.size():
		near[i].set_engine(i < ENGINE_VOICES)
	for c in _cars:
		if is_instance_valid(c) and not c in near:
			c.set_engine(false)


func _spawn(around: Vector3) -> void:
	var ang := rng.randf() * TAU
	var dist := rng.randf_range(90.0, 240.0)
	var spot := around + Vector3(cos(ang), 0, sin(ang)) * dist
	var id := net.nearest(spot, 120.0)
	if id < 0 or net.points[id].y > 1.0:
		return
	if net.points[id].distance_to(around) < 70.0:
		return
	var style := "default"
	var dist_name := net.district_of[id]
	if dist_name != "":
		var d := DataDB.district(dist_name)
		style = d.get("style", "default")
		if style not in MIX:
			style = "default"
	var mix: Dictionary = MIX[style]
	var roll := rng.randf()
	var kind := "hatch"
	for k in mix:
		roll -= float(mix[k])
		if roll <= 0.0:
			kind = k
			break
	var car := TrafficCar.new()
	car.collision_layer = 2
	car.collision_mask = 1 | 2
	add_child(car)
	car.setup(net, kind, id, rng)
	_cars.append(car)


## Remove the cars standing on a stretch of road (a VIP closure is about to
## start), except those near enough to the taxi that you'd see them vanish.
func clear_near(path: PackedVector3Array, radius: float, keep_near: Vector3, keep_dist: float) -> int:
	var gone := 0
	for c in _cars.duplicate():
		if not is_instance_valid(c) or c.global_position.distance_to(keep_near) < keep_dist:
			continue
		for i in range(0, path.size(), 3):
			if c.global_position.distance_to(path[i]) < radius:
				c.queue_free()
				_cars.erase(c)
				gone += 1
				break
	return gone


## The live traffic cars (for effects such as light trails).
func cars() -> Array[TrafficCar]:
	return _cars


func clear() -> void:
	for c in _cars:
		if is_instance_valid(c):
			c.queue_free()
	_cars.clear()
