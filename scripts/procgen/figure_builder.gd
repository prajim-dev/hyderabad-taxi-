class_name FigureBuilder
## Gouache-painted people built from simple shapes, with jointed limbs so a
## cheap swing animates a walk. Pivots: "Hips/LegL", "Hips/LegR", "ArmL", "ArmR",
## "Head". Feet are at y = 0; height is about 1.7 m at scale 1.
##
## Outfits read at a glance from the taxi: a sari's drape, a burqa's long robe,
## a labourer's lungi, a vendor's head basket, a student's backpack, and the
## khaki and white of a Hyderabad traffic constable.

static func person(def: Dictionary, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	var top := Color(_pick(def.get("top", ["#9fb7d0"]), rng))
	var bottom := Color(_pick(def.get("bottom", ["#2c2f3a"]), rng))
	var skin := Color(_pick(def.get("skin", ["#a87452"]), rng))
	var extra: String = def.get("extra", "")
	if extra == "sari":
		bottom = top
	var m_top := Paint.gouache(top, 0.2)
	var m_bot := Paint.gouache(bottom, 0.15)
	var m_skin := Paint.gouache(skin, 0.3)
	var m_hair := Paint.gouache(Color("#1d1a24"), 0.4)
	var m_shoe := Paint.gouache(Color("#2a2420"), 0.2)
	var hips := Node3D.new()
	hips.name = "Hips"
	hips.position = Vector3(0, 0.82, 0)
	root.add_child(hips)
	var long_robe := extra in ["robe", "sari", "lungi"]
	var accent := Color(_pick(def.get("accent", ["#f2c230", "#e8513a", "#2f8f8a", "#c9408f", "#f4f1ea"]), rng))
	for side in [-1, 1]:
		var leg := Node3D.new()
		leg.name = "LegL" if side < 0 else "LegR"
		leg.position = Vector3(0.1 * side, 0, 0)
		hips.add_child(leg)
		Paint.part(leg, Paint.cyl(0.075, 0.065, 0.78, 6), m_skin if long_robe else m_bot, Vector3(0, -0.4, 0))
		Paint.part(leg, Paint.box(Vector3(0.11, 0.07, 0.22)), m_shoe, Vector3(0, -0.8, -0.04))
	# torso and whatever the outfit wraps around it
	Paint.part(root, Paint.cyl(0.19, 0.22, 0.62, 8), m_top, Vector3(0, 1.17, 0))
	match extra:
		"robe":
			Paint.part(root, Paint.cyl(0.22, 0.34, 1.0, 10), m_top, Vector3(0, 0.62, 0))
		"sari":
			Paint.part(root, Paint.cyl(0.2, 0.3, 0.86, 10), m_bot, Vector3(0, 0.5, 0))
			# the pallu over one shoulder, a contrasting border
			Paint.part(root, Paint.box(Vector3(0.1, 0.7, 0.36)), Paint.gouache(top.lightened(0.25), 0.2), Vector3(0.14, 1.12, 0), Vector3(0, 0, 0.35))
			Paint.part(root, Paint.cyl(0.305, 0.305, 0.06, 10), Paint.gouache(Color("#f2c230"), 0.5), Vector3(0, 0.1, 0))
		"lungi":
			Paint.part(root, Paint.cyl(0.21, 0.27, 0.6, 8), m_bot, Vector3(0, 0.6, 0))
			Paint.part(root, Paint.cyl(0.2, 0.2, 0.08, 8), Paint.gouache(Color("#f4f1ea"), 0.2), Vector3(0, 1.36, 0))
		"salwar":
			# long kameez over loose trousers, a dupatta across the shoulders
			Paint.part(root, Paint.cyl(0.21, 0.27, 0.62, 8), m_top, Vector3(0, 0.78, 0))
			Paint.part(root, Paint.box(Vector3(0.5, 0.06, 0.3)), Paint.gouache(accent, 0.3), Vector3(0, 1.4, 0.02), Vector3(0, 0, 0.12))
			Paint.part(root, Paint.box(Vector3(0.08, 0.55, 0.06)), Paint.gouache(accent, 0.3), Vector3(-0.2, 1.1, 0.16))
		"sherwani":
			# a long buttoned coat in cream or bottle green, brass buttons
			Paint.part(root, Paint.cyl(0.215, 0.26, 0.72, 8), m_top, Vector3(0, 0.72, 0))
			for i in 4:
				Paint.part(root, Paint.sphere(0.025, -1.0, 5), Paint.gouache(Color("#d4a640"), 0.7), Vector3(0, 1.0 + i * 0.12, -0.2))
		"kettle":
			Paint.part(root, Paint.cyl(0.09, 0.11, 0.2, 8), Paint.gouache(Color("#b8b4ac"), 0.8), Vector3(0.3, 0.75, -0.05))
			Paint.part(root, Paint.box(Vector3(0.22, 0.03, 0.14)), Paint.gouache(Color("#8a6a4a"), 0.3), Vector3(-0.3, 0.8, -0.05))
			for i in 3:
				Paint.part(root, Paint.cyl(0.025, 0.02, 0.06, 6), Paint.gouache(Color("#e9d8a6"), 0.5), Vector3(-0.36 + i * 0.06, 0.84, -0.05))
		"hoodie":
			Paint.part(root, Paint.sphere(0.2, 0.2, 8), m_top, Vector3(0, 1.45, 0.08))
			Paint.part(root, Paint.box(Vector3(0.02, 0.24, 0.01)), Paint.gouache(accent, 0.4), Vector3(0, 1.22, -0.21))
		"backpack":
			Paint.part(root, Paint.box(Vector3(0.3, 0.38, 0.16)), Paint.gouache(Color(_pick(["#26232e", "#8a2f2f", "#2f4f7a"], rng)), 0.3), Vector3(0, 1.2, 0.24))
		"bag":
			Paint.part(root, Paint.box(Vector3(0.08, 0.26, 0.34)), Paint.gouache(Color("#3a2a20"), 0.4), Vector3(0.28, 0.92, 0))
		"basket":
			Paint.part(root, Paint.cyl(0.32, 0.22, 0.16, 10), Paint.gouache(Color("#b9893f"), 0.2), Vector3(0, 1.88, 0))
			for i in 5:
				var fruit := Color(_pick(["#f2a630", "#e8513a", "#4f9d4a", "#f2c230"], rng))
				Paint.part(root, Paint.sphere(0.08, -1.0, 6), Paint.gouache(fruit, 0.5), Vector3(rng.randf_range(-0.18, 0.18), 1.98, rng.randf_range(-0.18, 0.18)))
	# arms hang from the shoulders
	for side in [-1, 1]:
		var arm := Node3D.new()
		arm.name = "ArmL" if side < 0 else "ArmR"
		arm.position = Vector3(0.25 * side, 1.44, 0)
		root.add_child(arm)
		Paint.part(arm, Paint.cyl(0.055, 0.05, 0.62, 6), m_skin if extra == "lungi" else m_top, Vector3(0, -0.3, 0))
		Paint.part(arm, Paint.sphere(0.055, -1.0, 6), m_skin, Vector3(0, -0.63, 0))
	if extra == "stick":
		var stick := Paint.part(root.get_node("ArmR"), Paint.cyl(0.02, 0.02, 0.9, 5), Paint.gouache(Color("#6b4a2e"), 0.3), Vector3(0, -0.85, -0.1))
		stick.rotation.x = 0.15
	# neck and head
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.58, 0)
	root.add_child(head)
	Paint.part(head, Paint.sphere(0.13, 0.3, 10), m_skin, Vector3(0, 0.06, 0))
	match extra:
		"robe":
			Paint.part(head, Paint.sphere(0.15, 0.34, 10), m_top, Vector3(0, 0.08, 0.01))
			Paint.part(head, Paint.box(Vector3(0.18, 0.04, 0.02)), m_skin, Vector3(0, 0.1, -0.145))
		"hat":
			Paint.part(head, Paint.cyl(0.25, 0.25, 0.02, 12), Paint.gouache(Color("#e9d8a6"), 0.2), Vector3(0, 0.17, 0))
			Paint.part(head, Paint.cyl(0.12, 0.14, 0.12, 10), Paint.gouache(Color("#e9d8a6"), 0.2), Vector3(0, 0.23, 0))
			Paint.part(root, Paint.box(Vector3(0.14, 0.1, 0.08)), Paint.gouache(Color("#1d1a24"), 0.6), Vector3(0, 1.28, -0.22))
		"sari":
			Paint.part(head, Paint.sphere(0.135, 0.22, 10), m_hair, Vector3(0, 0.12, 0.02))
			Paint.part(head, Paint.sphere(0.07, -1.0, 6), m_hair, Vector3(0, 0.04, 0.15))
		_:
			if def.get("label", "") != "Elderly walker":
				Paint.part(head, Paint.sphere(0.135, 0.18, 10), m_hair, Vector3(0, 0.13, 0.02))
			else:
				Paint.part(head, Paint.sphere(0.135, 0.12, 10), Paint.gouache(Color("#dedad0"), 0.3), Vector3(0, 0.14, 0.03))
	if extra == "sherwani":
		# a white skull cap
		Paint.part(head, Paint.cyl(0.125, 0.135, 0.07, 10), Paint.gouache(Color("#f4f1ea"), 0.3), Vector3(0, 0.2, 0.02))
	if extra == "hoodie" or def.get("cap", false):
		Paint.part(head, Paint.cyl(0.14, 0.14, 0.06, 10), Paint.gouache(accent, 0.3), Vector3(0, 0.18, 0.01))
		Paint.part(head, Paint.box(Vector3(0.18, 0.02, 0.12)), Paint.gouache(accent, 0.3), Vector3(0, 0.16, -0.14))
	if extra == "lungi":
		Paint.part(head, Paint.cyl(0.15, 0.15, 0.06, 8), Paint.gouache(Color("#f4f1ea"), 0.2), Vector3(0, 0.16, 0))
	# a face that reads from the driver's seat: eyes, brows, a nose; a neck
	# and rounded shoulders so the figure isn't a stack of tubes
	var kid: bool = float(def.get("scale", 1.0)) < 0.85
	var womanly := extra in ["sari", "salwar", "robe"]
	if extra != "robe":
		for sd in [-1, 1]:
			Paint.part(head, Paint.sphere(0.018, -1.0, 5), m_hair, Vector3(sd * 0.045, 0.08, -0.118))
			Paint.part(head, Paint.box(Vector3(0.05, 0.012, 0.015)), m_hair, Vector3(sd * 0.045, 0.115, -0.122))
		Paint.part(head, Paint.box(Vector3(0.028, 0.05, 0.03)), m_skin, Vector3(0, 0.045, -0.13))
		if not womanly and not kid and rng.randf() < 0.45:
			Paint.part(head, Paint.box(Vector3(0.085, 0.016, 0.02)), m_hair, Vector3(0, 0.005, -0.124))
	if womanly and extra != "robe":
		# a long plait down the back, often with jasmine at the top
		Paint.part(head, Paint.box(Vector3(0.06, 0.42, 0.05)), m_hair, Vector3(0, -0.14, 0.13))
		if rng.randf() < 0.5:
			Paint.part(head, Paint.sphere(0.045, -1.0, 6), Paint.gouache(Color("#f4f1ea"), 0.3), Vector3(0, 0.07, 0.15))
	Paint.part(root, Paint.cyl(0.06, 0.07, 0.1, 6), m_skin if extra != "robe" else m_top, Vector3(0, 1.5, 0))
	for arm_name in ["ArmL", "ArmR"]:
		Paint.part(root.get_node(arm_name), Paint.sphere(0.078, -1.0, 6), m_skin if extra == "lungi" else m_top, Vector3(0, -0.02, 0))
	if extra in ["", "backpack", "bag", "hoodie", "kettle", "hat"]:
		Paint.part(root, Paint.cyl(0.205, 0.205, 0.045, 8), Paint.gouache(Color("#3a2a20"), 0.5), Vector3(0, 0.88, 0))
	var s: float = def.get("scale", 1.0)
	root.scale = Vector3.ONE * s * rng.randf_range(0.94, 1.06)
	if def.get("bake", true):
		bake(root)
	return root


