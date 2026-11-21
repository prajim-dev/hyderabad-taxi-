class_name RoadHazards
extends Node3D
## Hyderabad road surface: potholes, speed breakers and monsoon puddles laid
## along the streets, plus cheap lookups the cars use every physics frame.
##
## - Speed breakers are real bumps (cylinder colliders), so the suspension
##   rides over them; taken fast, the car launches.
## - Potholes are shallow dips: a wheel that drops in gets a sharp jolt, the
##   car loses a little condition at speed, and passengers complain.
## - Puddles cut grip (aquaplaning above ~55 km/h), slow the car and splash.
## Old City and Golconda lanes have the most potholes; HITEC City the fewest.

const CELL := 20.0
const POTHOLE_CHANCE := {"market": 0.1, "heritage": 0.16, "fort": 0.14, "colonial": 0.08, "lakefront": 0.05, "hills": 0.05, "campus": 0.03, "tech": 0.02}
const BREAKER_CHANCE := {"market": 0.06, "heritage": 0.05, "fort": 0.05, "colonial": 0.05, "lakefront": 0.04, "hills": 0.06, "campus": 0.07, "tech": 0.03}
const PUDDLE_CHANCE := {"market": 0.05, "heritage": 0.05, "fort": 0.03, "colonial": 0.04, "lakefront": 0.06, "hills": 0.03, "campus": 0.03, "tech": 0.02}

var items: Array = []            # [{kind, pos: Vector3, r: float, t: Vector3}]
var breaker_body: StaticBody3D
var _grid := {}
var rng := RandomNumberGenerator.new()


func build(city: CityBuilder) -> void:
	rng.seed = 1908   # the year of the great Musi flood
	var net := city.net
	var style_of := {}
	for d in city.districts:
		style_of[d.id] = d.style
	for id in net.points.size():
		var p := net.points[id]
		if p.y > 0.5:
			continue   # nothing on the elevated expressway
		var did := net.district_of[id]
		var style: String = style_of.get(did, "")
		var arterial := did == ""
		var nbs := net.neighbours(id)
		if nbs.is_empty():
			continue
		var t := net.points[nbs[0]] - p
		t.y = 0
		if t.length() < 4.0:
			continue
		var seg_len := t.length()
		t = t.normalized()
		var left := Vector3(t.z, 0, -t.x)
		var half := net.widths[id] * 0.5
		var along := p + t * rng.randf_range(0.25, 0.75) * seg_len
		if city.in_lake(along):
			continue
		var pc: float = POTHOLE_CHANCE.get(style, 0.03) * (0.5 if arterial else 1.0)
		if rng.randf() < pc:
			var n := 1 + (rng.randi() % 3 if style in ["heritage", "fort"] else 0)
			for k in n:
				var off := rng.randf_range(-half * 0.8, half * 0.8)
				_add("pothole", along + left * off + t * rng.randf_range(-3.0, 3.0), rng.randf_range(0.45, 0.9), t)
		if not arterial and rng.randf() < float(BREAKER_CHANCE.get(style, 0.03)) and nbs.size() <= 2:
			_add("breaker", p + t * minf(6.0, seg_len * 0.3), half, t)
		if rng.randf() < float(PUDDLE_CHANCE.get(style, 0.03)):
			var off2 := rng.randf_range(-half * 0.7, half * 0.7)
			_add("puddle", along + left * off2, rng.randf_range(1.6, 3.2), t)
	_build_visuals(city.draw_distance)


func _add(kind: String, pos: Vector3, r: float, t: Vector3) -> void:
	pos.y = 0.0
	var item := {"kind": kind, "pos": pos, "r": r, "t": t, "i": items.size()}
	items.append(item)
	var k := Vector2i(floori(pos.x / CELL), floori(pos.z / CELL))
	if not _grid.has(k):
		_grid[k] = []
	_grid[k].append(item)


## The hazard under a point, or an empty dictionary.
func at(p: Vector3) -> Dictionary:
	var k := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var cell = _grid.get(Vector2i(k.x + dx, k.y + dz))
			if cell == null:
				continue
			for it in cell:
				var d := Vector2(p.x - it.pos.x, p.z - it.pos.z)
				if it.kind == "breaker":
					# a strip across the road: close along the road, within the width across it
					var t: Vector3 = it.t
					var along := absf(d.x * t.x + d.y * t.z)
					var across := absf(d.x * t.z - d.y * t.x)
					if along < 1.0 and across < float(it.r):
						return it
				elif d.length() < float(it.r):
					return it
	return {}


