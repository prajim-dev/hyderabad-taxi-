class_name Landmarks
## Procedural, simplified models of Hyderabad's landmarks. Sizes are close to the
## real ones in metres. Each returns a Node3D whose origin sits on the ground.
## Better hand-made Blender models can replace any of these later: if
## res://assets/models/<id>.glb exists the city builder loads that instead.

const STONE := Color("#e2cfaa")
const STONE_DARK := Color("#b49a72")
const MARBLE := Color("#f3efe6")
const GRANITE := Color("#d8d4cc")
const FORT := Color("#c2a47a")

## How much room to keep clear of generated buildings, in metres.
const FOOTPRINT := {
	"charminar": 46.0, "mecca_masjid": 50.0, "gulzar_houz": 22.0, "laad_bazaar": 0.0,
	"hussain_sagar": 0.0, "buddha_statue": 0.0, "birla_mandir": 40.0, "necklace_road": 0.0,
	"clock_tower": 26.0, "railway_station": 70.0, "paradise_junction": 30.0,
	"kbr_park": 90.0, "checkpost": 28.0, "durgam_cheruvu": 0.0, "cable_bridge": 0.0,
	"cyber_towers": 60.0, "mindspace": 70.0, "stadium": 95.0, "fd_towers": 70.0,
	"golconda_fort": 120.0, "qutb_shahi_tombs": 70.0,
	"ameerpet_metro": 44.0, "kphb_metro": 44.0, "begumpet_airport": 70.0, "abids_gpo": 34.0,
	"koti_residency": 46.0, "dsnr_bus_station": 50.0, "rgia_terminal": 110.0,
	"uppal_stadium": 95.0, "lbnagar_metro": 44.0, "rythu_bazaar": 36.0,
	"falaknuma_palace": 80.0, "osmania_arts": 58.0, "botanical_garden": 80.0, "mir_alam_tank": 0.0,
}

## Lakes: landmark id -> radius in metres (before city scale).
const LAKES := {"hussain_sagar": 120.0, "durgam_cheruvu": 55.0, "mir_alam_tank": 55.0}


static func build(id: String) -> Node3D:
	var path := "res://assets/models/%s.glb" % id
	if ResourceLoader.exists(path):
		var scene: PackedScene = load(path)
		return scene.instantiate()
	var n := Node3D.new()
	n.name = id
	match id:
		"charminar": _charminar(n)
		"mecca_masjid": _masjid(n)
		"gulzar_houz": _fountain(n)
		"buddha_statue": _buddha(n)
		"birla_mandir": _temple(n)
		"clock_tower": _clock_tower(n)
		"railway_station": _station(n)
		"paradise_junction": _paradise(n)
		"kbr_park": _park(n)
		"checkpost": _checkpost(n)
		"cable_bridge": _cable_bridge(n)
		"cyber_towers": _cyber_towers(n)
		"mindspace": _tower_cluster(n, 5, 70.0)
		"stadium", "uppal_stadium": _stadium(n)
		"fd_towers": _tower_cluster(n, 6, 110.0)
		"golconda_fort": _golconda(n)
		"qutb_shahi_tombs": _tombs(n)
		"ameerpet_metro", "kphb_metro", "lbnagar_metro": _metro(n)
		"rythu_bazaar": _rythu_bazaar(n)
		"begumpet_airport": _old_airport(n)
		"abids_gpo": _gpo(n)
		"koti_residency": _residency(n)
		"dsnr_bus_station": _bus_station(n)
		"rgia_terminal": _terminal(n)
		"falaknuma_palace": _falaknuma(n)
		"osmania_arts": _osmania(n)
		"botanical_garden": _botanical(n)
		"mir_alam_tank": _mir_alam(n)
	return n


## Give every solid part that stands on the ground a collider, so the taxi
## can't drive through minarets, pillars, walls, trees or bridge rails.
## Flat parts (plazas, water, paving) and parts high in the air are skipped.
## ground_y is the root's height above the real ground (the cable bridge sits
## lower). Each collider is the drawn part's own shape: a hull of its corners
## for the simple solids (boxes, cylinders, domes, prisms), and its triangles
## for anything else. A bounding box would leave invisible corners round a
## dome, a hill or an octagonal fountain.
static func solidify(root: Node3D, ground_y := 0.0) -> int:
	var body := StaticBody3D.new()
	body.name = "Solid"
	var added := 0
	for mi in _meshes(root, Transform3D.IDENTITY):
		var m: MeshInstance3D = mi[0]
		var xf: Transform3D = mi[1]
		var ab: AABB = m.mesh.get_aabb()
		var world_ab: AABB = xf * ab
		var bottom := world_ab.position.y + ground_y
		var top := world_ab.end.y + ground_y
		if bottom > 1.4 or top < 0.5 or world_ab.size.y < 0.35:
			continue
		var size := ab.size * xf.basis.get_scale()
		if size.x < 0.08 or size.z < 0.08:
			continue
		var cs := _shape_for(m.mesh, xf)
		body.add_child(cs)
		added += 1
	if added > 0:
		root.add_child(body)
	else:
		body.free()
	return added


## The collider for one drawn part: a plain box or cylinder where that is
## exact (cheapest for physics), else a hull of the part's corners, using a
## coarser copy of a round mesh so the hull stays a few dozen points.
static func _shape_for(mesh: Mesh, xf: Transform3D) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var b := xf.basis
	var sc := b.get_scale()
	var square := absf(b.x.dot(b.y)) < 1e-3 * sc.x * sc.y and absf(b.x.dot(b.z)) < 1e-3 * sc.x * sc.z and absf(b.y.dot(b.z)) < 1e-3 * sc.y * sc.z
	var centre := xf * mesh.get_aabb().get_center()
	if square and mesh is BoxMesh:
		var bx := BoxShape3D.new()
		bx.size = (mesh as BoxMesh).size * sc
		cs.shape = bx
		cs.transform = Transform3D(b.orthonormalized(), centre)
		return cs
	if square and mesh is CylinderMesh:
		var c := mesh as CylinderMesh
		if is_equal_approx(c.top_radius, c.bottom_radius) and absf(sc.x - sc.z) < 0.01 * sc.x and c.radial_segments >= 12:
			var cy := CylinderShape3D.new()
			cy.radius = c.top_radius * sc.x
			cy.height = c.height * sc.y
			cs.shape = cy
			cs.transform = Transform3D(b.orthonormalized(), centre)
			return cs
	if mesh is BoxMesh or mesh is CylinderMesh or mesh is SphereMesh or mesh is PrismMesh:
		var hull := ConvexPolygonShape3D.new()
		var pts := PackedVector3Array()
		for v in corners(_coarse(mesh)):
			pts.append(xf * v)
		hull.points = pts
		cs.shape = hull
		return cs
	var tri := ConcavePolygonShape3D.new()
	var faces := mesh.get_faces()
	for i in faces.size():
		faces[i] = xf * faces[i]
	tri.set_faces(faces)
	tri.backface_collision = true
	cs.shape = tri
	return cs