## Merge each group's static parts into one mesh (one surface per material), so
## a person is about six draw instances instead of twenty-five. Groups: the body
## (with the head), and each arm and leg, which keep their own pivots.
static func bake(root: Node3D) -> void:
	var body := []
	for c in root.get_children():
		if c is MeshInstance3D:
			body.append(c)
	var head := root.get_node_or_null("Head")
	if head:
		for c in head.get_children():
			if c is MeshInstance3D:
				body.append(c)
	_merge(body, root)
	if head:
		head.free()
	for arm in ["ArmL", "ArmR"]:
		var a := root.get_node_or_null(arm)
		if a:
			_merge(a.get_children().filter(func(c): return c is MeshInstance3D), a)
	var hips := root.get_node_or_null("Hips")
	if hips:
		for leg in ["LegL", "LegR"]:
			var l := hips.get_node_or_null(leg)
			if l:
				_merge(l.get_children().filter(func(c): return c is MeshInstance3D), l)


static func _merge(parts: Array, into: Node3D) -> void:
	if parts.size() < 2:
		return
	var by_mat := {}
	for mi: MeshInstance3D in parts:
		var xf := _xf_to(mi, into)
		var mat := mi.material_override
		if not by_mat.has(mat):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			by_mat[mat] = st
		var st2: SurfaceTool = by_mat[mat]
		for si in mi.mesh.get_surface_count():
			st2.append_from(mi.mesh, si, xf)
	var mesh := ArrayMesh.new()
	for mat in by_mat:
		var st3: SurfaceTool = by_mat[mat]
		st3.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	for mi in parts:
		mi.get_parent().remove_child(mi)
		mi.free()
	var merged := MeshInstance3D.new()
	merged.name = "Baked"
	merged.mesh = mesh
	into.add_child(merged)


