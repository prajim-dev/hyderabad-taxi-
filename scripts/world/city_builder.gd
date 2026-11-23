class_name CityBuilder
extends Node3D
## Builds the whole condensed Hyderabad from data/city/hyderabad.json:
## ground, arterial roads (with the elevated PVNR Expressway and the ORR),
## a street lattice per district shaped by its style, buildings that line the
## streets, landmarks, lakes, trees, lamps, bazaar stalls and service pads.
## When data/city/osm/<district>.json exists, that district uses the real
## OpenStreetMap streets and building footprints instead of the lattice.

signal progress(step: String, fraction: float)

const STYLE := {
	"heritage": {"street": 9.0, "jitter": 0.2, "bw": [5.0, 10.0], "bd": [8.0, 14.0], "gap": [0.0, 1.2], "shader": 0, "ground": "#c9b48f", "trees": 0.05, "stalls": true, "bend": 0.0},
	"colonial": {"street": 11.0, "jitter": 0.1, "bw": [10.0, 18.0], "bd": [10.0, 16.0], "gap": [2.0, 5.0], "shader": 1, "ground": "#bfae8c", "trees": 0.3, "stalls": false, "bend": 0.0},
	"lakefront": {"street": 12.0, "jitter": 0.12, "bw": [10.0, 20.0], "bd": [10.0, 16.0], "gap": [3.0, 8.0], "shader": 1, "ground": "#b7b39a", "trees": 0.5, "stalls": false, "bend": 0.05},
	"hills": {"street": 10.0, "jitter": 0.22, "bw": [12.0, 20.0], "bd": [12.0, 18.0], "gap": [8.0, 18.0], "shader": 3, "ground": "#9fae7f", "trees": 0.9, "stalls": false, "bend": 0.18},
	"tech": {"street": 14.0, "jitter": 0.03, "bw": [18.0, 34.0], "bd": [16.0, 28.0], "gap": [6.0, 14.0], "shader": 2, "ground": "#9a9a96", "trees": 0.3, "stalls": false, "bend": 0.0},
	"campus": {"street": 14.0, "jitter": 0.08, "bw": [20.0, 40.0], "bd": [15.0, 30.0], "gap": [15.0, 30.0], "shader": 2, "ground": "#a8b090", "trees": 0.8, "stalls": false, "bend": 0.08},
	"market": {"street": 10.0, "jitter": 0.12, "bw": [7.0, 14.0], "bd": [9.0, 15.0], "gap": [0.5, 2.0], "shader": 1, "ground": "#bdb294", "trees": 0.15, "stalls": true, "bend": 0.03},
	"fort": {"street": 9.0, "jitter": 0.2, "bw": [5.0, 9.0], "bd": [6.0, 10.0], "gap": [2.0, 8.0], "shader": 4, "ground": "#b8a07a", "trees": 0.4, "stalls": true, "bend": 0.1},
}

## Landmark positions as offsets from their district centre (unscaled map units).
const LANDMARK_OFFSET := {
	"charminar": [0, 0], "mecca_masjid": [-47, 65], "gulzar_houz": [20, -102], "laad_bazaar": [-77, -49],
	"hussain_sagar": [0, 0], "buddha_statue": [0, 0], "birla_mandir": [-120, -60], "necklace_road": [0, 0],
	"clock_tower": [40, 30], "railway_station": [-30, -60], "paradise_junction": [90, 70],
	"kbr_park": [0, -90], "checkpost": [0, 0], "durgam_cheruvu": [0, 110], "cable_bridge": [0, 110],
	"cyber_towers": [80, -40], "mindspace": [-120, 20], "stadium": [60, -90], "fd_towers": [60, -60],
	"golconda_fort": [0, 140], "qutb_shahi_tombs": [-60, 60],
	"ameerpet_metro": [40, 30], "kphb_metro": [-40, 30], "begumpet_airport": [0, -70], "abids_gpo": [-50, -40],
	"koti_residency": [60, 50], "dsnr_bus_station": [50, -50], "rgia_terminal": [0, 90],
	"uppal_stadium": [-60, 70], "lbnagar_metro": [60, -20], "rythu_bazaar": [-60, -50],
	"falaknuma_palace": [0, 70], "osmania_arts": [40, -70], "botanical_garden": [20, 100], "mir_alam_tank": [-70, 70],
}
## Footpaths and kerbs per district style: [paving, kerb paint, striped kerb, footpath width].
## Old City kerbs wear the black-and-yellow bands, cantonment ones black-and-white.
const FOOTPATH := {
	"heritage": ["#b9a68a", "#f2c230", true, 1.7],
	"fort": ["#b49a78", "#f2c230", true, 1.7],
	"colonial": ["#b8b1a4", "#f1eee6", true, 1.9],
	"market": ["#b7ad9d", "#f2c230", true, 1.9],
	"lakefront": ["#c4b9a6", "#f1eee6", true, 1.9],
	"hills": ["#b3ad9c", "#d8d4c8", false, 1.8],
	"tech": ["#a9a8a6", "#c8c6c0", false, 1.9],
	"campus": ["#b0ab9c", "#c8c6c0", false, 1.9],
	"arterial": ["#b5ada0", "#f2c230", true, 2.2],
}
const KERB_H := 0.14
const WALK_H := 0.1
const ROUNDABOUTS := {"charminar": [32.0, 14.0], "checkpost": [24.0, 12.0], "gulzar_houz": [14.0, 10.0]}

var city := {}
var S := 2.0
var net := RoadNet.new()
var districts := []       # [{id, name, center: Vector3, radius, style, data}]
var services := []        # [{type, name, district, pos: Vector3, facing: Vector3, food}]
var lakes := []           # [{center: Vector3, radius}]
var landmarks := {}       # id -> Vector3
var arterials := []       # [{id, name, pts: PackedVector3Array, width, elevated}]
var draw_distance := 300.0
var hazards: RoadHazards
var prop_spots := []      # [kind, Basis, Vector3] knockable roadside clutter (StreetProps)

var _blockers := {}       # spatial hash for "can a building go here?"
const BCELL := 64.0
const STEP_MS := 40      # a stepped build yields a frame after about this much work
var _road_mat: ShaderMaterial
var _street_mat: ShaderMaterial
var _building_mat: ShaderMaterial
var _kerb_mat: ShaderMaterial
var _street_segs := {}    # spatial hash of street and driveway segments, for kerb gaps
var _art_segs := {}       # spatial hash of arterial segments
var _paths := []          # [{pts, w, style, art}] roads that get kerbs
var _road_grid := {}   # every finished road edge, for keeping buildings off them
var rng := RandomNumberGenerator.new()
var facade_parts := 0     # windows, shutters, awnings and the like drawn on street fronts


## Builds the whole city. With `stepped` the work is spread over frames, one
## step per frame, so the loading screen can show each step; without it the
## build runs straight through (tests, tools).
func build(city_data: Dictionary, quality_draw_distance := 300.0, stepped := false) -> void:
	city = city_data
	S = float(city.get("scale", 2.0))
	draw_distance = quality_draw_distance
	rng.seed = 1591   # Charminar was built in 1591
	_road_mat = ShaderMaterial.new()
	_road_mat.shader = load("res://shaders/road.gdshader")
	_street_mat = ShaderMaterial.new()
	_street_mat.shader = _road_mat.shader
	_street_mat.set_shader_parameter("lanes", 1)
	_street_mat.set_shader_parameter("asphalt", Color(0.38, 0.37, 0.36))
	_building_mat = ShaderMaterial.new()
	_building_mat.shader = load("res://shaders/building.gdshader")
	_kerb_mat = ShaderMaterial.new()
	_kerb_mat.shader = load("res://shaders/kerb.gdshader")

	for d in city.districts:
		var c := Vector3(float(d.center[0]) * S, 0, float(d.center[1]) * S)
		districts.append({"id": d.id, "name": d.name, "center": c, "radius": float(d.radius) * S, "style": d.style, "data": d})
		for lm in d.get("landmarks", []):
			var off: Array = LANDMARK_OFFSET.get(lm, [0, 0])
			landmarks[lm] = c + Vector3(float(off[0]) * S, 0, float(off[1]) * S)
	for lid in Landmarks.LAKES:
		if landmarks.has(lid):
			lakes.append({"id": lid, "center": landmarks[lid], "radius": float(Landmarks.LAKES[lid]) * S})

	progress.emit("Laying the ground", 0.05)
	if stepped:
		await get_tree().process_frame
	_build_ground()
	progress.emit("Building the arterial roads", 0.15)
	if stepped:
		await get_tree().process_frame
	_build_arterials()
	_build_roundabouts()
	progress.emit("Laying the streets", 0.3)
	if stepped:
		await get_tree().process_frame
	var lattices := {}
	var ts := Time.get_ticks_msec()
	for d in districts:
		lattices[d.id] = _build_streets(d)
		if stepped and Time.get_ticks_msec() - ts > STEP_MS:
			await get_tree().process_frame
			ts = Time.get_ticks_msec()
	if stepped:
		await get_tree().process_frame
	net.weld(14.0)
	if stepped:
		await get_tree().process_frame
	_connect_arterials_to_streets()
	progress.emit("Opening the shops and services", 0.45)
	if stepped:
		await get_tree().process_frame
	_place_services()
	progress.emit("Paving the footpaths", 0.5)
	if stepped:
		await get_tree().process_frame
	await _build_footpaths(stepped)
	progress.emit("Raising the buildings", 0.55)
	if stepped:
		await get_tree().process_frame
	var i := 0
	for d in districts:
		_build_buildings(d, lattices[d.id])
		i += 1
		progress.emit("Raising %s" % d.name, 0.55 + 0.3 * i / districts.size())
		if stepped:
			await get_tree().process_frame
	progress.emit("Building the landmarks", 0.88)
	if stepped:
		await get_tree().process_frame
	_build_landmarks()
	_build_lakes()
	_build_lamps()
	if stepped:
		await get_tree().process_frame
	await _build_outskirts(stepped)
	progress.emit("Digging the potholes", 0.95)
	if stepped:
		await get_tree().process_frame
	hazards = RoadHazards.new()
	hazards.name = "RoadHazards"
	add_child(hazards)
	hazards.build(self)
	if stepped:
		await get_tree().process_frame
	_tidy_prop_spots()
	progress.emit("Ready", 1.0)


