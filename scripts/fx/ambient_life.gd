class_name AmbientLife
extends Node3D
## The city's moving background: pigeons wheeling over the landmarks, kites
## tugging on their strings above the Old City rooftops, festive bunting
## strung across bazaar lanes, and dust motes drifting in the sunlight around
## the taxi. Everything is animated in a shader (see ambient.gdshader), so
## there is no per-frame script cost.

const BIRD_FLOCKS := 26
const KITES := 40

var cam: Camera3D
var motes: GPUParticles3D
var bird_count := 0
var kite_count := 0
var pennant_count := 0


func setup(city: CityBuilder, camera: Camera3D) -> void:
	cam = camera
	var rng := RandomNumberGenerator.new()
	rng.seed = 1908   # the year the Musi flooded and the city rebuilt
	_birds(city, rng)
	_kites(city, rng)
	_bunting(city, rng)
	_motes()


static func _mat(kind: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/ambient.gdshader")
	m.set_shader_parameter("kind", kind)
	return m


func _mmi(name_: String, mesh: Mesh, count: int, kind: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	var mi := MultiMeshInstance3D.new()
	mi.name = name_
	mi.multimesh = mm
	mi.material_override = _mat(kind)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the animation moves vertices far from the instance origins
	mi.extra_cull_margin = 60.0
	add_child(mi)
	return mm


## A bird is a shallow V: two wing triangles meeting at the body.
static func bird_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for s: float in [-1.0, 1.0]:
		for v in [Vector3(0, 0, -0.25), Vector3(s * 0.7, 0.12, 0.05), Vector3(0, 0, 0.2)]:
			st.add_vertex(v)
	return st.commit()


func _birds(city: CityBuilder, rng: RandomNumberGenerator) -> void:
	var centres := []
	for lm in city.landmarks:
		centres.append(city.landmarks[lm])
	for d in city.districts:
		centres.append(d.center)
	var flocks := mini(BIRD_FLOCKS, centres.size())
	var per := 9
	var mm := _mmi("Birds", bird_mesh(), flocks * per, 0)
	var i := 0
	for f in flocks:
		var c: Vector3 = centres[f % centres.size()]
		var h := rng.randf_range(28.0, 55.0)
		var r := rng.randf_range(18.0, 45.0)
		var spd := rng.randf_range(0.6, 1.1)
		var phase := rng.randf()
		for b in per:
			var at := c + Vector3(rng.randf_range(-4, 4), h + rng.randf_range(-3, 3), rng.randf_range(-4, 4))
			var sc := rng.randf_range(1.4, 2.0)
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * sc), at))
			var grey := rng.randf_range(0.25, 0.55)
			mm.set_instance_color(i, Color(grey, grey, grey * 1.05))
			mm.set_instance_custom_data(i, Color(r + rng.randf_range(-4, 4), spd * rng.randf_range(0.92, 1.08), phase + b * 0.018, rng.randf_range(0.5, 2.0)))
			i += 1
	bird_count = i


## A diamond kite with a long string down to a rooftop and a short tail.
static func kite_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	var top := 30.0
	var k := [Vector3(0, top + 1.1, 0), Vector3(0.8, top, 0), Vector3(0, top - 1.1, 0), Vector3(-0.8, top, 0)]
	for idx in [0, 1, 2, 0, 2, 3]:
		st.set_color(Color.WHITE)
		st.add_vertex(k[idx])
	# string: a thin dark sliver from the rooftop to the kite
	var dark := Color(0.15, 0.13, 0.12)
	for v in [Vector3(-0.02, 0, 0), Vector3(0.02, 0, 0), Vector3(0.02, top - 1.1, 0), Vector3(-0.02, 0, 0), Vector3(0.02, top - 1.1, 0), Vector3(-0.02, top - 1.1, 0)]:
		st.set_color(dark)
		st.add_vertex(v)
	# tail
	for v in [Vector3(-0.12, top - 1.1, 0), Vector3(0.12, top - 1.1, 0), Vector3(0, top - 2.6, 0)]:
		st.set_color(Color(1, 1, 1))
		st.add_vertex(v)
	return st.commit()