## Transform of `n` relative to ancestor `into`, without needing the tree.
static func _xf_to(n: Node3D, into: Node3D) -> Transform3D:
	var xf := n.transform
	var p := n.get_parent()
	while p != null and p != into:
		xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


## A Telangana traffic constable: khaki shirt and trousers, white cross-belt
## and cap cover, white gloves for hand signals.
static func traffic_cop(rng: RandomNumberGenerator) -> Node3D:
	var def := {"top": ["#b39b6a"], "bottom": ["#a38c5c"], "skin": ["#8c5c3e", "#a87452"], "extra": "", "scale": 1.02, "bake": false}
	var root := person(def, rng)
	var white := Paint.gouache(Color("#f4f1ea"), 0.4)
	# cross-belt and waist belt
	Paint.part(root, Paint.box(Vector3(0.06, 0.7, 0.42)), white, Vector3(0, 1.17, 0), Vector3(0, 0, 0.6))
	Paint.part(root, Paint.cyl(0.225, 0.225, 0.06, 8), Paint.gouache(Color("#3a2a20"), 0.5), Vector3(0, 0.88, 0))
	# peaked cap with a white cover
	var head := root.get_node("Head")
	Paint.part(head, Paint.cyl(0.16, 0.14, 0.1, 10), white, Vector3(0, 0.2, 0))
	Paint.part(head, Paint.box(Vector3(0.22, 0.02, 0.1)), Paint.gouache(Color("#1d1a24"), 0.6), Vector3(0, 0.15, -0.14))
	for arm_name in ["ArmL", "ArmR"]:
		Paint.part(root.get_node(arm_name), Paint.sphere(0.065, -1.0, 6), white, Vector3(0, -0.63, 0))
	bake(root)
	return root