# ------------------------------------------------------------------ queries

func district_at(p: Vector3) -> Dictionary:
	var best := {}
	var bd := 1.8
	for d in districts:
		var r: float = Vector2(p.x - d.center.x, p.z - d.center.z).length() / d.radius
		if r < bd:
			bd = r
			best = d
	return best


## Speed limit (km/h) at a position, from the nearest road.
func speed_limit_at(p: Vector3) -> int:
	var id := net.nearest(p, 60.0)
	return net.limits[id] if id >= 0 else 50


func in_lake(p: Vector3) -> bool:
	for l in lakes:
		if Vector2(p.x - l.center.x, p.z - l.center.z).length() < l.radius - 4.0:
			return true
	return false


func services_of(type: String) -> Array:
	return services.filter(func(s): return s.type == type)


func nearest_service(type: String, p: Vector3) -> Dictionary:
	var best := {}
	var bd := INF
	for s in services_of(type):
		var d: float = s.pos.distance_to(p)
		if d < bd:
			bd = d
			best = s
	return best


# ------------------------------------------------------------------ blockers

func _bkey(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / BCELL), floori(z / BCELL))


func _add_blocker(kind: String, a: Vector3, b: Vector3, r: float) -> void:
	var item := {"k": kind, "a": a, "b": b, "r": r}
	var minx := minf(a.x, b.x) - r
	var maxx := maxf(a.x, b.x) + r
	var minz := minf(a.z, b.z) - r
	var maxz := maxf(a.z, b.z) + r
	for x in range(floori(minx / BCELL), floori(maxx / BCELL) + 1):
		for z in range(floori(minz / BCELL), floori(maxz / BCELL) + 1):
			var key := Vector2i(x, z)
			if not _blockers.has(key):
				_blockers[key] = []
			_blockers[key].append(item)


func _blocked(p: Vector3, r: float) -> bool:
	var key := _bkey(p.x, p.z)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var k := Vector2i(key.x + dx, key.y + dz)
			if not _blockers.has(k):
				continue
			for it in _blockers[k]:
				var d: float = _dist_seg_xz(p, it.a, it.b)
				if d < float(it.r) + r:
					return true
	return false


## True when p (with radius r) is on a stop's pad or the driveway out of it,
## where nothing solid may stand.
func _at_stop(p: Vector3, r: float) -> bool:
	var key := _bkey(p.x, p.z)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var k := Vector2i(key.x + dx, key.y + dz)
			if not _blockers.has(k):
				continue
			for it in _blockers[k]:
				if (it.k == "driveway" or it.k == "service") and _dist_seg_xz(p, it.a, it.b) < float(it.r) + r:
					return true
	return false