static var _coarse_cache := {}


## A round mesh with at most 12 sides and 6 rings, for its collision hull.
static func _coarse(mesh: Mesh) -> Mesh:
	if mesh is CylinderMesh and ((mesh as CylinderMesh).radial_segments > 12 or (mesh as CylinderMesh).rings > 0):
		if not _coarse_cache.has(mesh):
			var c: CylinderMesh = mesh.duplicate()
			c.radial_segments = mini(c.radial_segments, 12)
			c.rings = 0
			_coarse_cache[mesh] = c
		return _coarse_cache[mesh]
	if mesh is SphereMesh and ((mesh as SphereMesh).radial_segments > 12 or (mesh as SphereMesh).rings > 6):
		if not _coarse_cache.has(mesh):
			var s: SphereMesh = mesh.duplicate()
			s.radial_segments = mini(s.radial_segments, 12)
			s.rings = mini(s.rings, 6)
			_coarse_cache[mesh] = s
		return _coarse_cache[mesh]
	return mesh


static var _corners := {}


## The distinct corners of a mesh (cached per mesh).
static func corners(mesh: Mesh) -> PackedVector3Array:
	if not _corners.has(mesh):
		var seen := {}
		var out := PackedVector3Array()
		for v in mesh.get_faces():
			var k := v.snapped(Vector3(0.001, 0.001, 0.001))
			if not seen.has(k):
				seen[k] = true
				out.append(v)
		_corners[mesh] = out
	return _corners[mesh]


static func _meshes(n: Node, xf: Transform3D) -> Array:
	var out := []
	for c in n.get_children():
		if c is CollisionObject3D:
			continue
		if c is Node3D:
			var cx: Transform3D = xf * (c as Node3D).transform
			if c is MeshInstance3D and (c as MeshInstance3D).mesh:
				out.append([c, cx])
			out.append_array(_meshes(c, cx))
	return out


static func _static_box(n: Node3D, size: Vector3, pos: Vector3, yaw := 0.0) -> void:
	var body := StaticBody3D.new()
	body.rotation.y = yaw
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.position = pos
	body.add_child(cs)
	n.add_child(body)


