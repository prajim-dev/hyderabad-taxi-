class_name StreetProps
extends Node3D
## Knockable roadside clutter: fruit crates by the bazaar stalls, clay water
## pots (matkas), plastic drums, dustbins, traffic cones and yellow police
## barricades. Each kind is one MultiMesh, so hundreds cost a few draw calls.
## Clip one and it flies off as a short-lived physics body, then quietly
## comes back once you've driven away.

signal knocked(kind: String, kmh: float, at: Vector3)

const KINDS := {
	# mesh size or [r_top, r_bot, h], mass, palette
	"crate": {"box": Vector3(0.7, 0.5, 0.5), "mass": 9.0, "colors": ["#c98a3a", "#e8513a", "#f2c230", "#4f9d4a"]},
	"matka": {"sphere": 0.32, "mass": 6.0, "colors": ["#b4553a", "#a04a32"]},
	"drum": {"cyl": [0.3, 0.3, 0.9], "mass": 12.0, "colors": ["#3e6fc4", "#2f8f8a", "#5a5a5a"]},
	"bin": {"cyl": [0.3, 0.25, 0.95], "mass": 7.0, "colors": ["#4f9d4a", "#3e6fc4"]},
	"cone": {"cyl": [0.04, 0.24, 0.75], "mass": 3.0, "colors": ["#ff7a2a"]},
	"barricade": {"box": Vector3(1.9, 0.95, 0.14), "mass": 14.0, "colors": ["#f2c230"]},
	# municipal wheelie bins, plastic chairs outside chai shops, sandwich
	# boards, cardboard boxes, flower pots and stacked old tyres
	"dustbin": {"box": Vector3(0.62, 1.0, 0.7), "mass": 16.0, "colors": ["#2f7a3a", "#2f5f9a", "#4f9d4a"]},
	"chair": {"box": Vector3(0.46, 0.82, 0.46), "mass": 2.5, "colors": ["#e8513a", "#f4f1ea", "#3e6fc4", "#2f8f8a"]},
	"board": {"box": Vector3(0.62, 0.95, 0.12), "mass": 4.0, "colors": ["#f2c230", "#f4f1ea", "#e8513a", "#26232e"]},
	"carton": {"box": Vector3(0.55, 0.42, 0.42), "mass": 2.0, "colors": ["#b8884f", "#c99a5f", "#a67a45"]},
	"pot": {"cyl": [0.26, 0.18, 0.42], "mass": 8.0, "colors": ["#b4553a", "#8a6a4a"]},
	"tyres": {"cyl": [0.36, 0.36, 0.62], "mass": 18.0, "colors": ["#2a2626", "#363030"]},
}
const CELL := 10.0
const RESPAWN := 45.0
const MAX_DEBRIS := 10

var car: Vehicle
var props := []                 # [{kind, xf: Transform3D, color, down: float}]
var _mm := {}                   # kind -> MultiMesh
var _index := {}                # kind -> running instance index
var _grid := {}                 # Vector2i -> [prop index]
var _debris: Array[RigidBody3D] = []
var _respawn_t := 0.0


func setup(c: Vehicle, spots: Array) -> void:
	car = c
	var counts := {}
	for s in spots:
		counts[s[0]] = int(counts.get(s[0], 0)) + 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for k in counts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh_for(k)
		mm.instance_count = counts[k]
		_mm[k] = mm
		_index[k] = 0
		var mi := MultiMeshInstance3D.new()
		mi.name = "Props_" + k
		mi.multimesh = mm
		mi.material_override = Paint.vertex_colored(0.8)
		mi.visibility_range_end = 220.0
		add_child(mi)
	for s in spots:
		var k: String = s[0]
		var def: Dictionary = KINDS[k]
		var cols: Array = def.colors
		var col := Color(cols[rng.randi() % cols.size()]).darkened(rng.randf_range(0.0, 0.15))
		var xf := Transform3D(s[1], s[2] + Vector3(0, half_height(k), 0))
		var slot: int = _index[k]
		_index[k] = slot + 1
		_mm[k].set_instance_transform(slot, xf)
		_mm[k].set_instance_color(slot, col)
		props.append({"kind": k, "xf": xf, "color": col, "slot": slot, "down": -1.0})
		var key := _cell(xf.origin)
		if not _grid.has(key):
			_grid[key] = []
		_grid[key].append(props.size() - 1)