static func _dist_seg_xz(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ap := Vector2(p.x - a.x, p.z - a.z)
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var l2 := ab.length_squared()
	var t := 0.0 if l2 < 0.0001 else clampf(ap.dot(ab) / l2, 0.0, 1.0)
	return (ap - ab * t).length()


# ------------------------------------------------------------------ ground

func _build_ground() -> void:
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	ground.add_child(cs)
	add_child(ground)
	var pm := PlaneMesh.new()
	pm.size = Vector2(9000, 9000)
	var outer := Paint.part(self, pm, _ground_mat(Color("#9d9471"), 0.85), Vector3(-800, 0, 0))
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for d in districts:
		var st: Dictionary = STYLE.get(d.style, STYLE.colonial)
		var disc := _disc_mesh(d.radius * 1.05, 40)
		var mi := Paint.part(self, disc, _ground_mat(Color(st.ground), clampf(float(st.trees), 0.15, 0.8)), d.center + Vector3(0, 0.012, 0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _ground_mat(base: Color, scrub: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/ground.gdshader")
	m.set_shader_parameter("base", base)
	m.set_shader_parameter("scrub", scrub)
	return m


func _disc_mesh(r: float, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		for v in [Vector2.ZERO, Vector2(cos(a1), sin(a1)), Vector2(cos(a0), sin(a0))]:
			st.set_uv(v * 0.5 + Vector2(0.5, 0.5))
			st.add_vertex(Vector3(v.x * r, 0, v.y * r))
	return st.commit()


# ------------------------------------------------------------------ roads

static func smooth(pts: PackedVector3Array, step: float, closed := false) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := pts.size()
	if n < 2:
		return pts
	var segs := n if closed else n - 1
	for i in segs:
		var p0 := pts[(i - 1 + n) % n] if (closed or i > 0) else pts[i]
		var p1 := pts[i]
		var p2 := pts[(i + 1) % n]
		var p3 := pts[(i + 2) % n] if (closed or i + 2 < n) else p2
		var count := maxi(1, int(p1.distance_to(p2) / step))
		for k in count:
			var t := float(k) / count
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	if not closed:
		out.append(pts[n - 1])
	return out


## Adds a flat road ribbon to a SurfaceTool. UV.x across, UV.y in metres along.
static func ribbon(st: SurfaceTool, pts: PackedVector3Array, width: float, y_off := 0.05, closed := false) -> void:
	var n := pts.size()
	if n < 2:
		return
	var along := 0.0
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var prev_v := 0.0
	# vertex colour red fades the paint out near open ends, so where two
	# roads overlap at a junction both surfaces look the same (no flicker)
	var total := 0.0
	for i in n - 1:
		total += pts[i].distance_to(pts[i + 1])
	var fade_len := maxf(width * 0.7, 3.0)
	for i in n + (1 if closed else 0):
		var p := pts[i % n]
		var a := pts[(i - 1 + n) % n] if (closed or i > 0) else p
		var b := pts[(i + 1) % n] if (closed or i < n - 1) else p
		var t := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var left := Vector3(t.z, 0, -t.x) * width * 0.5
		var l := p + left + Vector3(0, y_off, 0)
		var r := p - left + Vector3(0, y_off, 0)
		if i > 0:
			along += pts[i % n].distance_to(pts[(i - 1) % n])
			st.set_normal(Vector3.UP)
			for v in [[prev_l, 0.0, prev_v], [r, 1.0, along], [prev_r, 1.0, prev_v], [prev_l, 0.0, prev_v], [l, 0.0, along], [r, 1.0, along]]:
				var vv: float = v[2]
				var fade := 1.0 if closed else clampf(minf(vv, total - vv) / fade_len, 0.0, 1.0)
				st.set_color(Color(fade, 1, 1, 1))
				st.set_uv(Vector2(v[1], vv))
				st.add_vertex(v[0])
		prev_l = l
		prev_r = r
		prev_v = along


static func wall(st: SurfaceTool, pts: PackedVector3Array, offset: float, height: float) -> void:
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var t := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var side := Vector3(t.z, 0, -t.x) * offset
		var a0 := a + side
		var b0 := b + side
		var up := Vector3(0, height, 0)
		st.set_normal(side.normalized())
		for v in [a0, b0, b0 + up, a0, b0 + up, a0 + up]:
			st.set_uv(Vector2(0, 0))
			st.add_vertex(v)


func _build_arterials() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in city.roads:
		var raw := PackedVector3Array()
		for p in r.points:
			raw.append(Vector3(float(p[0]) * S, 0, float(p[1]) * S))
		var closed: bool = r.get("loop", false)
		var whole := smooth(raw, 14.0, closed)
		var width := float(r.width)
		var elevated := float(r.get("elevated", 0.0))
		var runs := [whole] if elevated > 0.0 else _outside_roundabouts(whole, closed)
		if runs.size() != 1 or runs[0].size() != whole.size():
			closed = false
		for pts in runs:
			_arterial_run(r, pts, width, elevated, closed, st)
	var mi := MeshInstance3D.new()
	mi.name = "Arterials"
	mi.mesh = st.commit()
	mi.material_override = _road_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Pieces of an arterial that lie outside every roundabout island; the ring
## road joins them up, so traffic goes round, not through the middle.
func _outside_roundabouts(pts: PackedVector3Array, closed: bool) -> Array:
	var isles := []
	for lm in ROUNDABOUTS:
		if landmarks.has(lm):
			isles.append([landmarks[lm], float(ROUNDABOUTS[lm][0]) - float(ROUNDABOUTS[lm][1]) * 0.5 + 1.0])
	if isles.is_empty():
		return [pts]
	var runs := []
	var cur := PackedVector3Array()
	var src := pts.duplicate()
	if closed:
		src.append(pts[0])
	for p in src:
		var inside := false
		for isle in isles:
			if Vector2(p.x - isle[0].x, p.z - isle[0].z).length() < float(isle[1]) + 6.0:
				inside = true
		if inside:
			if cur.size() >= 2:
				runs.append(cur)
			cur = PackedVector3Array()
		else:
			cur.append(p)
	if cur.size() >= 2:
		runs.append(cur)
	if runs.size() == 1 and runs[0].size() == src.size():
		return [pts]
	return runs


func _arterial_run(r: Dictionary, pts: PackedVector3Array, width: float, elevated: float, closed: bool, st: SurfaceTool) -> void:
	if true:
		if elevated > 0.0:
			_build_elevated(pts, width, elevated)
		else:
			ribbon(st, pts, width, 0.07, closed)
			for i in pts.size() - (0 if closed else 1):
				_add_blocker("road", pts[i], pts[(i + 1) % pts.size()], width * 0.5 + 2.5)
				_hash_seg(_art_segs, pts[i], pts[(i + 1) % pts.size()], width, arterials.size())
			var kp := pts.duplicate()
			if closed:
				kp.append(pts[0])
			_paths.append({"pts": kp, "w": width, "style": "arterial", "art": arterials.size(), "d": ""})
		var final := pts
		if elevated > 0.0:
			final = _elevate(pts, elevated)
		arterials.append({"id": r.id, "name": r.name, "pts": final, "width": width, "elevated": elevated})
		var ids := net.add_polyline(RoadNet.resample(final, 25.0), width, "", closed)
		var lim := 80 if (elevated > 0.0 or r.id.begins_with("orr")) else 60
		for id in ids:
			net.widths[id] = width
			net.limits[id] = lim


func _elevate(pts: PackedVector3Array, h: float) -> PackedVector3Array:
	var total := RoadNet.path_length(pts)
	var ramp := minf(160.0, total * 0.3)
	var out := PackedVector3Array()
	var s := 0.0
	for i in pts.size():
		if i > 0:
			s += pts[i].distance_to(pts[i - 1])
		var y := h * smoothstep(0.0, ramp, s) * smoothstep(0.0, ramp, total - s)
		out.append(Vector3(pts[i].x, y, pts[i].z))
	return out


func _build_elevated(flat: PackedVector3Array, width: float, h: float) -> void:
	var pts := _elevate(flat, h)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	ribbon(st, pts, width, 0.07)
	var deck := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Elevated"
	mi.mesh = deck
	mi.material_override = _road_mat
	add_child(mi)
	var w := SurfaceTool.new()
	w.begin(Mesh.PRIMITIVE_TRIANGLES)
	wall(w, pts, width * 0.5, 1.1)
	wall(w, pts, -width * 0.5, 1.1)
	var walls := w.commit()
	Paint.part(self, walls, Paint.world(Color("#cfc8bb"), 0.9), Vector3.ZERO)
	# collision: deck plus barriers
	var body := StaticBody3D.new()
	body.name = "ElevatedCollision"
	for m in [deck, walls]:
		var cs := CollisionShape3D.new()
		var shape: ConcavePolygonShape3D = m.create_trimesh_shape()
		shape.backface_collision = true
		cs.shape = shape
		body.add_child(cs)
	add_child(body)
	# deck underside and pillars
	var pillar := Paint.box(Vector3(2.2, 1, 2.2))
	var concrete := Paint.world(Color("#bdb6a8"), 0.95)
	var s := 0.0
	var next := 20.0
	for i in pts.size() - 1:
		s += pts[i].distance_to(pts[i + 1])
		if s >= next and pts[i].y > 3.0:
			next += 30.0
			var p := pts[i]
			var col := Paint.part(self, pillar, concrete, Vector3(p.x, p.y * 0.5, p.z), Vector3.ZERO, Vector3(1, p.y, 1))
			col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var b := StaticBody3D.new()
			var cs2 := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(2.2, p.y, 2.2)
			cs2.shape = bs
			b.position = Vector3(p.x, p.y * 0.5, p.z)
			b.add_child(cs2)
			add_child(b)


func _build_roundabouts() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for lm in ROUNDABOUTS:
		if not landmarks.has(lm):
			continue
		var c: Vector3 = landmarks[lm]
		var r: float = ROUNDABOUTS[lm][0]
		var w: float = ROUNDABOUTS[lm][1]
		var ring := PackedVector3Array()
		for i in 32:
			var a := TAU * i / 32.0
			ring.append(c + Vector3(cos(a) * r, 0, sin(a) * r))
		ribbon(st, ring, w, 0.085, true)
		for i in ring.size():
			_hash_seg(_art_segs, ring[i], ring[(i + 1) % ring.size()], w, 900)
		var ids := net.add_polyline(ring, w, "", true)
		# join the ring to nearby arterial points
		for id in ids:
			for other in net.near_ids(net.points[id], 40.0):
				if not ids.has(other):
					net.connect_points(id, other)
	var mi := MeshInstance3D.new()
	mi.name = "Roundabouts"
	mi.mesh = st.commit()
	mi.material_override = _street_mat
	add_child(mi)


func _osm_path(id: String) -> String:
	return "res://data/city/osm/%s.json" % id


## Builds the street lattice of a district and returns its edges for building placement.
func _build_streets(d: Dictionary) -> Array:
	var style: Dictionary = STYLE.get(d.style, STYLE.colonial)
	var width: float = style.street
	var edges := []   # straight pieces that buildings line up along
	var roads := []   # whole streets, laid as one ribbon each so bends have no gaps
	if FileAccess.file_exists(_osm_path(d.id)):
		# real streets from OpenStreetMap (tools/osm_to_city.py), in world metres
		var osm = JSON.parse_string(FileAccess.get_file_as_string(_osm_path(d.id)))
		if osm is Dictionary and osm.has("roads"):
			for road in osm.roads:
				var pts := PackedVector3Array()
				for p in road.pts:
					pts.append(Vector3(float(p[0]), 0, float(p[1])))
				if pts.size() < 2:
					continue
				var w := float(road.get("w", width))
				roads.append({"pts": pts, "w": w})
				for i in pts.size() - 1:
					edges.append({"a": pts[i], "b": pts[i + 1], "w": w, "pts": PackedVector3Array([pts[i], pts[i + 1]])})
			d["osm"] = osm
	if edges.is_empty():
		edges = _lattice(d, style)
		roads = edges
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lim := 30 if d.style in ["heritage", "fort"] else 40
	for e in roads:
		ribbon(st, e.pts, e.w, 0.04)
		var own := 1000 + _paths.size()
		for k in e.pts.size() - 1:
			_hash_seg(_street_segs, e.pts[k], e.pts[k + 1], e.w, own)
		_paths.append({"pts": e.pts, "w": e.w, "style": d.style, "art": own, "d": d.id})
		var ids := net.add_polyline(e.pts, e.w, d.id)
		e["ids"] = ids
		for id in ids:
			net.limits[id] = lim
	var mi := MeshInstance3D.new()
	mi.name = "Streets_" + d.id
	mi.mesh = st.commit()
	mi.material_override = _street_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = draw_distance + d.radius * 1.2
	add_child(mi)
	return edges


func _lattice(d: Dictionary, style: Dictionary) -> Array:
	var g: float = float(d.data.grid) * S
	var R: float = d.radius
	var n := int(R / g) + 1
	var nodes := {}
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			var p: Vector3 = d.center + Vector3(i * g, 0, j * g)
			p += Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * g * float(style.jitter)
			if Vector2(p.x - d.center.x, p.z - d.center.z).length() > R * 0.96:
				continue
			if in_lake(p) or _near_landmark(p, 0.85):
				continue
			nodes[Vector2i(i, j)] = p
	var edges := []
	for key in nodes:
		for nb in [Vector2i(key.x + 1, key.y), Vector2i(key.x, key.y + 1)]:
			if not nodes.has(nb):
				continue
			var a: Vector3 = nodes[key]
			var b: Vector3 = nodes[nb]
			var mid := (a + b) * 0.5
			if in_lake(mid) or _near_landmark(mid, 0.7):
				continue
			var pts := PackedVector3Array([a])
			var bend: float = style.bend
			if bend > 0.0:
				var t := (b - a).normalized()
				var side := Vector3(t.z, 0, -t.x)
				var off := side * g * bend * (1.0 if rng.randf() < 0.5 else -1.0)
				pts = smooth(PackedVector3Array([a, mid + off, b]), 6.0)
			else:
				pts.append(b)
			edges.append({"a": a, "b": b, "w": float(style.street), "pts": pts})
	return edges


func _near_landmark(p: Vector3, factor: float) -> bool:
	for lm in landmarks:
		var fp: float = Landmarks.FOOTPRINT.get(lm, 0.0)
		if fp > 0.0 and Vector2(p.x - landmarks[lm].x, p.z - landmarks[lm].z).length() < fp * factor:
			return true
	return false


func _connect_arterials_to_streets() -> void:
	for a in arterials:
		if float(a.elevated) > 0.0:
			# only the ramp ends touch the ground
			var first := net.nearest(a.pts[0], 30.0)
			var last := net.nearest(a.pts[a.pts.size() - 1], 30.0)
			for id in [first, last]:
				if id >= 0:
					for other in net.near_ids(net.points[id], 45.0):
						if absf(net.points[other].y - net.points[id].y) < 2.0:
							net.connect_points(id, other)
			continue
	for id in net.points.size():
		if net.district_of[id] == "":
			continue
		var p := net.points[id]
		for other in net.near_ids(p, 28.0):
			if net.district_of[other] == "" and net.points[other].y < 1.0:
				net.connect_points(id, other)


# ------------------------------------------------------------------ footpaths and kerbs

const SEG_CELL := 32.0

func _hash_seg(h: Dictionary, a: Vector3, b: Vector3, w: float, owner: int) -> void:
	var item := [a, b, w * 0.5, owner]
	var r := w * 0.5 + 16.0
	for x in range(floori((minf(a.x, b.x) - r) / SEG_CELL), floori((maxf(a.x, b.x) + r) / SEG_CELL) + 1):
		for z in range(floori((minf(a.z, b.z) - r) / SEG_CELL), floori((maxf(a.z, b.z) + r) / SEG_CELL) + 1):
			var key := Vector2i(x, z)
			if not h.has(key):
				h[key] = []
			h[key].append(item)


## True where another road (or a driveway) meets this one, so the kerb opens.
func _kerb_gap(q: Vector3, owner: int, margin: float) -> bool:
	var key := Vector2i(floori(q.x / SEG_CELL), floori(q.z / SEG_CELL))
	for h in [_art_segs, _street_segs]:
		for it in h.get(key, []):
			if int(it[3]) == owner:
				continue
			if _dist_seg_xz(q, it[0], it[1]) < float(it[2]) + margin:
				return true
	return false


## Raised kerbs and paved footpaths on both sides of every street and
## ground-level arterial, opening wherever another road or a driveway joins.
## They make the drivable road stand out from the land around it. Visual only:
## a taxi can still hop the kerb, as taxis do.
func _build_footpaths(stepped := false) -> void:
	var groups := {}   # district id -> MeshBuf
	var t0 := Time.get_ticks_msec()
	for path in _paths:
		var did: String = path.d
		if not groups.has(did):
			groups[did] = MeshBuf.new()
		_footpath(groups[did], path)
		# spread the work so the loading screen never freezes
		if stepped and Time.get_ticks_msec() - t0 > STEP_MS:
			await get_tree().process_frame
			t0 = Time.get_ticks_msec()
	for did in groups:
		var mi := MeshInstance3D.new()
		mi.name = "Footpaths_" + (did if did != "" else "arterials")
		mi.mesh = groups[did].commit()
		mi.material_override = _kerb_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if did != "":
			var d := _district_by_id(did)
			mi.visibility_range_end = draw_distance * 0.8 + float(d.radius)
		add_child(mi)


## Triangles gathered straight into packed arrays: several times faster than
## a SurfaceTool for the hundreds of thousands of footpath vertices.
class MeshBuf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()

	func commit() -> ArrayMesh:
		var am := ArrayMesh.new()
		if v.is_empty():
			return am
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = u
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return am


func _footpath(st: MeshBuf, path: Dictionary) -> void:
	var fp: Array = FOOTPATH.get(path.style, FOOTPATH.colonial)
	var pts := RoadNet.resample(path.pts, 3.0)
	var n := pts.size()
	if n < 2:
		return
	var half: float = float(path.w) * 0.5
	var walk: float = fp[3]
	var pave := Color(fp[0])
	pave.a = 0.0
	var kerb := Color(fp[1])
	kerb.a = 1.0 if fp[2] else 0.5
	var lefts := []
	var along := [0.0]
	for i in n:
		var a := pts[maxi(i - 1, 0)]
		var b := pts[mini(i + 1, n - 1)]
		var t := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		lefts.append(Vector3(t.z, 0, -t.x))
		if i > 0:
			along.append(along[i - 1] + pts[i].distance_to(pts[i - 1]))
	for side: float in [-1.0, 1.0]:
		var run := []
		for i in n + 1:
			var open := true
			if i < n:
				var q: Vector3 = pts[i] + lefts[i] * side * (half + 0.5)
				open = _kerb_gap(q, int(path.art), walk + 1.0)
			if not open:
				run.append(i)
				continue
			if run.size() >= 2:
				# kerb stone: face towards the road, then the top
				_strip(st, pts, lefts, along, run, side, half, half, 0.02, KERB_H, kerb, -side)
				_strip(st, pts, lefts, along, run, side, half, half + 0.22, KERB_H, KERB_H, kerb, 0.0)
				_strip(st, pts, lefts, along, run, side, half + 0.22, half + walk, WALK_H, WALK_H, pave, 0.0)
				_strip(st, pts, lefts, along, run, side, half + walk, half + walk, 0.0, WALK_H, pave, side)
			run = []


## One strip along a run of samples, from lateral offset o0 at height y0 to
## o1 at y1. face = 0 for a flat top, otherwise the side the face looks to.
static func _strip(st: MeshBuf, pts: PackedVector3Array, lefts: Array, along: Array, run: Array, side: float, o0: float, o1: float, y0: float, y1: float, col: Color, face: float) -> void:
	var dy0 := Vector3(0, y0, 0)
	var dy1 := Vector3(0, y1, 0)
	for k in run.size() - 1:
		var i0: int = run[k]
		var i1: int = run[k + 1]
		var l0: Vector3 = lefts[i0] * side
		var l1: Vector3 = lefts[i1] * side
		var a0 := pts[i0] + l0 * o0 + dy0
		var b0 := pts[i0] + l0 * o1 + dy1
		var a1 := pts[i1] + l1 * o0 + dy0
		var b1 := pts[i1] + l1 * o1 + dy1
		var nrm := Vector3.UP if face == 0.0 else (l0 * face / side).normalized()
		var v0: float = along[i0]
		var v1: float = along[i1]
		st.v.append_array(PackedVector3Array([a0, b0, b1, a0, b1, a1]))
		st.n.append_array(PackedVector3Array([nrm, nrm, nrm, nrm, nrm, nrm]))
		st.c.append_array(PackedColorArray([col, col, col, col, col, col]))
		st.u.append_array(PackedVector2Array([Vector2(0, v0), Vector2(0, v0), Vector2(0, v1), Vector2(0, v0), Vector2(0, v1), Vector2(0, v1)]))


# ------------------------------------------------------------------ services

func _place_services() -> void:
	var drive := SurfaceTool.new()
	drive.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in city.services:
		var d := _district_by_id(s.district)
		if d.is_empty():
			continue
		var raw: Vector3 = d.center + Vector3(float(s.offset[0]) * S, 0, float(s.offset[1]) * S)
		var id := net.nearest(raw, 300.0)
		var pos := raw
		var facing := Vector3.FORWARD
		var on_road := raw
		if id >= 0:
			var pick := _pad_spot(id, raw)
			id = pick[0]
			var p := net.points[id]
			var t: Vector3 = pick[1]
			var left: Vector3 = Vector3(t.z, 0, -t.x) * float(pick[2])
			# Hyderabad drives on the left: pads sit on the left kerb (the
			# other kerb only when a landmark fills the left one)
			pos = p + left * (net.widths[id] * 0.5 + 7.0)
			pos.y = 0
			facing = t
			# the left-hand lane beside the pad, where the taxi starts its day
			on_road = p + left * net.widths[id] * 0.25
			on_road.y = 0
			# a paved driveway from the road onto the pad, with a gap in the kerb
			var dw := PackedVector3Array([p + left * net.widths[id] * 0.4, pos])
			ribbon(drive, dw, 9.0, 0.055)
			_hash_seg(_street_segs, dw[0], dw[1], 9.0, 5000 + services.size())
			# keep the way in and out of the stop clear of street furniture,
			# stalls and poles, both straight out and at an angle
			_add_blocker("driveway", p, pos, 9.0)
		var entry := {"type": s.type, "name": s.name, "district": s.district, "pos": pos, "facing": facing, "road": on_road, "food": s.get("food", "")}
		services.append(entry)
		_add_blocker("service", pos, pos, 21.0)
	var mi := MeshInstance3D.new()
	mi.name = "Driveways"
	mi.mesh = drive.commit()
	mi.material_override = _street_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Where a stop's pad goes: the road point nearest the asked-for spot, on its
## left kerb, unless the pad or its driveway would run into a landmark. Then
## the next nearest road points are tried, left kerb first, so no stop is
## ever boxed in by a palace wall. Returns [point id, road direction, side].
func _pad_spot(first: int, raw: Vector3) -> Array:
	var ids: Array = [first]
	var near: Array = net.near_ids(raw, 90.0)
	near.sort_custom(func(a, b): return net.points[a].distance_squared_to(raw) < net.points[b].distance_squared_to(raw))
	for n in near:
		if n != first and net.points[n].y < 1.0:
			ids.append(n)
	for side: float in [1.0, -1.0]:
		for id: int in ids:
			var p := net.points[id]
			var nbs := net.neighbours(id)
			var t := Vector3.FORWARD
			if nbs.size() > 0:
				t = net.points[nbs[0]] - p
				t.y = 0
				t = t.normalized()
			var left := Vector3(t.z, 0, -t.x) * side
			var pad := p + left * (net.widths[id] * 0.5 + 7.0)
			if not _landmark_hits(pad, 13.0) and not _landmark_hits(p + left * net.widths[id] * 0.5, 6.0):
				return [id, t, side]
	var t0 := Vector3.FORWARD
	var nb0 := net.neighbours(first)
	if nb0.size() > 0:
		t0 = net.points[nb0[0]] - net.points[first]
		t0.y = 0
		t0 = t0.normalized()
	return [first, t0, 1.0]


## True when a circle of radius r at p reaches into a landmark's footprint.
func _landmark_hits(p: Vector3, r: float) -> bool:
	for lm in landmarks:
		var fp: float = Landmarks.FOOTPRINT.get(lm, 0.0)
		if fp > 0.0 and Vector2(p.x - landmarks[lm].x, p.z - landmarks[lm].z).length() < fp * 0.85 + r:
			return true
	return false


func _district_by_id(id: String) -> Dictionary:
	for d in districts:
		if d.id == id:
			return d
	return {}


# ------------------------------------------------------------------ buildings

func _build_buildings(d: Dictionary, edges: Array) -> void:
	var style: Dictionary = STYLE.get(d.style, STYLE.colonial)
	var palette: Array = d.data.get("palette", ["#e0d6c4"])
	var hr: Array = d.data.get("heights", [6, 15])
	var list := []   # [Transform3D, Color, size]
	var trees := []
	var stalls := []
	if d.has("osm") and d.osm.has("buildings"):
		for b in d.osm.buildings:
			var size := Vector3(float(b.size[0]), float(b.get("h", rng.randf_range(hr[0], hr[1]))), float(b.size[1]))
			var pos := Vector3(float(b.c[0]), size.y * 0.5, float(b.c[1]))
			if _blocked(pos, minf(size.x, size.z) * 0.4):
				continue
			var basis := Basis(Vector3.UP, float(b.get("rot", 0.0)))
			list.append([Transform3D(basis.scaled_local(size), pos), Color(palette[rng.randi() % palette.size()]), size, basis])
	else:
		for e in edges:
			_line_street(e, d, style, palette, hr, list, trees, stalls)
	# nothing may stand on a carriageway: drop anything that overlaps any
	# road in the finished network (cross streets, connectors, other
	# districts' roads and arterials included)
	if _road_grid.is_empty():
		_index_roads()
	list = list.filter(func(it): return not _box_on_road(it[0].origin, it[3], it[2], 1.2))
	for it in list:
		_hash_building(it[0].origin, it[3], it[2])
	trees = trees.filter(func(p): return not _box_on_road(p, Basis(), Vector3(0.6, 1, 0.6), 0.4))
	stalls = stalls.filter(func(st): return not _box_on_road(st[0], st[1], Vector3(1.0, 1, 2.6), 0.2))
	for st in stalls:
		_hash_building(st[0], st[1], Vector3(1.0, 1, 2.6))
	for tp in trees:
		_hash_building(tp, Basis(), Vector3(0.6, 1, 0.6))
	if list.is_empty():
		_build_trees(trees, d)
		return
	# MultiMesh of unit boxes, painted by the building shader
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = Paint.box(Vector3.ONE)
	mm.instance_count = list.size()
	var body := StaticBody3D.new()
	body.name = "Buildings_" + d.id
	for i in list.size():
		var item: Array = list[i]
		mm.set_instance_transform(i, item[0])
		var c: Color = item[1]
		mm.set_instance_color(i, c.darkened(rng.randf_range(0.0, 0.12)))
		mm.set_instance_custom_data(i, Color(float(style.shader), rng.randf(), 0, 0))
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = item[2]
		cs.shape = bs
		cs.transform = Transform3D(item[3], item[0].origin)
		body.add_child(cs)
	add_child(body)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "BuildingMesh_" + d.id
	mmi.multimesh = mm
	mmi.material_override = _building_mat
	mmi.visibility_range_end = draw_distance + d.radius * 1.3
	add_child(mmi)
	_build_details(list, style, d)
	_build_facades(list, style, d)
	_build_trees(trees, d)
	_build_stalls(stalls, d)


## Life on the buildings: black water tanks and painted hoardings on the
## roofs, stepped crowns on towers, bright shop signboards over the ground
## floor. Two MultiMeshes per district, no collision.
func _build_details(list: Array, style: Dictionary, d: Dictionary) -> void:
	var boxes := []      # [Transform3D, Color]
	var tanks := []
	var sign_cols := ["#e8513a", "#f2c230", "#2f8f8a", "#c9408f", "#3e6fc4", "#4f9d4a", "#f4f1ea", "#7b4fa0"]
	for item in list:
		var xf: Transform3D = item[0]
		var size: Vector3 = item[2]
		var basis: Basis = item[3]
		var top := xf.origin.y + size.y * 0.5
		var c := Vector3(xf.origin.x, top, xf.origin.z)
		var bx := basis.x.normalized()
		var bz := basis.z.normalized()
		if style.shader == 2:
			if rng.randf() < 0.3:
				var crown := Vector3(size.x * 0.6, minf(size.y * 0.12, 8.0), size.z * 0.6)
				boxes.append([Transform3D(basis.scaled_local(crown), c + Vector3(0, crown.y * 0.5, 0)), Color(item[1]).darkened(0.12)])
			if rng.randf() < 0.4:
				var unit := Vector3(2.2, 1.4, 2.2)
				boxes.append([Transform3D(basis.scaled_local(unit), c + Vector3(0, 0.7, 0) + bx * size.x * rng.randf_range(-0.3, 0.3)), Color("#9aa3ad")])
		else:
			if rng.randf() < 0.5:
				var off := bx * size.x * rng.randf_range(-0.3, 0.3) + bz * size.z * rng.randf_range(-0.3, 0.3)
				tanks.append([Transform3D(Basis().scaled(Vector3(0.75, 1.3, 0.75)), c + off + Vector3(0, 0.65, 0)), Color("#26232e")])
			if size.y < 14.0 and rng.randf() < 0.12:
				# a rooftop hoarding facing the street
				var face: Vector3 = item[4] if item.size() > 4 else bx
				var board := Basis.looking_at(face, Vector3.UP)
				boxes.append([Transform3D(board.scaled_local(Vector3(minf(size.z, 9.0) * 0.8, 3.2, 0.2)), c + Vector3(0, 3.0, 0)), Color(sign_cols[rng.randi() % sign_cols.size()])])
				boxes.append([Transform3D(board.scaled_local(Vector3(0.2, 1.6, 0.2)), c + Vector3(0, 0.8, 0)), Color("#4a4646")])
		# shop signboards over the ground floor on busy streets
		if item.size() > 4 and (style.stalls or style.shader == 0 or style.shader == 1) and rng.randf() < 0.7:
			var face2: Vector3 = item[4]
			var sb := Basis.looking_at(face2, Vector3.UP)
			var w := minf(size.z, 12.0) * rng.randf_range(0.6, 0.9)
			var at := Vector3(xf.origin.x, 3.4, xf.origin.z) + face2 * (size.x * 0.5 + 0.08)
			boxes.append([Transform3D(sb.scaled_local(Vector3(w, rng.randf_range(0.7, 1.1), 0.14)), at), Color(sign_cols[rng.randi() % sign_cols.size()])])
	for pair in [[boxes, Paint.box(Vector3.ONE)], [tanks, Paint.cyl(1.0, 1.0, 1.0, 10)]]:
		var arr: Array = pair[0]
		if arr.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = pair[1]
		mm.instance_count = arr.size()
		for i in arr.size():
			mm.set_instance_transform(i, arr[i][0])
			mm.set_instance_color(i, arr[i][1])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Details_" + d.id
		mmi.multimesh = mm
		mmi.material_override = Paint.vertex_colored(0.85)
		mmi.visibility_range_end = draw_distance * 0.8 + d.radius
		add_child(mmi)


## Windows, shutters, AC units, little balconies and shop awnings on the
## street side of low buildings, so a street reads as lived-in up close.
## Visual only, drawn in one batch per district and only near the camera.
## They use their own random numbers, so the rest of the city is unchanged.
func _build_facades(list: Array, style: Dictionary, d: Dictionary) -> void:
	var fr := RandomNumberGenerator.new()
	fr.seed = hash(String(d.id)) ^ 2007
	var boxes := []   # [Transform3D, Color]
	var awnings := ["#e8513a", "#2f8f8a", "#f2c230", "#3e6fc4", "#c9408f", "#4f9d4a"]
	var old_town: bool = style.stalls or style.shader == 0
	for item in list:
		var xf: Transform3D = item[0]
		var size: Vector3 = item[2]
		if size.y > 26.0 or size.y < 4.5 or style.shader == 2:
			continue
		var basis: Basis = item[3]
		var bx := basis.x.normalized()
		var bz := basis.z.normalized()
		var centre := Vector3(xf.origin.x, 0, xf.origin.z)
		# the side that looks onto the street: given for street fronts,
		# otherwise the side facing the nearest road
		var face := Vector3.ZERO
		if item.size() > 4:
			face = item[4]
		else:
			var rid := net.nearest(centre, 60.0)
			if rid < 0:
				continue
			var to := net.points[rid] - centre
			to.y = 0
			var best := -INF
			for cand: Vector3 in [bx, -bx, bz, -bz]:
				if cand.dot(to) > best:
					best = cand.dot(to)
					face = cand
		var along_x := absf(face.dot(bx)) > 0.7
		var depth := size.x if along_x else size.z
		var fb := Basis.looking_at(face, Vector3.UP)
		var side := fb.x
		var front := centre + face * (depth * 0.5)
		var wall := Color(item[1])
		var width := minf(size.z if along_x else size.x, 14.0)
		var cols := clampi(int(width / 3.2), 1, 4)
		var floors := clampi(int((size.y - 4.0) / 3.1), 0, 5)
		var signs := ["#e8513a", "#f2c230", "#2f8f8a", "#c9408f", "#3e6fc4", "#f4f1ea"]
		for f in floors:
			var y := 4.6 + f * 3.1
			# AC units hung on the wall (the windows themselves are painted
			# by the building shader)
			for c in cols:
				if fr.randf() < 0.16:
					var x := (float(c) - (cols - 1) * 0.5) * (width / cols)
					boxes.append([Transform3D(fb.scaled_local(Vector3(0.9, 0.55, 0.5)), front + side * x + Vector3(0, y - 1.25, 0) + face * 0.27), Color("#d9d6cf")])
			if old_town and f == 0 and fr.randf() < 0.3:
				# a little balcony with a railing along the first floor
				var bal_w := width * 0.6
				boxes.append([Transform3D(fb.scaled_local(Vector3(bal_w, 0.15, 0.9)), front + Vector3(0, y - 1.0, 0) + face * 0.45), wall.darkened(0.15)])
				# a low parapet wall in the house colour, as old Hyderabadi balconies have
				boxes.append([Transform3D(fb.scaled_local(Vector3(bal_w, 0.8, 0.1)), front + Vector3(0, y - 0.55, 0) + face * 0.86), wall.lightened(0.08)])
				if fr.randf() < 0.6:
					# a row of potted plants on it
					for k in 3:
						boxes.append([Transform3D(fb.scaled_local(Vector3(0.35, 0.45, 0.35)), front + side * ((k - 1) * bal_w * 0.3) + Vector3(0, y - 0.7, 0) + face * 0.5), Color("#4f8a3e")])
		# a sign sticking out from the wall, readable from down the street
		if floors > 0 and (old_town or style.shader == 1) and fr.randf() < 0.3:
			boxes.append([Transform3D(fb.scaled_local(Vector3(0.12, 2.0, 1.0)), front + side * (width * 0.45) + Vector3(0, 5.2, 0) + face * 0.6), Color(signs[fr.randi() % signs.size()])])
		# a slanted cloth awning over the shop front
		if (style.stalls or style.shader == 1 or old_town) and fr.randf() < 0.55:
			var aw := Basis.looking_at(face, Vector3.UP).rotated(side, -0.35)
			var awc := Color(awnings[fr.randi() % awnings.size()])
			boxes.append([Transform3D(aw.scaled_local(Vector3(width * 0.8, 0.06, 1.5)), front + Vector3(0, 2.6, 0) + face * 0.7), awc])
			# the scalloped front edge you see from the road
			boxes.append([Transform3D(fb.scaled_local(Vector3(width * 0.8, 0.35, 0.04)), front + Vector3(0, 2.2, 0) + face * 1.42), awc.darkened(0.1)])
	if boxes.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Paint.box(Vector3.ONE)
	mm.instance_count = boxes.size()
	for i in boxes.size():
		mm.set_instance_transform(i, boxes[i][0])
		mm.set_instance_color(i, boxes[i][1])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Facades_" + d.id
	mmi.multimesh = mm
	mmi.material_override = Paint.vertex_colored(0.8)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = draw_distance * 0.5 + float(d.radius)   # measured to the district centre
	add_child(mmi)
	facade_parts += boxes.size()


func _line_street(e: Dictionary, d: Dictionary, style: Dictionary, palette: Array, hr: Array, list: Array, trees: Array, stalls: Array) -> void:
	var a: Vector3 = e.a
	var b: Vector3 = e.b
	var length := a.distance_to(b)
	var t := (b - a).normalized()
	var left := Vector3(t.z, 0, -t.x)
	var basis := Basis.looking_at(t, Vector3.UP)
	var w: float = e.w
	var bw: Array = style.bw
	var bd: Array = style.bd
	var gap: Array = style.gap
	var setback := w * 0.5 + float(bd[1]) * 0.6
	for side in [-1.0, 1.0]:
		var s := setback
		while s < length - setback:
			var width := rng.randf_range(bw[0], bw[1])
			var depth := rng.randf_range(bd[0], bd[1])
			var h := rng.randf_range(float(hr[0]), float(hr[1]))
			if style.shader == 2 and rng.randf() < 0.15:
				h *= 1.6   # the odd tall tower
			var centre: Vector3 = a + t * (s + width * 0.5) + left * side * (w * 0.5 + 2.0 + depth * 0.5)
			var dist_c := Vector2(centre.x - d.center.x, centre.z - d.center.z).length()
			if dist_c < d.radius and not _blocked(centre, minf(width, depth) * 0.5) and not in_lake(centre) and not _near_landmark(centre, 1.0):
				# local -Z runs along the street, so width goes on Z and depth on X
				var size := Vector3(depth, h, width)
				var pos := Vector3(centre.x, h * 0.5, centre.z)
				list.append([Transform3D(basis.scaled_local(size), pos), Color(palette[rng.randi() % palette.size()]), size, basis, -left * side])
				# stalls back onto the shopfronts, leaving the kerb side of the footpath for people
				var kerb: Vector3 = a + t * (s + width * 0.5) + left * side * (w * 0.5 + 1.5)
				if style.stalls and rng.randf() < 0.55 and not _at_stop(kerb, 2.0):
					stalls.append([kerb, basis, rng.randi()])
					# crates of fruit and a clay water pot beside the stall
					if rng.randf() < 0.5:
						prop_spots.append(["crate", basis.rotated(Vector3.UP, rng.randf_range(-0.3, 0.3)), kerb + t * 1.9])
					if rng.randf() < 0.25:
						prop_spots.append(["matka", basis, kerb - t * 1.7])
				elif style.shader == 2 and rng.randf() < 0.12:
					prop_spots.append(["bin", basis, kerb + t * rng.randf_range(-2.0, 2.0)])
				elif rng.randf() < 0.06:
					prop_spots.append(["drum", basis, kerb + t * rng.randf_range(-2.0, 2.0)])
				# everyday clutter on the footpath in front of shops and houses
				var roll := rng.randf()
				var along: Vector3 = kerb - left * side * 0.3 + t * rng.randf_range(-width * 0.35, width * 0.35)
				var turn := basis.rotated(Vector3.UP, rng.randf_range(-0.4, 0.4))
				if roll < 0.14:
					prop_spots.append(["dustbin", turn, along])
				elif roll < 0.22:
					prop_spots.append(["board", Basis.looking_at(-left * side, Vector3.UP), along])
				elif roll < 0.30 and (style.stalls or style.shader == 0):
					for c in rng.randi_range(2, 3):
						prop_spots.append(["chair", basis.rotated(Vector3.UP, rng.randf() * TAU), along + t * (c * 0.7)])
				elif roll < 0.36:
					prop_spots.append(["carton", turn, along])
					prop_spots.append(["carton", turn.rotated(Vector3.UP, 0.5), along + t * 0.6])
				elif roll < 0.40 and style.shader != 0:
					prop_spots.append(["pot", basis, along])
				elif roll < 0.42:
					prop_spots.append(["tyres", basis, along])
			elif rng.randf() < float(style.trees):
				var tp: Vector3 = a + t * (s + width * 0.5) + left * side * (w * 0.5 + 4.0)
				if not _at_stop(tp, 1.0):
					trees.append(tp)
			if rng.randf() < float(style.trees) * 0.4:
				var tp2: Vector3 = a + t * (s + width * 0.5) + left * side * (w * 0.5 + 1.2)
				if not _at_stop(tp2, 1.0):
					trees.append(tp2)
			s += width + rng.randf_range(gap[0], gap[1])


func _build_trees(trees: Array, d: Dictionary) -> void:
	if trees.is_empty():
		return
	var trunk_mm := MultiMesh.new()
	trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
	trunk_mm.mesh = Paint.cyl(0.22, 0.32, 1.0, 6)
	trunk_mm.instance_count = trees.size()
	var crown_mm := MultiMesh.new()
	crown_mm.transform_format = MultiMesh.TRANSFORM_3D
	crown_mm.use_colors = true
	crown_mm.mesh = Paint.sphere(1.0, 1.4, 8)
	crown_mm.instance_count = trees.size()
	var trunks := StaticBody3D.new()
	trunks.name = "TreeTrunks_" + d.id
	add_child(trunks)
	for i in trees.size():
		var p: Vector3 = trees[i]
		var h := rng.randf_range(5.0, 11.0)
		trunk_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(1, h * 0.55, 1)), p + Vector3(0, h * 0.275, 0)))
		_solid_cyl(trunks, 0.3, h * 0.55, p + Vector3(0, h * 0.275, 0))
		var cr := h * rng.randf_range(0.28, 0.4)
		crown_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(cr, cr, cr)), p + Vector3(0, h * 0.7, 0)))
		crown_mm.set_instance_color(i, Color.from_hsv(rng.randf_range(0.2, 0.3), rng.randf_range(0.35, 0.6), rng.randf_range(0.3, 0.5)))
	var sway := ShaderMaterial.new()
	sway.shader = preload("res://shaders/ambient.gdshader")
	sway.set_shader_parameter("kind", 3)
	for pair in [[trunk_mm, Paint.world(Color("#5a4636"))], [crown_mm, sway]]:
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = pair[0]
		mmi.material_override = pair[1]
		mmi.visibility_range_end = draw_distance + d.radius
		add_child(mmi)