static func _static_cyl(n: Node3D, r: float, h: float, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	body.position = pos
	body.add_child(cs)
	n.add_child(body)


static func _minaret(n: Node3D, pos: Vector3, height: float, r: float, mat: Material, dome: Material) -> void:
	var stages := 4
	var h := height / stages
	for i in stages:
		var rr := r * (1.0 - i * 0.08)
		Paint.part(n, Paint.cyl(rr, rr, h * 0.9, 12), mat, pos + Vector3(0, h * i + h * 0.45, 0))
		Paint.part(n, Paint.cyl(rr * 1.35, rr * 1.35, 0.5, 12), mat, pos + Vector3(0, h * (i + 1) - 0.3, 0))
	Paint.part(n, Paint.sphere(r * 0.9, r * 1.6, 12), dome, pos + Vector3(0, height + r * 0.5, 0))
	Paint.part(n, Paint.cyl(0.05, 0.2, 1.6, 6), dome, pos + Vector3(0, height + r * 1.5, 0))


static func _arch_face(n: Node3D, centre: Vector3, rot_y: float, width: float, height: float, mat: Material) -> void:
	var holder := Node3D.new()
	holder.position = centre
	holder.rotation.y = rot_y
	n.add_child(holder)
	Paint.part(holder, Paint.box(Vector3(width, height, 0.6)), mat, Vector3(0, height * 0.5, 0))
	Paint.part(holder, Paint.sphere(width * 0.5, width * 0.5, 16), mat, Vector3(0, height, 0), Vector3.ZERO, Vector3(1, 1.6, 0.15))


static func _charminar(n: Node3D) -> void:
	# Four grand arches on a 20 m square, a gallery storey, a parapet, and four 56 m minarets.
	var s := Paint.world(STONE, 0.9)
	var d := Paint.world(Color("#4a3c33"), 1.0)
	var trim := Paint.world(Color("#f1e3c6"), 0.8)
	var side := 20.0
	var hh := 22.0
	var half := side * 0.5
	# four corner piers
	for x in [-1, 1]:
		for z in [-1, 1]:
			Paint.part(n, Paint.box(Vector3(5.0, hh, 5.0)), s, Vector3(x * (half - 2.5), hh * 0.5, z * (half - 2.5)))
			_static_box(n, Vector3(5.0, hh, 5.0), Vector3(x * (half - 2.5), hh * 0.5, z * (half - 2.5)))
	# lintels over the arches
	Paint.part(n, Paint.box(Vector3(side, 6.0, side)), s, Vector3(0, hh - 3.0, 0))
	for f in 4:
		var ang := f * PI * 0.5
		var dir := Vector3(sin(ang), 0, cos(ang))
		_arch_face(n, dir * (half + 0.05), ang, 9.0, 11.0, d)
		# gallery windows above
		for k in [-1, 0, 1]:
			var off: Vector3 = Vector3(cos(ang), 0, -sin(ang)) * float(k) * 5.0
			Paint.part(n, Paint.box(Vector3(2.2, 3.0, 0.3)), d, dir * (half + 0.1) + off + Vector3(0, hh + 2.0, 0), Vector3(0, ang, 0))
	# upper gallery storey and parapet
	Paint.part(n, Paint.box(Vector3(side - 1.0, 6.0, side - 1.0)), s, Vector3(0, hh + 3.0, 0))
	Paint.part(n, Paint.box(Vector3(side + 1.0, 0.8, side + 1.0)), trim, Vector3(0, hh + 0.2, 0))
	Paint.part(n, Paint.box(Vector3(side + 0.6, 0.8, side + 0.6)), trim, Vector3(0, hh + 6.2, 0))
	# small mosque dome on the roof (west side)
	Paint.part(n, Paint.sphere(2.2, 3.0), trim, Vector3(0, hh + 7.5, -half + 4.0))
	# minarets
	for x in [-1, 1]:
		for z in [-1, 1]:
			_minaret(n, Vector3(x * half, hh + 6.0, z * half), 26.0, 1.6, s, trim)
			Paint.part(n, Paint.cyl(2.2, 2.4, hh + 6.0, 14), s, Vector3(x * half, (hh + 6.0) * 0.5, z * half))
	# clock faces on the upper storey
	for f in 4:
		var ang2 := f * PI * 0.5
		var dir2 := Vector3(sin(ang2), 0, cos(ang2))
		Paint.part(n, Paint.cyl(1.4, 1.4, 0.2, 18), trim, dir2 * (half + 0.2) + Vector3(0, hh - 3.0, 0), Vector3(PI / 2, ang2, 0))


static func _masjid(n: Node3D) -> void:
	var s := Paint.world(Color("#9f8f78"), 0.95)
	var d := Paint.world(Color("#3d342e"), 1.0)
	Paint.part(n, Paint.box(Vector3(60, 22, 18)), s, Vector3(0, 11, 0))
	_static_box(n, Vector3(60, 22, 18), Vector3(0, 11, 0))
	for i in 5:
		_arch_face(n, Vector3(-20 + i * 10, 0, 9.05), 0.0, 6.0, 12.0, d)
	for x in [-1, 1]:
		Paint.part(n, Paint.cyl(2.0, 2.4, 30, 12), s, Vector3(x * 31, 15, 7))
		Paint.part(n, Paint.sphere(2.2, 3.0), s, Vector3(x * 31, 31, 7))
	# courtyard
	Paint.part(n, Paint.box(Vector3(70, 0.3, 40)), Paint.world(Color("#cdbb9c")), Vector3(0, 0.15, 28))


static func _fountain(n: Node3D) -> void:
	var s := Paint.world(Color("#e9d5b7"))
	Paint.part(n, Paint.cyl(8, 8, 1.0, 8), s, Vector3(0, 0.5, 0))
	Paint.part(n, Paint.cyl(7, 7, 0.2, 8), Paint.world(Color("#5c8fa0"), 0.1), Vector3(0, 1.0, 0))
	Paint.part(n, Paint.cyl(1.2, 1.6, 4.0, 8), s, Vector3(0, 2.5, 0))


static func _buddha(n: Node3D) -> void:
	# The monolith on the Gibraltar rock in the middle of the lake.
	var g := Paint.world(GRANITE, 0.7)
	var rock := Paint.world(Color("#7d746a"), 1.0)
	Paint.part(n, Paint.cyl(14, 18, 4, 10), rock, Vector3(0, 0, 0))
	Paint.part(n, Paint.box(Vector3(9, 3, 9)), g, Vector3(0, 3.5, 0))
	Paint.part(n, Paint.cyl(2.2, 3.4, 10, 14), g, Vector3(0, 10, 0))
	Paint.part(n, Paint.sphere(2.6, 4.5), g, Vector3(0, 15.5, 0))
	Paint.part(n, Paint.sphere(1.6), g, Vector3(0, 18.6, 0))
	Paint.part(n, Paint.sphere(0.7), g, Vector3(0, 20.2, 0))


static func _temple(n: Node3D) -> void:
	# White marble temple on a hillock, with a tall shikhara.
	var m := Paint.world(MARBLE, 0.4)
	var hill := Paint.world(Color("#8e8a6a"), 1.0)
	Paint.part(n, Paint.cyl(22, 36, 12, 12), hill, Vector3(0, 6, 0))
	Paint.part(n, Paint.box(Vector3(22, 6, 26)), m, Vector3(0, 15, 0))
	for i in 5:
		var r := 7.0 - i * 1.2
		Paint.part(n, Paint.cyl(r * 0.8, r, 3.5, 8), m, Vector3(0, 19.5 + i * 3.2, -4))
	Paint.part(n, Paint.sphere(1.0), Paint.world(Color("#d9a441"), 0.3, 0.8), Vector3(0, 36, -4))
	Paint.part(n, Paint.cyl(0.08, 0.08, 4, 4), m, Vector3(0, 38, -4))


static func _clock_tower(n: Node3D) -> void:
	var s := Paint.world(Color("#d8c7a0"), 0.9)
	var w := Paint.world(Color("#f7f1e3"), 0.6)
	Paint.part(n, Paint.box(Vector3(7, 4, 7)), s, Vector3(0, 2, 0))
	Paint.part(n, Paint.box(Vector3(5, 26, 5)), s, Vector3(0, 15, 0))
	_static_box(n, Vector3(7, 30, 7), Vector3(0, 15, 0))
	for f in 4:
		var ang := f * PI * 0.5
		Paint.part(n, Paint.cyl(1.6, 1.6, 0.2, 20), w, Vector3(sin(ang), 0, cos(ang)) * 2.6 + Vector3(0, 24, 0), Vector3(PI / 2, ang, 0))
	Paint.part(n, Paint.prism(Vector3(6, 5, 6)), Paint.world(Color("#8a4a3a")), Vector3(0, 30.5, 0))
	# park around it
	Paint.part(n, Paint.cyl(18, 18, 0.2, 16), Paint.world(Color("#6f9a5a")), Vector3(0, 0.1, 0))


static func _station(n: Node3D) -> void:
	var s := Paint.world(Color("#c97f5e"), 0.9)
	var w := Paint.world(Color("#efe2c8"), 0.8)
	Paint.part(n, Paint.box(Vector3(110, 14, 22)), s, Vector3(0, 7, 0))
	_static_box(n, Vector3(110, 14, 22), Vector3(0, 7, 0))
	for i in 9:
		_arch_face(n, Vector3(-48 + i * 12, 0, 11.05), 0.0, 5.0, 7.0, w)
	for x in [-1, 0, 1]:
		Paint.part(n, Paint.box(Vector3(10, 22, 10)), s, Vector3(x * 45, 11, 0))
		Paint.part(n, Paint.sphere(4.0, 5.0), w, Vector3(x * 45, 23.5, 0))


static func _paradise(n: Node3D) -> void:
	var s := Paint.world(Color("#f1e3c6"))
	Paint.part(n, Paint.cyl(14, 14, 12, 18), s, Vector3(0, 6, 0))
	Paint.part(n, Paint.cyl(15, 15, 1.2, 18), Paint.world(Color("#2f8f8a")), Vector3(0, 12.6, 0))
	Paint.part(n, Paint.box(Vector3(10, 2.5, 0.4)), Paint.glow(Color("#f2c230"), 1.0), Vector3(0, 10, 14.3))


static func _park(n: Node3D) -> void:
	var g := Paint.world(Color("#5d8a4a"))
	Paint.part(n, Paint.cyl(85, 85, 0.3, 24), g, Vector3(0, 0.15, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 60:
		var a := rng.randf() * TAU
		var r := rng.randf_range(10, 80)
		_tree(n, Vector3(cos(a) * r, 0, sin(a) * r), rng.randf_range(6, 12), rng)


static func _tree(n: Node3D, pos: Vector3, h: float, rng: RandomNumberGenerator) -> void:
	var trunk := Paint.world(Color("#5a4636"))
	var leaf := Paint.world(Color.from_hsv(rng.randf_range(0.22, 0.3), 0.5, rng.randf_range(0.35, 0.5)))
	Paint.part(n, Paint.cyl(0.25, 0.35, h * 0.5, 6), trunk, pos + Vector3(0, h * 0.25, 0))
	Paint.part(n, Paint.sphere(h * 0.32, h * 0.5, 8), leaf, pos + Vector3(0, h * 0.62, 0))


static func _checkpost(n: Node3D) -> void:
	var s := Paint.world(Color("#d9cbb4"))
	Paint.part(n, Paint.cyl(16, 16, 0.6, 20), Paint.world(Color("#6f9a5a")), Vector3(0, 0.3, 0))
	_static_cyl(n, 16, 0.6, Vector3(0, 0.3, 0))   # exactly the drawn lawn kerb
	Paint.part(n, Paint.cyl(1.5, 2.0, 12, 8), s, Vector3(0, 6, 0))
	Paint.part(n, Paint.sphere(2.0), Paint.world(Color("#d9a441"), 0.3, 0.6), Vector3(0, 13, 0))


static func _cable_bridge(n: Node3D) -> void:
	# Deck runs along local X, 240 m long; a single tall pylon with fanned cables.
	var deck := Paint.world(Color("#9aa3ad"), 0.6)
	var white := Paint.world(Color("#f4f4f4"), 0.4)
	Paint.part(n, Paint.box(Vector3(240, 1.2, 20)), deck, Vector3(0, 8, 0))
	_static_box(n, Vector3(240, 1.2, 20), Vector3(0, 8, 0))
	for z in [-9.6, 9.6]:
		Paint.part(n, Paint.box(Vector3(240, 1.0, 0.3)), white, Vector3(0, 9.0, z))
	Paint.part(n, Paint.box(Vector3(4, 80, 4)), white, Vector3(0, 40, 0))
	for i in 10:
		var x := -110.0 + i * 24.0
		if absf(x) < 8.0:
			continue
		var top := Vector3(0, 76 - absf(x) * 0.1, 0)
		var bottom := Vector3(x, 8.6, 0)
		var mid := (top + bottom) * 0.5
		var length := top.distance_to(bottom)
		var cable := Paint.part(n, Paint.box(Vector3(0.25, length, 0.25)), Paint.glow(Color("#c8e0ff"), 0.8), mid)
		cable.rotation.z = atan2(bottom.x - top.x, top.y - bottom.y)


static func _cyber_towers(n: Node3D) -> void:
	var g := Paint.glass(Color(0.35, 0.5, 0.62))
	var s := Paint.world(Color("#dfe7ee"), 0.5)
	var c := Paint.cyl(40, 40, 50, 24)
	Paint.part(n, c, g, Vector3(0, 25, 0), Vector3.ZERO, Vector3(1, 1, 0.45))
	_static_box(n, Vector3(80, 50, 36), Vector3(0, 25, 0))
	for k in 8:
		Paint.part(n, Paint.cyl(40.5, 40.5, 0.6, 24), s, Vector3(0, k * 6.2 + 3, 0), Vector3.ZERO, Vector3(1, 1, 0.46))


static func _tower_cluster(n: Node3D, count: int, max_h: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = count * 31 + int(max_h)
	for i in count:
		var a := TAU * i / count
		var pos := Vector3(cos(a), 0, sin(a)) * 34.0
		var h := rng.randf_range(max_h * 0.55, max_h)
		var w := rng.randf_range(16, 24)
		Paint.part(n, Paint.box(Vector3(w, h, w)), Paint.glass(Color.from_hsv(rng.randf_range(0.53, 0.6), 0.35, rng.randf_range(0.45, 0.65))), pos + Vector3(0, h * 0.5, 0))
		Paint.part(n, Paint.box(Vector3(w + 0.6, 1.2, w + 0.6)), Paint.world(Color("#e7ecef")), pos + Vector3(0, h, 0))
		_static_box(n, Vector3(w, h, w), pos + Vector3(0, h * 0.5, 0))


static func _stadium(n: Node3D) -> void:
	var s := Paint.world(Color("#d6dde3"), 0.7)
	var seats := Paint.world(Color("#4c6fa0"), 0.9)
	Paint.part(n, Paint.cyl(60, 60, 0.3, 32), Paint.world(Color("#5d9a4a")), Vector3(0, 0.15, 0), Vector3.ZERO, Vector3(1, 1, 0.7))
	for i in 28:
		var a := TAU * i / 28
		var p := Vector3(cos(a) * 78, 0, sin(a) * 56)
		var seg := Paint.part(n, Paint.box(Vector3(20, 14, 10)), seats if i % 2 == 0 else s, p + Vector3(0, 7, 0))
		seg.rotation.y = -a + PI / 2
		_static_box(n, Vector3(20, 14, 10), p + Vector3(0, 7, 0), seg.rotation.y)   # turned with the stand
	for i in 4:
		var a2 := TAU * i / 4 + PI / 4
		Paint.part(n, Paint.box(Vector3(1.5, 40, 1.5)), s, Vector3(cos(a2) * 90, 20, sin(a2) * 66))
		Paint.part(n, Paint.box(Vector3(6, 3, 1)), Paint.glow(Color(1, 1, 0.9), 2.0), Vector3(cos(a2) * 90, 40, sin(a2) * 66))


static func _golconda(n: Node3D) -> void:
	# A granite hill with the citadel on top, ringed by crenellated walls and a gate.
	var rock := Paint.world(Color("#8f7c62"), 1.0)
	var wall := Paint.world(FORT, 0.95)
	Paint.part(n, Paint.cyl(18, 60, 34, 14), rock, Vector3(0, 17, 0))
	_static_cyl(n, 44, 34, Vector3(0, 17, 0))
	Paint.part(n, Paint.box(Vector3(22, 12, 16)), wall, Vector3(0, 40, 0))
	Paint.part(n, Paint.cyl(4, 4, 16, 10), wall, Vector3(10, 42, 7))
	Paint.part(n, Paint.cyl(4, 4, 16, 10), wall, Vector3(-10, 42, 7))
	# outer walls with bastions
	var seg := 22
	for i in seg:
		var a := TAU * i / seg
		var a2 := TAU * (i + 1) / seg
		if i == 0:
			continue   # the gate opening faces +x
		var p1 := Vector3(cos(a), 0, sin(a)) * 105.0
		var p2 := Vector3(cos(a2), 0, sin(a2)) * 105.0
		var mid := (p1 + p2) * 0.5
		var length := p1.distance_to(p2)
		var w := Paint.part(n, Paint.box(Vector3(length, 9, 3)), wall, mid + Vector3(0, 4.5, 0))
		w.rotation.y = -atan2(p2.z - p1.z, p2.x - p1.x)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(length, 9, 3)
		cs.shape = sh
		body.add_child(cs)
		body.position = mid + Vector3(0, 4.5, 0)
		body.rotation.y = w.rotation.y
		n.add_child(body)
		Paint.part(n, Paint.cyl(5, 5.5, 12, 10), wall, p1 + Vector3(0, 6, 0))
	# the Fateh Darwaza gate
	for z in [-9, 9]:
		Paint.part(n, Paint.box(Vector3(6, 14, 6)), wall, Vector3(105, 7, z))
	Paint.part(n, Paint.box(Vector3(6, 4, 24)), wall, Vector3(105, 13, 0))


static func _tombs(n: Node3D) -> void:
	var s := Paint.world(Color("#b9a184"), 0.95)
	var d := Paint.world(Color("#6d5f50"), 1.0)
	for i in 4:
		var p := Vector3((i % 2) * 60 - 30, 0, int(i / 2) * 60 - 30)
		var size := 18.0 + i * 2.0
		Paint.part(n, Paint.box(Vector3(size + 8, 3, size + 8)), s, p + Vector3(0, 1.5, 0))
		Paint.part(n, Paint.box(Vector3(size, size * 0.7, size)), s, p + Vector3(0, 3 + size * 0.35, 0))
		# the plinth and the tomb above it, each exactly as drawn
		_static_box(n, Vector3(size + 8, 3, size + 8), p + Vector3(0, 1.5, 0))
		_static_box(n, Vector3(size, size * 0.7, size), p + Vector3(0, 3 + size * 0.35, 0))
		for f in 4:
			var ang := f * PI * 0.5
			_arch_face(n, p + Vector3(sin(ang), 0, cos(ang)) * (size * 0.5 + 0.05) + Vector3(0, 3, 0), ang, size * 0.3, size * 0.4, d)
		Paint.part(n, Paint.cyl(size * 0.32, size * 0.36, 2, 16), s, p + Vector3(0, 4 + size * 0.7, 0))
		Paint.part(n, Paint.sphere(size * 0.34, size * 0.6, 16), s, p + Vector3(0, 5 + size * 0.7 + size * 0.15, 0))


## An elevated metro station: a long concourse on paired piers, a curved
## roof, the stair towers at each end and a short run of viaduct either side.
static func _metro(n: Node3D) -> void:
	var conc := Paint.world(Color("#d9d6cf"), 0.8)
	var blue := Paint.world(Color("#2f6fa8"), 0.6)
	var glass := Paint.world(Color("#8fb3c9"), 0.2, 0.3)
	for x in [-30, -10, 10, 30]:
		for z in [-5, 5]:
			Paint.part(n, Paint.cyl(0.9, 1.0, 9.0, 12), conc, Vector3(x, 4.5, z))
	Paint.part(n, Paint.box(Vector3(72, 1.4, 16)), conc, Vector3(0, 9.7, 0))
	Paint.part(n, Paint.box(Vector3(64, 4.0, 14)), glass, Vector3(0, 12.4, 0))
	Paint.part(n, Paint.cyl(9.0, 9.0, 66, 16), blue, Vector3(0, 13.2, 0), Vector3(0, 0, PI / 2), Vector3(1, 1, 0.9))
	# viaduct runs, held up by single piers
	for side in [-1, 1]:
		Paint.part(n, Paint.box(Vector3(40, 1.2, 9)), conc, Vector3(side * 56, 9.6, 0))
		Paint.part(n, Paint.cyl(1.1, 1.2, 9.0, 12), conc, Vector3(side * 58, 4.5, 0))
	# stair and lift towers down to the footpath
	for x in [-34, 34]:
		Paint.part(n, Paint.box(Vector3(5, 10, 6)), blue, Vector3(x, 5, 11))
		Paint.part(n, Paint.box(Vector3(5.4, 0.5, 6.4)), conc, Vector3(x, 10.2, 11))
	Paint.part(n, Paint.box(Vector3(14, 1.6, 0.3)), Paint.glow(Color("#f2f2f2"), 0.6), Vector3(0, 11.2, 8.2))


## The old Begumpet terminal: a low white block, a control tower with a
## glass cab, and a parked twin-prop on the apron.
static func _old_airport(n: Node3D) -> void:
	var w := Paint.world(Color("#efece4"), 0.85)
	var glass := Paint.world(Color("#6f9fb8"), 0.2, 0.3)
	Paint.part(n, Paint.box(Vector3(90, 9, 22)), w, Vector3(0, 4.5, 0))
	Paint.part(n, Paint.box(Vector3(86, 2.4, 0.3)), glass, Vector3(0, 5.5, 11.1))
	Paint.part(n, Paint.box(Vector3(96, 0.6, 26)), Paint.world(Color("#c8c2b6")), Vector3(0, 9.3, 0))
	Paint.part(n, Paint.cyl(3.2, 3.6, 24, 16), w, Vector3(38, 12, -4))
	Paint.part(n, Paint.cyl(5.0, 4.2, 3.4, 12), glass, Vector3(38, 25.7, -4))
	Paint.part(n, Paint.cyl(5.4, 5.4, 0.5, 12), w, Vector3(38, 27.6, -4))
	# apron and a parked plane behind the terminal
	Paint.part(n, Paint.box(Vector3(80, 0.05, 40)), Paint.world(Color("#8d8b86")), Vector3(0, 0.03, -36))
	var body := Paint.world(Color("#f4f4f0"), 0.5)
	Paint.part(n, Paint.cyl(1.4, 1.4, 22, 14), body, Vector3(-10, 2.6, -36), Vector3(0, 0, PI / 2))
	Paint.part(n, Paint.box(Vector3(3, 0.35, 26)), body, Vector3(-10, 2.8, -36))
	Paint.part(n, Paint.box(Vector3(0.3, 4, 3)), Paint.world(Color("#c23b2e")), Vector3(-20, 4.6, -36))


## Abids General Post Office: a stone block with a colonnade and a dome.
static func _gpo(n: Node3D) -> void:
	var s := Paint.world(Color("#d9c3a0"), 0.9)
	var w := Paint.world(Color("#f3ead8"), 0.8)
	Paint.part(n, Paint.box(Vector3(46, 14, 18)), s, Vector3(0, 7, 0))
	for i in 10:
		Paint.part(n, Paint.cyl(0.6, 0.7, 10, 10), w, Vector3(-18 + i * 4, 5, 9.8))
	Paint.part(n, Paint.box(Vector3(44, 1.4, 3)), w, Vector3(0, 10.7, 9.8))
	Paint.part(n, Paint.cyl(6, 6, 4, 18), s, Vector3(0, 16, 0))
	Paint.part(n, Paint.sphere(6.0, 6.0), Paint.world(Color("#8a6b4e")), Vector3(0, 18, 0))
	Paint.part(n, Paint.box(Vector3(1.2, 1.6, 1.0)), Paint.world(Color("#c23b2e")), Vector3(14, 0.8, 13))


## The British Residency (Koti): a white Palladian front with tall columns
## and a pediment, set back in its garden.
static func _residency(n: Node3D) -> void:
	var w := Paint.world(Color("#f2ede2"), 0.7)
	var y := Paint.world(Color("#e9d9a8"), 0.8)
	Paint.part(n, Paint.cyl(40, 40, 0.2, 20), Paint.world(Color("#6f9a5a")), Vector3(0, 0.1, 0))
	Paint.part(n, Paint.box(Vector3(56, 18, 20)), y, Vector3(0, 9, -6))
	Paint.part(n, Paint.box(Vector3(26, 2, 8)), w, Vector3(0, 1, 8))
	for i in 6:
		Paint.part(n, Paint.cyl(0.9, 1.0, 16, 12), w, Vector3(-10 + i * 4, 10, 10))
	Paint.part(n, Paint.prism(Vector3(28, 6, 8)), w, Vector3(0, 21, 8))
	Paint.part(n, Paint.box(Vector3(28, 1.2, 8.6)), w, Vector3(0, 18.4, 8))


## Dilsukhnagar bus station: a long saw-tooth canopy over the bays, a ticket
## block and red-and-cream buses waiting in a row.
static func _bus_station(n: Node3D) -> void:
	var c := Paint.world(Color("#d6d2c8"), 0.85)
	var roof := Paint.world(Color("#b8614a"), 0.8)
	Paint.part(n, Paint.box(Vector3(70, 0.05, 30)), Paint.world(Color("#7c7a76")), Vector3(0, 0.03, 0))
	for x in range(-30, 31, 10):
		Paint.part(n, Paint.cyl(0.4, 0.4, 6, 8), c, Vector3(x, 3, -8))
		Paint.part(n, Paint.box(Vector3(10, 0.4, 12)), roof, Vector3(x, 6.4, -12), Vector3(-0.12, 0, 0))
	Paint.part(n, Paint.box(Vector3(18, 7, 8)), c, Vector3(0, 3.5, -20))
	Paint.part(n, Paint.box(Vector3(12, 1.6, 0.3)), Paint.glow(Color("#f2c230"), 0.8), Vector3(0, 6, -15.8))
	var red := Paint.world(Color("#b83a2e"), 0.6)
	var cream := Paint.world(Color("#efe2c0"), 0.6)
	for i in 4:
		var x := -24 + i * 14
		Paint.part(n, Paint.box(Vector3(2.5, 1.6, 11)), red, Vector3(x, 1.2, 4))
		Paint.part(n, Paint.box(Vector3(2.5, 1.2, 11)), cream, Vector3(x, 2.6, 4))


## The Shamshabad terminal: a long glass hall under a wave roof, a drop-off
## canopy at the kerb and a tall control tower.
static func _terminal(n: Node3D) -> void:
	var glass := Paint.world(Color("#7fa9c2"), 0.15, 0.4)
	var roof := Paint.world(Color("#e7e6e2"), 0.5, 0.2)
	var c := Paint.world(Color("#d2d0ca"), 0.8)
	Paint.part(n, Paint.box(Vector3(150, 16, 40)), glass, Vector3(0, 8, 0))
	_static_box(n, Vector3(150, 16, 40), Vector3(0, 8, 0))
	for i in 6:
		Paint.part(n, Paint.cyl(14, 14, 26, 18), roof, Vector3(-62.5 + i * 25, 14.5, 0), Vector3(PI / 2, 0, 0), Vector3(1, 1, 1.0))
	Paint.part(n, Paint.box(Vector3(130, 0.8, 12)), roof, Vector3(0, 7.5, 26))
	for x in range(-60, 61, 20):
		Paint.part(n, Paint.cyl(0.5, 0.5, 7.5, 8), c, Vector3(x, 3.75, 31))
	Paint.part(n, Paint.box(Vector3(60, 2, 0.3)), Paint.glow(Color("#f2f2f2"), 0.5), Vector3(0, 13, 20.2))
	Paint.part(n, Paint.cyl(4, 5, 46, 16), c, Vector3(90, 23, -30))
	Paint.part(n, Paint.cyl(8, 6, 6, 14), glass, Vector3(90, 49, -30))
	Paint.part(n, Paint.cyl(8.6, 8.6, 0.8, 14), roof, Vector3(90, 52.4, -30))


## Mehdipatnam Rythu Bazaar: rows of open sheds on thin posts, tin roofs and
## heaps of tomatoes, greens, onions and bananas on the stalls.
static func _rythu_bazaar(n: Node3D) -> void:
	var post := Paint.world(Color("#8f8a80"), 0.6, 0.3)
	var roof := Paint.world(Color("#9fb2b8"), 0.5, 0.4)
	var table := Paint.world(Color("#a07a52"), 0.9)
	var heaps := [Color("#c8382c"), Color("#4f8a3a"), Color("#c99a5a"), Color("#e3c23a"), Color("#7a3f6b")]
	Paint.part(n, Paint.box(Vector3(56, 0.05, 40)), Paint.world(Color("#8c877e")), Vector3(0, 0.03, 0))
	var k := 0
	for row in 3:
		var z := -14.0 + row * 14.0
		for x in [-22.0, -11.0, 0.0, 11.0, 22.0]:
			Paint.part(n, Paint.cyl(0.12, 0.12, 3.2, 6), post, Vector3(x - 4.5, 1.6, z - 3.5))
			Paint.part(n, Paint.cyl(0.12, 0.12, 3.2, 6), post, Vector3(x + 4.5, 1.6, z + 3.5))
		Paint.part(n, Paint.box(Vector3(54, 0.25, 9)), roof, Vector3(0, 3.3, z), Vector3(0.06, 0, 0))
		for x in [-22.0, -11.0, 0.0, 11.0, 22.0]:
			Paint.part(n, Paint.box(Vector3(8, 0.9, 2.4)), table, Vector3(x, 0.45, z))
			var c: Color = heaps[k % heaps.size()]
			k += 1
			Paint.part(n, Paint.sphere(1.4, 0.9, 10), Paint.world(c, 0.7), Vector3(x - 2, 1.1, z), Vector3.ZERO, Vector3(1.2, 1, 0.7))
			Paint.part(n, Paint.sphere(1.4, 0.9, 10), Paint.world(heaps[k % heaps.size()], 0.7), Vector3(x + 2, 1.1, z), Vector3.ZERO, Vector3(1.2, 1, 0.7))
	# the green market board at the gate
	Paint.part(n, Paint.box(Vector3(14, 2.2, 0.3)), Paint.world(Color("#2f7a4a"), 0.7), Vector3(0, 5.4, 21))
	Paint.part(n, Paint.box(Vector3(0.3, 5.4, 0.3)), post, Vector3(-6.5, 2.7, 21))
	Paint.part(n, Paint.box(Vector3(0.3, 5.4, 0.3)), post, Vector3(6.5, 2.7, 21))


## Falaknuma Palace: a white Palladian front on a raised terrace, two long
## wings curving back like a scorpion's claws, domed corner pavilions and a
## marble fountain on the lawn in front.
static func _falaknuma(n: Node3D) -> void:
	var w := Paint.world(Color("#f4efe4"), 0.6)
	var cream := Paint.world(Color("#eadbb8"), 0.75)
	var trim := Paint.world(Color("#c9a86a"), 0.5, 0.3)
	var lawn := Paint.world(Color("#6f9a5a"))
	Paint.part(n, Paint.cyl(58, 58, 0.2, 28), lawn, Vector3(0, 0.1, 0))
	# terrace and the main block
	Paint.part(n, Paint.box(Vector3(48, 2.4, 26)), cream, Vector3(0, 1.2, -14))
	Paint.part(n, Paint.box(Vector3(36, 14, 18)), w, Vector3(0, 9.4, -16))
	for i in 8:
		Paint.part(n, Paint.cyl(0.8, 0.9, 11, 12), w, Vector3(-14 + i * 4, 7.9, -6))
	Paint.part(n, Paint.box(Vector3(34, 1.2, 4)), trim, Vector3(0, 13.9, -6))
	Paint.part(n, Paint.prism(Vector3(20, 5, 4)), w, Vector3(0, 17, -6))
	# the curved wings, each a chain of turned blocks along an arc
	for side: float in [-1.0, 1.0]:
		for k in 7:
			var a := 0.25 + k * 0.2
			var c := Vector3(side * (18 + sin(a) * 20), 0, -16 - (1.0 - cos(a)) * 30 - k * 2.5)
			Paint.part(n, Paint.box(Vector3(9, 9, 8)), w, c + Vector3(0, 4.5, 0), Vector3(0, -side * a, 0))
			Paint.part(n, Paint.box(Vector3(9.4, 0.6, 8.4)), trim, c + Vector3(0, 9.2, 0), Vector3(0, -side * a, 0))
		var tip := Vector3(side * 36, 0, -52)
		Paint.part(n, Paint.cyl(4, 4, 12, 14), w, tip + Vector3(0, 6, 0))
		Paint.part(n, Paint.sphere(4.2, 4.2, 14), cream, tip + Vector3(0, 13, 0))
	# fountain and a path up to the porch
	Paint.part(n, Paint.box(Vector3(6, 0.05, 30)), Paint.world(Color("#d8cbb0")), Vector3(0, 0.25, 18))
	Paint.part(n, Paint.cyl(6, 6.4, 0.8, 20), Paint.world(Color("#e9e4da"), 0.4), Vector3(0, 0.4, 22))
	Paint.part(n, Paint.cyl(0.6, 0.9, 3.2, 10), w, Vector3(0, 1.6, 22))
	Paint.part(n, Paint.sphere(1.4, 0.8, 12), Paint.world(Color("#9fc6d8"), 0.1, 0.2), Vector3(0, 3.4, 22))
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for i in 14:
		var x := -48.0 + i * 7.4
		if absf(x) < 8.0:
			continue
		_tree(n, Vector3(x, 0, 40 + rng.randf_range(-3, 3)), rng.randf_range(7, 11), rng)


## Osmania University Arts College: grey granite in the Qutb Shahi style, a
## tall central block with one great pointed arch, and long arcaded wings.
static func _osmania(n: Node3D) -> void:
	var g := Paint.world(Color("#b9b4aa"), 0.9)
	var dark := Paint.world(Color("#6e6a64"), 0.9)
	var lawn := Paint.world(Color("#6f9a5a"))
	Paint.part(n, Paint.box(Vector3(110, 0.2, 60)), lawn, Vector3(0, 0.1, 12))
	# central block and its arch
	Paint.part(n, Paint.box(Vector3(26, 26, 16)), g, Vector3(0, 13, -10))
	Paint.part(n, Paint.box(Vector3(10, 14, 0.4)), dark, Vector3(0, 7, -1.9))
	Paint.part(n, Paint.prism(Vector3(10, 6, 0.4)), dark, Vector3(0, 17, -1.9))
	for x in [-11.0, 11.0]:
		Paint.part(n, Paint.cyl(1.4, 1.6, 30, 10), g, Vector3(x, 15, -2))
		Paint.part(n, Paint.sphere(1.8, 2.4, 10), g, Vector3(x, 31, -2))
	# wings with a row of arches each
	for side: float in [-1.0, 1.0]:
		Paint.part(n, Paint.box(Vector3(38, 14, 14)), g, Vector3(side * 32, 7, -10))
		for i in 7:
			var x := side * (16 + i * 5)
			Paint.part(n, Paint.box(Vector3(2.6, 6, 0.3)), dark, Vector3(x, 4, -2.9))
			Paint.part(n, Paint.prism(Vector3(2.6, 1.6, 0.3)), dark, Vector3(x, 7.8, -2.9))
		Paint.part(n, Paint.box(Vector3(38, 1.0, 14.6)), dark, Vector3(side * 32, 14.2, -10))
	Paint.part(n, Paint.box(Vector3(6, 0.05, 32)), Paint.world(Color("#cfc4ae")), Vector3(0, 0.25, 22))
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	for i in 16:
		var z := 6.0 + (i / 2) * 5.0
		_tree(n, Vector3(-8.0 if i % 2 == 0 else 8.0, 0, z), rng.randf_range(6, 10), rng)


## Botanical Garden (Kondapur): lawns and dense trees, a glasshouse with a
## domed roof, flower beds in rows and a curved walking path.
static func _botanical(n: Node3D) -> void:
	var lawn := Paint.world(Color("#5f8f4a"))
	var glass := Paint.world(Color("#a9d3d8"), 0.1, 0.3)
	var frame := Paint.world(Color("#e8e6e0"), 0.5, 0.4)
	Paint.part(n, Paint.cyl(80, 80, 0.25, 28), lawn, Vector3(0, 0.12, 0))
	Paint.part(n, Paint.box(Vector3(26, 7, 14)), glass, Vector3(-20, 3.5, -10))
	Paint.part(n, Paint.sphere(8, 8, 16), glass, Vector3(-20, 7, -10))
	for x in [-32.5, -26.0, -20.0, -14.0, -7.5]:
		Paint.part(n, Paint.box(Vector3(0.3, 7.2, 14.2)), frame, Vector3(x, 3.6, -10))
	var beds := [Color("#d8455a"), Color("#f2c230"), Color("#e07a3a"), Color("#a25ec2"), Color("#f4f0e8")]
	for i in 10:
		var c: Color = beds[i % beds.size()]
		Paint.part(n, Paint.box(Vector3(10, 0.45, 2.6)), Paint.world(c, 0.8), Vector3(12 + (i % 2) * 13, 0.22, -26 + (i / 2) * 6))
	for i in 24:
		var a := TAU * i / 24.0
		Paint.part(n, Paint.box(Vector3(9, 0.04, 3)), Paint.world(Color("#c9b892")), Vector3(cos(a) * 46, 0.27, sin(a) * 46), Vector3(0, -a, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 123
	for i in 70:
		var a := rng.randf() * TAU
		var r := rng.randf_range(28, 76)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if absf(r - 46.0) < 4.0:
			continue
		_tree(n, p, rng.randf_range(6, 14), rng)


## Mir Alam Tank's old bund: a long curved wall of round arches on the far
## shore, set just outside the water. The water itself is a city lake.
static func _mir_alam(n: Node3D) -> void:
	var stone := Paint.world(Color("#cdbb98"), 0.9)
	var r := float(LAKES.mir_alam_tank) * 2.0 + 6.0
	for i in 15:
		var a := PI * 0.15 + i * PI * 0.05
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		Paint.part(n, Paint.cyl(3.4, 3.4, 2.2, 14), stone, p + Vector3(0, 0, 0), Vector3(PI / 2, 0, 0) + Vector3(0, -a + PI / 2, 0))
		Paint.part(n, Paint.box(Vector3(1.2, 3.6, 2.4)), stone, p + Vector3(0, 1.8, 0), Vector3(0, -a + PI / 2, 0))