func _kites(city: CityBuilder, rng: RandomNumberGenerator) -> void:
	var cols := [Color("#e8513a"), Color("#f2c230"), Color("#2f8f8a"), Color("#c9408f"), Color("#3e6fc4"), Color("#4f9d4a"), Color("#f4f1ea")]
	var spots := []
	for d in city.districts:
		if d.style in ["heritage", "fort", "colonial", "hills"]:
			for k in 10:
				var a := rng.randf() * TAU
				var r := sqrt(rng.randf()) * float(d.radius) * 0.85
				spots.append(d.center + Vector3(cos(a) * r, 14.0, sin(a) * r))
	spots.shuffle()
	var n := mini(KITES, spots.size())
	var mm := _mmi("Kites", kite_mesh(), n, 1)
	for i in n:
		var b := Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.RIGHT, rng.randf_range(-0.35, -0.1))
		mm.set_instance_transform(i, Transform3D(b.scaled_local(Vector3(1.6, 1.0, 1.6) * rng.randf_range(0.9, 1.2)), spots[i]))
		mm.set_instance_color(i, cols[rng.randi() % cols.size()])
		mm.set_instance_custom_data(i, Color(0, 0, rng.randf(), 0))
	kite_count = n


## Triangular pennants on a string, strung across a street.
static func bunting_mesh(span: float, flags: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	var cols := [Color("#e8513a"), Color("#f2c230"), Color("#2f8f8a"), Color("#c9408f"), Color("#3e6fc4"), Color("#4f9d4a"), Color("#f4f1ea")]
	for i in flags:
		var t := (i + 0.5) / flags
		var x := -span * 0.5 + span * t
		var sag := -1.2 * (1.0 - pow(2.0 * t - 1.0, 2.0))
		var c: Color = cols[i % cols.size()]
		for v in [Vector3(x - 0.3, sag, 0), Vector3(x + 0.3, sag, 0), Vector3(x, sag - 0.55, 0)]:
			st.set_color(c)
			st.add_vertex(v)
	return st.commit()


func _bunting(city: CityBuilder, rng: RandomNumberGenerator) -> void:
	var lines := []
	for path in city._paths:
		if not (path.style in ["heritage", "fort"]) or rng.randf() > 0.35:
			continue
		var pts: PackedVector3Array = path.pts
		if pts.size() < 2:
			continue
		var a := pts[0]
		var b := pts[pts.size() - 1]
		var t := Vector3(b.x - a.x, 0, b.z - a.z)
		if t.length() < 20.0:
			continue
		t = t.normalized()
		for f: float in [0.3, 0.7]:
			var mid := a.lerp(b, f)
			lines.append([mid + Vector3(0, 6.5, 0), Basis.looking_at(t, Vector3.UP), float(path.w) + 4.0])
	if lines.is_empty():
		return
	var mm := _mmi("Bunting", bunting_mesh(14.0, 14), lines.size(), 2)
	for i in lines.size():
		var l: Array = lines[i]
		var sx: float = float(l[2]) / 14.0
		# local x runs across the street
		mm.set_instance_transform(i, Transform3D(l[1].scaled_local(Vector3(sx, 1, 1)), l[0]))
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, Color(0, 0, rng.randf(), 0))
	pennant_count = lines.size()


## Sunlit dust drifting around the camera.
func _motes() -> void:
	if int(Settings.preset.get("post", 2)) < 2:
		return
	motes = GPUParticles3D.new()
	motes.name = "DustMotes"
	motes.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	motes.amount = 70
	motes.lifetime = 6.0
	motes.preprocess = 6.0
	motes.local_coords = false
	motes.visibility_aabb = AABB(Vector3(-20, -10, -20), Vector3(40, 20, 40))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(12, 4, 12)
	pm.gravity = Vector3(0, 0.02, 0)
	pm.direction = Vector3(1, 0.2, 0.3)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.3
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.3, Color(1, 0.95, 0.8, 0.55))
	fade.add_point(0.7, Color(1, 0.95, 0.8, 0.55))
	var gt := GradientTexture1D.new()
	gt.gradient = fade
	pm.color_ramp = gt
	motes.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(1, 0.96, 0.85)
	q.material = m
	motes.draw_pass_1 = q
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(motes)


func _process(_delta: float) -> void:
	if motes and cam:
		motes.global_position = cam.global_position + (-cam.global_transform.basis.z) * 6.0