func _build_stalls(stalls: Array, d: Dictionary) -> void:
	# Bazaar awnings and stalls: bangles, fruit, chai, cloth. Bright and cheerful.
	if stalls.is_empty():
		return
	var colors := [Color("#e8513a"), Color("#f2c230"), Color("#2f8f8a"), Color("#c9408f"), Color("#4f9d4a"), Color("#3e6fc4")]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Paint.box(Vector3(1, 1, 1))
	mm.instance_count = stalls.size() * 2
	var counters := StaticBody3D.new()
	counters.name = "Stalls_" + d.id
	add_child(counters)
	for i in stalls.size():
		var s: Array = stalls[i]
		var p: Vector3 = s[0]
		var basis: Basis = s[1]
		var c: Color = colors[int(s[2]) % colors.size()]
		mm.set_instance_transform(i * 2, Transform3D(basis.scaled_local(Vector3(2.2, 0.12, 3.2)), p + Vector3(0, 2.6, 0)))
		mm.set_instance_color(i * 2, c)
		mm.set_instance_transform(i * 2 + 1, Transform3D(basis.scaled_local(Vector3(1.0, 0.9, 2.6)), p + Vector3(0, 0.45, 0)))
		_solid_box(counters, Vector3(1.0, 0.9, 2.6), Transform3D(basis, p + Vector3(0, 0.45, 0)))
		mm.set_instance_color(i * 2 + 1, c.lerp(Color("#8a6a4a"), 0.6))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = Paint.vertex_colored(0.8)
	mmi.visibility_range_end = draw_distance * 0.7 + d.radius
	add_child(mmi)