## Is there a speed breaker within `dist` metres ahead along `dir`? (traffic slows for them)
func breaker_ahead(p: Vector3, dir: Vector3, dist := 12.0) -> bool:
	for step in [4.0, 8.0, dist]:
		var h := at(p + dir * step)
		if h.get("kind", "") == "breaker":
			return true
	return false


func count(kind: String) -> int:
	var n := 0
	for it in items:
		if it.kind == kind:
			n += 1
	return n


func _build_visuals(draw_distance: float) -> void:
	var pots := []
	var breakers := []
	var puddles := []
	for it in items:
		match it.kind:
			"pothole": pots.append(it)
			"breaker": breakers.append(it)
			"puddle": puddles.append(it)
	# potholes: dark, broken-edged dips (two overlapping discs)
	if not pots.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = Paint.cyl(1.0, 1.0, 0.02, 9)
		mm.instance_count = pots.size() * 2
		for i in pots.size():
			var it: Dictionary = pots[i]
			var r: float = it.r
			var rot := Basis(Vector3.UP, rng.randf() * TAU)
			mm.set_instance_transform(i * 2, Transform3D(rot.scaled_local(Vector3(r * 1.25, 1, r)), it.pos + Vector3(0, 0.1, 0)))
			mm.set_instance_color(i * 2, Color(0.42, 0.38, 0.34))
			mm.set_instance_transform(i * 2 + 1, Transform3D(rot.scaled_local(Vector3(r * 0.9, 1, r * 0.75)), it.pos + Vector3(0, 0.11, 0)))
			mm.set_instance_color(i * 2 + 1, Color(0.12, 0.11, 0.1))
		_mm(mm, Paint.vertex_colored(1.0), draw_distance * 0.5)
	# puddles: glossy, sky-reflecting water
	if not puddles.is_empty():
		var mm2 := MultiMesh.new()
		mm2.transform_format = MultiMesh.TRANSFORM_3D
		mm2.mesh = Paint.cyl(1.0, 1.0, 0.01, 14)
		mm2.instance_count = puddles.size()
		for i in puddles.size():
			var it2: Dictionary = puddles[i]
			var r2: float = it2.r
			mm2.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3(r2 * 1.4, 1, r2)), it2.pos + Vector3(0, 0.105, 0)))
		var water := StandardMaterial3D.new()
		water.albedo_color = Color(0.2, 0.24, 0.27, 0.85)
		water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		water.roughness = 0.04
		water.metallic = 0.6
		_mm(mm2, water, draw_distance * 0.5)
	# speed breakers: yellow-and-black striped humps with real collision
	if not breakers.is_empty():
		breaker_body = StaticBody3D.new()
		breaker_body.name = "SpeedBreakers"
		add_child(breaker_body)
		var mm3 := MultiMesh.new()
		mm3.transform_format = MultiMesh.TRANSFORM_3D
		mm3.mesh = Paint.cyl(1.0, 1.0, 1.0, 14)
		mm3.instance_count = breakers.size()
		for i in breakers.size():
			var b: Dictionary = breakers[i]
			var t: Vector3 = b.t
			var across := Vector3(t.z, 0, -t.x)
			# a cylinder lying across the road, sunk so 12 cm shows
			var radius := 1.0
			var cyl_basis := Basis(t, across, t.cross(across)).orthonormalized()
			var centre: Vector3 = b.pos + Vector3(0, 0.12 - radius, 0)
			var scaled := Basis(cyl_basis.x * radius, cyl_basis.y * float(b.r) * 2.0, cyl_basis.z * radius)
			mm3.set_instance_transform(i, Transform3D(scaled, centre))
			var cs := CollisionShape3D.new()
			var shape := CylinderShape3D.new()
			shape.radius = radius
			shape.height = float(b.r) * 2.0
			cs.shape = shape
			cs.transform = Transform3D(cyl_basis, centre)
			breaker_body.add_child(cs)
		var stripes := StandardMaterial3D.new()
		var img := Image.create(1, 8, false, Image.FORMAT_RGB8)
		for y in 8:
			img.set_pixel(0, y, Color("#f2c230") if y % 2 == 0 else Color("#1d1a24"))
		stripes.albedo_texture = ImageTexture.create_from_image(img)
		stripes.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		stripes.uv1_scale = Vector3(1, 3, 1)
		stripes.roughness = 0.8
		_mm(mm3, stripes, draw_distance * 0.6)


func _mm(mm: MultiMesh, mat: Material, range_end: float) -> void:
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = range_end
	add_child(mmi)
