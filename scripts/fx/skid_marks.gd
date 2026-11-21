class_name SkidMarks
extends MultiMeshInstance3D
## Rubber left on the road by sliding tyres: handbrake turns, hard braking,
## drifts. A fixed ring of thin dark strips in one MultiMesh, so the oldest
## marks are recycled and the cost never grows. Puffs of tyre smoke when the
## slide is hard.

const COUNT := 420
const MIN_STEP := 0.35          # metres between strips
const WIDTH := 0.24

var car: Vehicle
var _next := 0
var _last: Array = []           # last mark point per rear tyre (or null)
var _smoke_t := 0.0
var marks_laid := 0


func setup(c: Vehicle) -> void:
	car = c
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.orientation = PlaneMesh.FACE_Y
	mm.mesh = q
	mm.instance_count = COUNT
	for i in COUNT:
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -100, 0)))
		mm.set_instance_color(i, Color(0, 0, 0, 0))
	multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1, 1, 1, 1)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	global_transform = Transform3D.IDENTITY
	# a big bounds so the whole ring stays drawn wherever the marks are
	custom_aabb = AABB(Vector3(-20000, -50, -20000), Vector3(40000, 200, 40000))


## How hard the tyres are sliding right now, 0..1.
func intensity() -> float:
	if car == null or car.speed_kmh < 12.0:
		return 0.0
	var k := car.slip
	if car.handbrake:
		k = maxf(k, 0.7)
	if car.drifting:
		k = maxf(k, 0.85)
	# hard cornering burns rubber before the tyres really let go: about 0.6 g
	var lat_g := absf(car.angular_velocity.y) * absf(car.speed) / 9.81
	if lat_g > 0.55:
		k = maxf(k, clampf(0.35 + (lat_g - 0.55) * 1.2, 0.0, 0.9))
	# a panic stop at speed without ABS
	if car.brake > 0.8 and car.speed_kmh > 35.0 and not car.abs_tc:
		k = maxf(k, 0.5)
	return clampf(k, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if car == null:
		return
	var k := intensity()
	var pts := car.rear_contacts()
	if k < 0.3 or pts.is_empty():
		_last.clear()
		return
	if _last.size() != pts.size():
		_last = pts.duplicate()
		return
	for i in pts.size():
		var p: Vector3 = pts[i]
		var a: Vector3 = _last[i]
		var d := p.distance_to(a)
		if d < MIN_STEP:
			continue
		if d < 4.0:
			lay(a, p, 0.35 + k * 0.45)
		_last[i] = p
	_smoke_t -= delta
	if k > 0.6 and _smoke_t <= 0.0:
		_smoke_t = lerpf(0.3, 0.12, k)
		for p in pts:
			Effects.burst(get_parent(), "tyre_smoke", p, -car.linear_velocity * 0.2, 0.6 + k * 0.6)


## Lay one strip of rubber from a to b.
func lay(a: Vector3, b: Vector3, alpha: float) -> void:
	var dir := b - a
	dir.y = 0
	var len := dir.length()
	if len < 0.01:
		return
	var z := dir / len
	var x := Vector3(z.z, 0, -z.x)
	var basis := Basis(x * WIDTH, Vector3.UP, z * (len + 0.05))
	var mid := (a + b) * 0.5 + Vector3(0, 0.125, 0)
	multimesh.set_instance_transform(_next, Transform3D(basis, mid))
	multimesh.set_instance_color(_next, Color(0.08, 0.07, 0.07, alpha))
	_next = (_next + 1) % COUNT
	marks_laid += 1