# ------------------------------------------------------------------ landmarks, lakes, lamps

func _build_landmarks() -> void:
	for lm in landmarks:
		if lm in ["hussain_sagar", "durgam_cheruvu", "necklace_road", "laad_bazaar"]:
			continue
		var node := Landmarks.build(lm)
		node.position = landmarks[lm]
		if lm == "cable_bridge":
			node.position.y = -8.3   # deck top sits 0.3 m above the ground, so cars drive straight on
		_clear_roads(node)
		Landmarks.solidify(node, node.position.y)
		add_child(node)


func _build_lakes() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/water.gdshader")
	for l in lakes:
		var mi := Paint.part(self, _disc_mesh(l.radius, 48), mat, l.center + Vector3(0, 0.03, 0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# a low stone bund around the shore
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ring := PackedVector3Array()
		for i in 48:
			var a := TAU * i / 48.0
			ring.append(l.center + Vector3(cos(a), 0, sin(a)) * (l.radius + 3.0))
		ribbon(st, ring, 6.0, 0.04, true)
		Paint.part(self, st.commit(), Paint.world(Color("#b9ac94"), 1.0), Vector3.ZERO)


## The land between and around the districts: Deccan granite boulders and
## scrub, so open ground reads as "not road" at a glance. Past the Outer Ring
## Road a ridge of big rocks with a solid wall behind it marks the city's edge.
## Points on a unit sphere (poles plus three rings of eight) for rock hulls.
static var _UNIT_SPHERE: PackedVector3Array = _make_unit_sphere()


static func _make_unit_sphere() -> PackedVector3Array:
	var out := PackedVector3Array([Vector3.UP, Vector3.DOWN])
	for lat in [-0.6, 0.0, 0.6]:
		var y: float = sin(lat)
		var rr: float = cos(lat)
		for i in 8:
			var a: float = TAU * i / 8.0 + lat
			out.append(Vector3(cos(a) * rr, y, sin(a) * rr))
	return out


func _build_outskirts(stepped := false) -> void:
	var rocks := []    # [Transform3D, Color]
	var walls := []    # Transform3D of each drawn stretch of the edge wall
	var body := StaticBody3D.new()
	body.name = "Outskirts"
	add_child(body)
	var greys := [Color("#8d8479"), Color("#a0948a"), Color("#7b736c"), Color("#9a8676"), Color("#b0a597")]
	var orr := {}
	for a in arterials:
		if a.id == "orr":
			orr = a
	# scattered boulder heaps on open ground
	var lo := Vector2(-3400, -1900)
	var hi := Vector2(1800, 1900)
	var placed := 0
	var tries := 0
	var t0 := Time.get_ticks_msec()
	while placed < 1400 and tries < 12000:
		tries += 1
		if stepped and Time.get_ticks_msec() - t0 > STEP_MS:
			await get_tree().process_frame
			t0 = Time.get_ticks_msec()
		var p := Vector3(rng.randf_range(lo.x, hi.x), 0, rng.randf_range(lo.y, hi.y))
		var inside_district := false
		for d in districts:
			if Vector2(p.x - d.center.x, p.z - d.center.z).length() < float(d.radius) * 1.08:
				inside_district = true
				break
		if inside_district or in_lake(p) or _blocked(p, 10.0) or _near_road(p, 14.0):
			continue
		placed += 1
		var n := rng.randi_range(2, 6)
		if rng.randf() < 0.35:
			# a scrub bush instead of rocks
			var bs := rng.randf_range(1.2, 2.6)
			rocks.append([Transform3D(Basis().scaled(Vector3(bs, bs * 0.7, bs)), p + Vector3(0, bs * 0.4, 0)), Color.from_hsv(rng.randf_range(0.17, 0.25), 0.45, rng.randf_range(0.32, 0.45))])
			continue
		for k in n:
			var r := rng.randf_range(1.5, 4.5) * (2.0 if k == 0 else 1.0)
			var off := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * r * 1.4 * float(k > 0)
			var sc := Vector3(r * rng.randf_range(0.9, 1.4), r * rng.randf_range(0.6, 1.0), r * rng.randf_range(0.9, 1.3))
			var basis := Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.RIGHT, rng.randf_range(-0.2, 0.2))
			var at := p + off + Vector3(0, sc.y * 0.35, 0)
			rocks.append([Transform3D(basis.scaled_local(sc), at), greys[rng.randi() % greys.size()]])
			if k == 0 or r > 1.8:
				# the drawn rock is a squashed, turned sphere: give it the same
				# shape, so there is no invisible bump above or beside it
				var cs := CollisionShape3D.new()
				var hull := ConvexPolygonShape3D.new()
				var hp := PackedVector3Array()
				for u in _UNIT_SPHERE:
					hp.append(basis * u)
				hull.points = hp
				cs.shape = hull
				cs.position = at
				body.add_child(cs)
	# the city's edge: a rocky ridge and a wall just outside the ORR
	if not orr.is_empty():
		var pts: PackedVector3Array = RoadNet.resample(orr.pts, 10.0)
		var c := Vector3.ZERO
		for q in pts:
			c += q
		c /= pts.size()
		var edge := PackedVector3Array()
		for q in pts:
			var out := Vector3(q.x - c.x, 0, q.z - c.z).normalized()
			edge.append(q + out * (float(orr.width) * 0.5 + 70.0))
		for i in edge.size():
			var a := edge[i]
			var b := edge[(i + 1) % edge.size()]
			var r := rng.randf_range(5.0, 9.0)
			var sc := Vector3(r * 1.3, r * rng.randf_range(0.8, 1.3), r)
			rocks.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled_local(sc), a + Vector3(0, sc.y * 0.3, 0)), greys[rng.randi() % greys.size()].darkened(0.1)])
			var seg := b - a
			var len := seg.length()
			if len < 0.1:
				continue
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(4.0, 8.0, len + 2.0)
			cs.shape = bs
			cs.transform = Transform3D(Basis.looking_at(seg / len, Vector3.UP), (a + b) * 0.5 + Vector3(0, 4.0, 0))
			body.add_child(cs)
			# the wall is drawn too: an old rubble-stone city wall, not an invisible barrier
			walls.append(cs.transform * Transform3D(Basis().scaled(bs.size), Vector3.ZERO))
	if not walls.is_empty():
		var wm := MultiMesh.new()
		wm.transform_format = MultiMesh.TRANSFORM_3D
		wm.mesh = Paint.box(Vector3.ONE)
		wm.instance_count = walls.size()
		for i in walls.size():
			wm.set_instance_transform(i, walls[i])
		var wmi := MultiMeshInstance3D.new()
		wmi.name = "CityEdgeWall"
		wmi.multimesh = wm
		wmi.material_override = Paint.world(Color("#8a7f72"), 0.95)
		add_child(wmi)
	# chunk them so each patch fades out with distance on its own
	var chunks := {}
	for r in rocks:
		var o: Vector3 = r[0].origin
		var key := Vector2i(floori(o.x / 400.0), floori(o.z / 400.0))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(r)
	for key in chunks:
		var list: Array = chunks[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = Paint.sphere(1.0, 2.0, 7)
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_color(i, list[i][1])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Boulders_%d_%d" % [key.x, key.y]
		mmi.multimesh = mm
		mmi.material_override = Paint.vertex_colored(0.95)
		mmi.visibility_range_end = draw_distance + 300.0
		add_child(mmi)


## Spatial index of every ground-level edge in the finished road graph.
func _index_roads() -> void:
	for i in net.points.size():
		var pi: Vector3 = net.points[i]
		for j in net.neighbours(i):
			if j <= i:
				continue
			var pj: Vector3 = net.points[j]
			if pi.y > 2.0 and pj.y > 2.0:
				continue   # flyover decks: buildings may stand beneath
			_hash_seg(_road_grid, pi, pj, maxf(net.widths[i], net.widths[j]), 0)


var _bld_grid := {}   # Vector2i -> [[centre, inverse basis, half extents]]


func _hash_building(centre: Vector3, basis: Basis, size: Vector3) -> void:
	var inv := basis.orthonormalized().inverse()
	var r := Vector2(size.x, size.z).length() * 0.5
	var item := [centre, inv, Vector3(size.x * 0.5, 0, size.z * 0.5)]
	for x in range(floori((centre.x - r) / SEG_CELL), floori((centre.x + r) / SEG_CELL) + 1):
		for z in range(floori((centre.z - r) / SEG_CELL), floori((centre.z + r) / SEG_CELL) + 1):
			var k := Vector2i(x, z)
			if not _bld_grid.has(k):
				_bld_grid[k] = []
			_bld_grid[k].append(item)


## True if p (with a little clearance) lies inside any building's footprint.
func in_building(p: Vector3, pad := 0.3) -> bool:
	for it in _bld_grid.get(Vector2i(floori(p.x / SEG_CELL), floori(p.z / SEG_CELL)), []):
		var l: Vector3 = it[1] * (p - it[0])
		var h: Vector3 = it[2]
		if absf(l.x) < h.x + pad and absf(l.z) < h.z + pad:
			return true
	return false


## Roadside clutter is placed street by street, so some of it lands on a cross
## street or inside a building from the next street. Drop those. Cones and
## barricades stand on the road on purpose (police checkpoints).
func _tidy_prop_spots() -> void:
	prop_spots = prop_spots.filter(func(sp):
		if sp[0] in ["cone", "barricade"]:
			return true
		var at: Vector3 = sp[2]
		return not in_building(at) and not _box_on_road(at, Basis(), Vector3(0.5, 1, 0.5), 0.15))


## True if an oriented box (centre, unscaled basis, size) comes within margin
## of any road's carriageway.
func _box_on_road(centre: Vector3, basis: Basis, size: Vector3, margin: float) -> bool:
	var inv := basis.orthonormalized().inverse()
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var reach := sqrt(hx * hx + hz * hz)
	var seen := {}
	for x in range(floori((centre.x - reach) / SEG_CELL), floori((centre.x + reach) / SEG_CELL) + 1):
		for z in range(floori((centre.z - reach) / SEG_CELL), floori((centre.z + reach) / SEG_CELL) + 1):
			for it in _road_grid.get(Vector2i(x, z), []):
				var key := hash(it)
				if seen.has(key):
					continue
				seen[key] = true
				var a: Vector3 = it[0]
				var b: Vector3 = it[1]
				var hw: float = it[2]
				if _dist_seg_xz(centre, a, b) > reach + hw + margin:
					continue
				var n := maxi(1, ceili(a.distance_to(b) / 1.5))
				for k in n + 1:
					var q := a.lerp(b, float(k) / n) - centre
					q.y = 0.0
					var l := inv * q
					if absf(l.x) < hx + hw + margin and absf(l.z) < hz + hw + margin:
						return true
	return false


## A roadside bus shelter: a roof, a back panel with a painted ad, two posts
## and a bench. Built from boxes so it joins the furniture MultiMesh.
func _shelter(out: Array, at: Vector3, face: Basis) -> void:
	if _road_grid.is_empty():
		_index_roads()
	if _box_on_road(at, face, Vector3(4.2, 3, 2.0), 0.3):
		return
	var fx := face.x
	var fz := face.z
	var ads := [Color("#e8513a"), Color("#3e6fc4"), Color("#f2c230"), Color("#c9408f")]
	out.append([Vector3(4.0, 0.12, 1.8), face, at + Vector3(0, 2.6, 0), Color("#d9d4c8")])
	out.append([Vector3(4.0, 1.9, 0.08), face, at + fz * 0.8 + Vector3(0, 1.45, 0), ads[rng.randi() % ads.size()]])
	for s in [-1.9, 1.9]:
		out.append([Vector3(0.1, 2.6, 0.1), face, at + fx * s - fz * 0.8 + Vector3(0, 1.3, 0), Color("#5d5a58")])
	out.append([Vector3(3.0, 0.08, 0.45), face, at + fz * 0.45 + Vector3(0, 0.48, 0), Color("#8a6a4a")])


func _build_furniture(items: Array) -> void:
	if _road_grid.is_empty():
		_index_roads()
	# never across a side street's mouth
	items = items.filter(func(it): return not _box_on_road(it[2], it[1], it[0], 0.05))
	if items.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Paint.box(Vector3.ONE)
	mm.instance_count = items.size()
	var body := StaticBody3D.new()
	body.name = "StreetFurniture"
	add_child(body)
	for i in items.size():
		var it: Array = items[i]
		var size: Vector3 = it[0]
		var basis: Basis = it[1]
		mm.set_instance_transform(i, Transform3D(basis.scaled_local(size), it[2]))
		mm.set_instance_color(i, it[3])
		if it[2].y - size.y * 0.5 < 1.2:   # roofs are out of reach
			_solid_box(body, size, Transform3D(basis, it[2]))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "StreetFurnitureMesh"
	mmi.multimesh = mm
	mmi.material_override = Paint.vertex_colored(0.7)
	mmi.visibility_range_end = draw_distance
	add_child(mmi)


## Remove a landmark's ground-standing parts that would sit on a road, and
## the colliders that go with them: a fort wall gets a gateway where the road
## passes, a tower cluster loses the tower in the way.
func _clear_roads(node: Node3D) -> void:
	if _road_grid.is_empty():
		_index_roads()
	var root_xf := node.transform
	for mi in Landmarks._meshes(node, Transform3D.IDENTITY):
		var m: MeshInstance3D = mi[0]
		var xf: Transform3D = root_xf * mi[1]
		var ab: AABB = m.mesh.get_aabb()
		var world_ab: AABB = xf * ab
		if world_ab.position.y > 1.4 or world_ab.end.y < 0.5 or world_ab.size.y < 0.35:
			continue
		if node.name == "cable_bridge":
			continue
		var size := ab.size * xf.basis.get_scale()
		if world_ab.size.x * world_ab.size.z > 3000.0:
			continue
		if _box_on_road(xf * ab.get_center(), xf.basis.orthonormalized(), size, 0.4):
			m.get_parent().remove_child(m)
			m.free()
	# hand-placed colliders (walls, towers) that now stand on a road
	for body in node.find_children("*", "StaticBody3D", true, false):
		for cs in body.get_children():
			if not (cs is CollisionShape3D):
				continue
			# the same test the drawn parts get above, so a part and its
			# collider always go together (a lawn kerb on a junction used to
			# lose its mesh but keep an invisible disc)
			var size := Vector3.ZERO
			var sh: Shape3D = (cs as CollisionShape3D).shape
			if sh is BoxShape3D:
				size = (sh as BoxShape3D).size
			elif sh is CylinderShape3D:
				var cy := sh as CylinderShape3D
				size = Vector3(cy.radius * 2.0, cy.height, cy.radius * 2.0)
			else:
				continue
			var cxf: Transform3D = root_xf * _rel_xf(cs, node)
			if cxf.origin.y - size.y * 0.5 > 1.4 or cxf.origin.y + size.y * 0.5 < 0.5 or size.y < 0.35:
				continue
			if _box_on_road(cxf.origin, cxf.basis.orthonormalized(), size, 0.4):
				cs.free()


static func _rel_xf(n: Node3D, root: Node3D) -> Transform3D:
	var xf := n.transform
	var p := n.get_parent()
	while p and p != root:
		xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


func _solid_cyl(body: StaticBody3D, r: float, h: float, at: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = r
	cy.height = h
	cs.shape = cy
	cs.position = at
	body.add_child(cs)


func _solid_box(body: StaticBody3D, size: Vector3, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	cs.transform = xf
	body.add_child(cs)


func _near_road(p: Vector3, margin: float) -> bool:
	return _kerb_gap(p, -99, margin)


func _build_lamps() -> void:
	var poles := []
	var furniture := []   # [size, basis, centre, colour] solid boxes
	for a in arterials:
		var pts := RoadNet.resample(a.pts, 45.0)
		var w: float = a.width
		for i in pts.size() - 1:
			var t := (pts[i + 1] - pts[i])
			t.y = 0
			t = t.normalized()
			var left := Vector3(t.z, 0, -t.x)
			var side := 1.0 if i % 2 == 0 else -1.0
			# a pole (or bench) beside one road can land on another one at a
			# junction: leave those out so nothing stands in a lane
			var pole_at := pts[i] + left * side * (w * 0.5 + 1.0)
			if pts[i].y > 1.0 or (not _near_road(pole_at, 0.4) and not _at_stop(pole_at, 0.5)):
				poles.append([pole_at, -left * side])
			# solid street furniture: bus shelters, junction boxes, bollards
			if pts[i].y < 1.0 and not _near_road(pts[i] + left * side * (w * 0.5 + 2.2) + t * 9.0, 0.6):
				var at := pts[i] + left * side * (w * 0.5 + 2.2) + t * 9.0
				var face := Basis.looking_at(-left * side, Vector3.UP)
				if i % 11 == 6 and not _blocked(at, 3.0):
					_shelter(furniture, at, face)
				elif i % 6 == 2:
					if not _at_stop(at, 1.0):
						furniture.append([Vector3(0.8, 1.3, 0.5), face, at + Vector3(0, 0.65, 0), Color("#7d8288")])
				elif i % 9 == 4:
					# yellow-and-black bollards at the kerb: each one checked on its own
					# spot, so none stands in a stop's driveway or another road
					for b in 4:
						var bp := pts[i] + left * side * (w * 0.5 + 0.6) + t * (b * 1.6 - 2.4)
						if _at_stop(bp, 0.6) or _near_road(bp, 0.4):
							continue
						furniture.append([Vector3(0.22, 0.9, 0.22), Basis(), bp + Vector3(0, 0.45, 0), Color("#f2c230") if b % 2 == 0 else Color("#26232e")])
			# now and then the traffic police leave cones or a barricade by the kerb
			if i % 7 == 3 and pts[i].y < 1.0 and not _near_road(pts[i] + left * side * (w * 0.5 + 1.2) + t * 4.0, 0.0) and not _at_stop(pts[i] + left * side * (w * 0.5) + t * 6.0, 3.0):
				var kb := pts[i] + left * side * (w * 0.5 - 0.3) + t * 4.0
				if rng.randf() < 0.5:
					prop_spots.append(["barricade", Basis.looking_at(left, Vector3.UP), kb])
				else:
					for j in 3:
						prop_spots.append(["cone", Basis(), kb + t * (j * 1.6)])
	_build_furniture(furniture)
	var pole_mm := MultiMesh.new()
	pole_mm.transform_format = MultiMesh.TRANSFORM_3D
	pole_mm.mesh = Paint.box(Vector3(0.18, 8.0, 0.18))
	pole_mm.instance_count = poles.size()
	var head_mm := MultiMesh.new()
	head_mm.transform_format = MultiMesh.TRANSFORM_3D
	head_mm.mesh = Paint.box(Vector3(0.5, 0.18, 1.2))
	head_mm.instance_count = poles.size()
	var pole_body := StaticBody3D.new()
	pole_body.name = "LampPoles"
	add_child(pole_body)
	for i in poles.size():
		var p: Vector3 = poles[i][0]
		var out: Vector3 = poles[i][1]
		pole_mm.set_instance_transform(i, Transform3D(Basis(), p + Vector3(0, 4.0, 0)))
		if p.y < 1.0:   # poles on flyovers stand on the deck, which has its own railings
			_solid_cyl(pole_body, 0.16, 8.0, p + Vector3(0, 4.0, 0))
		head_mm.set_instance_transform(i, Transform3D(Basis.looking_at(out, Vector3.UP), p + Vector3(0, 8.0, 0) + out * 0.6))
	var pmi := MultiMeshInstance3D.new()
	pmi.multimesh = pole_mm
	pmi.material_override = Paint.world(Color("#5d5a58"), 0.6, 0.5)
	pmi.visibility_range_end = draw_distance
	add_child(pmi)
	var hmi := MultiMeshInstance3D.new()
	hmi.name = "LampHeads"
	hmi.multimesh = head_mm
	hmi.material_override = Paint.glow(Color(1.0, 0.82, 0.5), 2.5)
	hmi.visibility_range_end = draw_distance * 1.5
	add_child(hmi)