## Animate a walk or run: legs and arms swing in opposite phase, the body
## bobs twice per stride and rolls a little over the planted foot, and a run
## leans forward with the arms pumping higher.
static func walk_pose(fig: Node3D, phase: float, amount: float) -> void:
	var hips := fig.get_node_or_null("Hips")
	if hips == null:
		return
	var a := sin(phase) * amount
	var run := clampf((amount - 0.4) / 0.2, 0.0, 1.0)
	hips.get_node("LegL").rotation.x = a
	hips.get_node("LegR").rotation.x = -a
	var arm_l: Node3D = fig.get_node("ArmL")
	var arm_r: Node3D = fig.get_node("ArmR")
	arm_l.rotation.x = -a * (0.8 + run * 0.5) - run * 0.35
	arm_r.rotation.x = a * (0.8 + run * 0.5) - run * 0.35
	arm_l.rotation.z = -0.06 - run * 0.1
	arm_r.rotation.z = 0.06 + run * 0.1
	hips.position.y = 0.82 + absf(sin(phase)) * 0.035 * amount
	var body := fig.get_node_or_null("Baked")
	if body:
		# the torso rides the stride: up on each step, rolling over the planted foot
		var bob := absf(sin(phase)) * 0.04 * amount
		body.position.y = bob
		body.rotation.z = sin(phase) * 0.05 * amount
		arm_l.position.y = 1.44 + bob
		arm_r.position.y = 1.44 + bob
	fig.rotation.x = -0.1 * run


