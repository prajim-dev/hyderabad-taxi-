class_name Showcase
extends Node3D
## A small painted set for the intro and the main menu: Charminar at dawn,
## a street of Old City houses, bazaar awnings, pigeons, and the Badshah.

var cam: Camera3D
var taxi: Node3D
var pigeons: Array[Node3D] = []


func build() -> void:
	# the menu set is animated per frame, not per physics tick
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("#4a4f86")
	sm.sky_horizon_color = Color("#f2a46a")
	sm.ground_horizon_color = Color("#f2a46a")
	sm.ground_bottom_color = Color("#3a3040")
	sm.sun_angle_max = 20.0
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.fog_enabled = true
	env.fog_light_color = Color("#f0b88a")
	env.fog_density = 0.004
	we.environment = env
	add_child(we)
	RenderingServer.global_shader_parameter_set("night", 0.35)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-14), deg_to_rad(-60), 0)
	sun.light_color = Color(1.0, 0.72, 0.48)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	add_child(sun)
	var ground := PlaneMesh.new()
	ground.size = Vector2(800, 800)
	Paint.part(self, ground, Paint.world(Color("#c9b48f"), 1.0), Vector3.ZERO)
	# the road toward Charminar
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	CityBuilder.ribbon(st, PackedVector3Array([Vector3(0, 0, 160), Vector3(0, 0, 40)]), 14.0, 0.04)
	var road := ShaderMaterial.new()
	road.shader = load("res://shaders/road.gdshader")
	Paint.part(self, st.commit(), road, Vector3.ZERO)
	var cm := Landmarks.build("charminar")
	add_child(cm)
	# houses lining the road
	var rng := RandomNumberGenerator.new()
	rng.seed = 1591
	var palette := ["#e8a3a6", "#a9d6b9", "#f1e3c6", "#8fb3d9", "#d9b77e", "#f2c57c", "#9fc9c5", "#c9a7d6"]
	var bmat := ShaderMaterial.new()
	bmat.shader = load("res://shaders/building.gdshader")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = Paint.box(Vector3.ONE)
	var items := []
	for side in [-1.0, 1.0]:
		var z := 160.0
		while z > 46.0:
			var w := rng.randf_range(6, 11)
			var h := rng.randf_range(7, 15)
			var d := rng.randf_range(9, 14)
			items.append([Vector3(side * (9.0 + d * 0.5), h * 0.5, z - w * 0.5), Vector3(d, h, w), Color(palette[rng.randi() % palette.size()])])
			z -= w + rng.randf_range(0, 1.2)
	mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, Transform3D(Basis().scaled(items[i][1]), items[i][0]))
		mm.set_instance_color(i, items[i][2])
		mm.set_instance_custom_data(i, Color(0, rng.randf(), 0, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = bmat
	add_child(mmi)
	# bazaar awnings
	var colors := ["#e8513a", "#f2c230", "#2f8f8a", "#c9408f", "#4f9d4a"]
	for i in 16:
		var side2 := -1.0 if i % 2 == 0 else 1.0
		var z2 := 150.0 - i * 6.5
		Paint.part(self, Paint.box(Vector3(2.2, 0.12, 3.2)), Paint.world(Color(colors[i % colors.size()]), 0.8), Vector3(side2 * 8.2, 2.6, z2))
	# the Badshah, parked with its lights on
	var v := DataDB.vehicle("ambassador_classic")
	taxi = CarBuilder.build("classic", v.get("colors", {}), 0.36, 2.9, 1.72)
	taxi.position = Vector3(-2.6, 0, 70)
	taxi.rotation.y = deg_to_rad(8)
	add_child(taxi)
	for i in 14:
		var p := Paint.part(self, Paint.sphere(0.18, 0.24, 6), Paint.gouache(Color("#8d8a96")), Vector3(rng.randf_range(-12, 12), rng.randf_range(24, 40), rng.randf_range(-12, 12)))
		pigeons.append(p)
	cam = Camera3D.new()
	cam.fov = 60
	cam.far = 1200
	add_child(cam)
	cam.current = true
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var post := MeshInstance3D.new()
	post.mesh = q
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/painted_world.gdshader")
	# draw the filter first in the transparent pass: it samples the screen as it was
	# after opaque geometry, so glows, beams, particles and GPS arrows go on top
	pm.render_priority = Material.RENDER_PRIORITY_MIN
	pm.set_shader_parameter("quality", int(Settings.preset.get("post", 2)))
	post.material_override = pm
	post.extra_cull_margin = 16384.0
	post.position = Vector3(0, 0, -0.5)
	cam.add_child(post)


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for i in pigeons.size():
		var p := pigeons[i]
		var a := t * (0.4 + i * 0.03) + i
		p.position = Vector3(cos(a) * (10 + i), 30 + sin(a * 2.0) * 3.0, sin(a) * (10 + i))
	var _d = delta