static func mesh_for(k: String) -> Mesh:
	var def: Dictionary = KINDS[k]
	if def.has("box"):
		return Paint.box(def.box)
	if def.has("sphere"):
		return Paint.sphere(float(def.sphere), float(def.sphere) * 1.6, 10)
	var c: Array = def.cyl
	return Paint.cyl(float(c[0]), float(c[1]), float(c[2]), 10)


static func half_height(k: String) -> float:
	var def: Dictionary = KINDS[k]
	if def.has("box"):
		return Vector3(def.box).y * 0.5
	if def.has("sphere"):
		return float(def.sphere) * 0.8
	return float(def.cyl[2]) * 0.5


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


func _physics_process(delta: float) -> void:
	if car == null or props.is_empty():
		return
	var kmh := car.speed_kmh
	if kmh > 5.0:
		var cp := car.global_position
		var c := _cell(cp)
		var inv := car.global_transform.affine_inverse()
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				for i in _grid.get(c + Vector2i(dx, dz), []):
					var pr: Dictionary = props[i]
					if pr.down >= 0.0:
						continue
					var lp: Vector3 = inv * pr.xf.origin
					if absf(lp.x) < 1.25 and absf(lp.z) < 2.6 and lp.y < 2.0:
						knock(i)
	_respawn_t -= delta
	if _respawn_t <= 0.0:
		_respawn_t = 2.0
		_respawn()


## Send prop i flying: hide its instance and throw a physics copy.
func knock(i: int) -> void:
	var pr: Dictionary = props[i]
	pr.down = Time.get_ticks_msec() / 1000.0
	_mm[pr.kind].set_instance_transform(pr.slot, Transform3D(Basis().scaled(Vector3.ZERO), pr.xf.origin))
	var kmh := car.speed_kmh if car else 0.0
	var body := RigidBody3D.new()
	body.mass = float(KINDS[pr.kind].mass)
	body.collision_layer = 8
	body.collision_mask = 1 | 8
	# a beat later it can also bounce off the taxi and traffic (not at once:
	# it starts out overlapping the bumper)
	# capture a weak ref: the piece may be cleared before the timer fires
	var wr: WeakRef = weakref(body)
	get_tree().create_timer(0.25).timeout.connect(func():
		var b0 := wr.get_ref() as RigidBody3D
		if b0:
			b0.collision_mask = 1 | 2 | 8)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var aabb := mesh_for(pr.kind).get_aabb()
	shape.size = aabb.size
	cs.shape = shape
	body.add_child(cs)
	var m := MeshInstance3D.new()
	m.mesh = mesh_for(pr.kind)
	var mat := Paint.world(pr.color, 0.8)
	m.material_override = mat
	body.add_child(m)
	add_child(body)
	body.global_transform = pr.xf
	if car:
		var v := car.linear_velocity
		var away: Vector3 = (pr.xf.origin - car.global_position)
		away.y = 0
		body.linear_velocity = v * 1.15 + away.normalized() * 2.0 + Vector3(0, 2.5 + v.length() * 0.12, 0)
		body.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	_debris.append(body)
	get_tree().create_timer(5.0).timeout.connect(func():
		var b1 := wr.get_ref() as RigidBody3D
		if b1:
			_debris.erase(b1)
			b1.queue_free())
	while _debris.size() > MAX_DEBRIS:
		var old: RigidBody3D = _debris.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	Effects.burst(self, "knock", pr.xf.origin, Vector3.ZERO, 0.8)
	Audio.play_at("crash", car if car else self, -10.0, 1.6)
	knocked.emit(pr.kind, kmh, pr.xf.origin)


func _respawn() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for pr in props:
		if pr.down >= 0.0 and now - pr.down > RESPAWN and (car == null or car.global_position.distance_to(pr.xf.origin) > 90.0):
			pr.down = -1.0
			_mm[pr.kind].set_instance_transform(pr.slot, pr.xf)


func knocked_count() -> int:
	var n := 0
	for pr in props:
		if pr.down >= 0.0:
			n += 1
	return n
