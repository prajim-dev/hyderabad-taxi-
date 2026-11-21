class_name RamzanLights
extends Node3D
## Ramzan night bazaar dressing: strings of coloured bulbs zig-zagging across
## the streets of the Old City and Tolichowki, with glowing star lanterns
## (kandeels) hanging in the middle. Built once into two multimeshes (two draw
## calls), shown only on Ramzan nights. No collision: it all hangs well above
## the traffic.

const STRING_EVERY := 14.0     # metres between strings along a street
const BULBS := 9               # bulbs per string
const MAX_STRINGS := 1000
const PER_DISTRICT := 600
const KERB_H := 5.2            # height where a string is tied (first-floor balconies)
const SAG := 0.8

var bulbs: Node3D        # patches of MultiMeshInstance3D
var lanterns: Node3D
var bulb_count := 0
var strings := 0


func build(city: CityBuilder) -> void:
	var data: Dictionary = DataDB.ramzan
	var ids: Array = data.get("lights_districts", [])
	var cols: Array = []
	for c in data.get("light_colors", ["#ffd27a"]):
		cols.append(Color(String(c)))
	var bulb_xf := []
	var bulb_col := []
	var lamp_xf := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 1447    # the same strings every game
	var net := city.net
	var centres := {}
	for d in city.districts:
		if d.id in ids:
			centres[d.id] = d.center
	# streets nearest the heart of each district first (Charminar, Tolichowki
	# crossroads), so the busiest lanes are the brightest
	var edges := []
	for i in net.points.size():
		var did: String = net.district_of[i]
		if not centres.has(did) or net.points[i].y > 1.0:
			continue
		for j in net.neighbours(i):
			if j <= i or net.district_of[j] != did or net.points[j].y > 1.0:
				continue
			var mid := (net.points[i] + net.points[j]) * 0.5
			edges.append([mid.distance_to(centres[did]), i, j, did])
	edges.sort_custom(func(x, y): return x[0] < y[0])
	var per := {}
	for e in edges:
		if strings >= MAX_STRINGS:
			break
		var i: int = e[1]
		var j: int = e[2]
		var did: String = e[3]
		if int(per.get(did, 0)) >= PER_DISTRICT:
			continue
		var a := net.points[i]
		var b := net.points[j]
		var seg := Vector3(b.x - a.x, 0, b.z - a.z)
		var l := seg.length()
		if l < 6.0:
			continue
		var t := seg / l
		var left := Vector3(t.z, 0, -t.x)
		var half := maxf(net.widths[i], net.widths[j]) * 0.5 + 0.6
		var n := maxi(1, int(l / STRING_EVERY))
		for k in n:
			var f := (k + 0.5) / n
			var mid := a.lerp(b, f)
			mid.y = 0.0
			# a little zig-zag so the strings criss-cross like the real thing
			var skew := t * rng.randf_range(-3.0, 3.0)
			var p0 := mid + left * half - skew
			var p1 := mid - left * half + skew
			var c0 := rng.randi() % cols.size()
			for q in BULBS:
				var u := float(q) / (BULBS - 1)
				var p := p0.lerp(p1, u)
				p.y = KERB_H - SAG * 4.0 * u * (1.0 - u)
				bulb_xf.append(Transform3D(Basis(), p))
				bulb_col.append(cols[(c0 + q) % cols.size()])
			if strings % 3 == 0:
				var lp := p0.lerp(p1, 0.5)
				lp.y = KERB_H - SAG - 0.9
				lamp_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), lp))
			strings += 1
			per[did] = int(per.get(did, 0)) + 1
	bulb_count = bulb_xf.size()
	bulbs = _mm("RamzanBulbs", _bulb_mesh(), bulb_xf, bulb_col, 2.6)
	var lamp_cols := []
	for i in lamp_xf.size():
		lamp_cols.append(cols[i % cols.size()].lerp(Color.WHITE, 0.2))
	lanterns = _mm("RamzanLanterns", _star_mesh(), lamp_xf, lamp_cols, 1.8)
	visible = false


## Lights are split into 200 m patches, each fading out on its own beyond
## 380 m, so only the streets around the taxi are drawn.
func _mm(nm: String, mesh: Mesh, xfs: Array, cols: Array, energy: float) -> Node3D:
	var holder := Node3D.new()
	holder.name = nm
	add_child(holder)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1, 1, 1)
	var patches := {}
	for i in xfs.size():
		var o: Vector3 = xfs[i].origin
		var key := Vector2i(floori(o.x / 200.0), floori(o.z / 200.0))
		if not patches.has(key):
			patches[key] = []
		patches[key].append(i)
	for key in patches:
		var list: Array = patches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = list.size()
		for k in list.size():
			mm.set_instance_transform(k, xfs[list[k]])
			mm.set_instance_color(k, cols[list[k]] * clampf(energy * 0.45, 0.6, 1.0))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 380.0
		mi.visibility_range_end_margin = 40.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		holder.add_child(mi)
	return holder


## One bulb: a tiny low-poly ball (16 triangles).
static func _bulb_mesh() -> Mesh:
	var sp := SphereMesh.new()
	sp.radius = 0.14
	sp.height = 0.28
	sp.radial_segments = 4
	sp.rings = 2
	return sp


## A small eight-pointed star lantern (two turned flat boxes and a ball).
static func _star_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rot in [0.0, PI / 4.0]:
		var bx := BoxMesh.new()
		bx.size = Vector3(0.62, 0.62, 0.12)
		st.append_from(bx, 0, Transform3D(Basis(Vector3.FORWARD, rot), Vector3.ZERO))
	var sp := SphereMesh.new()
	sp.radius = 0.2
	sp.height = 0.4
	sp.radial_segments = 8
	sp.rings = 4
	st.append_from(sp, 0, Transform3D(Basis(), Vector3(0, -0.42, 0)))
	return st.commit()


## Show the lights on Ramzan nights (and a little before, from dusk).
func update(day: int, hour: float) -> void:
	var on := DataDB.is_ramzan(day, hour) and (hour >= 18.0 or hour < 5.0)
	if on != visible:
		visible = on