## Standing still: breathing, a slow weight shift, hands at rest.
static func idle_pose(fig: Node3D, t: float) -> void:
	var hips := fig.get_node_or_null("Hips")
	if hips == null:
		return
	hips.get_node("LegL").rotation.x = lerpf(hips.get_node("LegL").rotation.x, 0.0, 0.2)
	hips.get_node("LegR").rotation.x = lerpf(hips.get_node("LegR").rotation.x, 0.0, 0.2)
	var sway := sin(t * 0.9) * 0.03
	fig.get_node("ArmL").rotation.x = sway
	fig.get_node("ArmR").rotation.x = -sway
	fig.get_node("ArmL").rotation.z = -0.05
	fig.get_node("ArmR").rotation.z = 0.05
	hips.position.y = 0.82
	var body := fig.get_node_or_null("Baked")
	if body:
		body.position.y = sin(t * 2.2) * 0.006
		body.rotation.z = sin(t * 0.45) * 0.025


## Startled or leaping clear: arms thrown up, legs tucked.
static func leap_pose(fig: Node3D, k: float) -> void:
	var hips := fig.get_node_or_null("Hips")
	if hips == null:
		return
	hips.get_node("LegL").rotation.x = -0.7 * k
	hips.get_node("LegR").rotation.x = 0.4 * k
	fig.get_node("ArmL").rotation.x = -2.4 * k
	fig.get_node("ArmR").rotation.x = -2.1 * k
	fig.get_node("ArmL").rotation.z = -0.4 * k
	fig.get_node("ArmR").rotation.z = 0.4 * k


## Tumbling through the air: everything flails.
static func flail_pose(fig: Node3D, t: float) -> void:
	var hips := fig.get_node_or_null("Hips")
	if hips == null:
		return
	hips.get_node("LegL").rotation.x = sin(t * 17.0) * 0.9
	hips.get_node("LegR").rotation.x = sin(t * 15.0 + 1.0) * 0.9
	fig.get_node("ArmL").rotation.x = -1.6 + sin(t * 19.0) * 1.2
	fig.get_node("ArmR").rotation.x = -1.6 + sin(t * 21.0 + 2.0) * 1.2


## Dancing in a procession or a baraat: arms up and swaying, a bounce on
## every beat, the hips turning. `t` runs in seconds, `beat` in beats per second.
static func dance_pose(fig: Node3D, t: float, beat := 2.2, style := 0) -> void:
	var hips := fig.get_node_or_null("Hips")
	if hips == null:
		return
	var ph := t * beat * TAU
	var bounce := absf(sin(ph * 0.5))
	hips.get_node("LegL").rotation.x = sin(ph * 0.5) * 0.35
	hips.get_node("LegR").rotation.x = -sin(ph * 0.5) * 0.35
	var arm_l: Node3D = fig.get_node("ArmL")
	var arm_r: Node3D = fig.get_node("ArmR")
	if style == 0:
		# both hands up, wrists turning: the teenmaar step
		arm_l.rotation.x = -2.5 + sin(ph) * 0.3
		arm_r.rotation.x = -2.5 - sin(ph) * 0.3
		arm_l.rotation.z = -0.5 + sin(ph * 0.5) * 0.25
		arm_r.rotation.z = 0.5 + sin(ph * 0.5) * 0.25
	elif style == 2:
		# beating a drum held at the chest: forearms forward, sticks alternating
		arm_l.rotation.x = -1.3 + maxf(0.0, sin(ph * 2.0)) * 0.45
		arm_r.rotation.x = -1.3 + maxf(0.0, -sin(ph * 2.0)) * 0.45
		arm_l.rotation.z = -0.25
		arm_r.rotation.z = 0.25
	else:
		# one hand up, one at the hip: the baraat bhangra-and-nagin mix
		arm_l.rotation.x = -2.8 + sin(ph) * 0.2
		arm_r.rotation.x = -0.6 + sin(ph * 0.5) * 0.5
		arm_l.rotation.z = -0.2
		arm_r.rotation.z = 0.7
	hips.position.y = 0.82 + bounce * 0.05
	var body := fig.get_node_or_null("Baked")
	if body:
		body.position.y = bounce * 0.05
		body.rotation.z = sin(ph * 0.5) * 0.08
		arm_l.position.y = 1.44 + bounce * 0.05
		arm_r.position.y = 1.44 + bounce * 0.05
	fig.rotation.x = 0.0


static func _pick(arr: Array, rng: RandomNumberGenerator) -> String:
	return String(arr[rng.randi() % arr.size()])
