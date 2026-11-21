class_name CarShell
## Sculpted car bodies. Each car is a side profile (bonnet, scuttle, waist, boot,
## wheel arches) extruded across its width, pulled in toward the top like real
## pressed metal and softened with blended normals, then a glass greenhouse,
## a crowned roof, pillars, mirrors, seams and trim. Meshes are cached per size,
## so a street full of traffic shares a handful of shells.

static var _cache := {}

## Shape of each body, in metres above the ride height and fractions of length.
## nose: top of the front face, hood: bonnet at the windscreen, deck: waist at
## the rear screen, scuttle/rear: where the glass meets the body, a/c: where the
## roof starts and ends, roof: top of the roof, hatch: no separate boot.
const SPECS := {
	"classic": {"nose": 0.47, "hood": 0.6, "deck": 0.6, "scuttle": -0.17, "rear": 0.25, "a": -0.11, "c": 0.17, "roof": 1.31, "crown": 0.06, "taper": 0.22, "body_taper": 0.06, "round": 0.45},
	"hatch": {"nose": 0.4, "hood": 0.53, "deck": 0.56, "scuttle": -0.24, "rear": 0.46, "a": -0.09, "c": 0.38, "roof": 1.15, "crown": 0.03, "taper": 0.2, "body_taper": 0.04, "round": 0.35, "hatch": true},
	"sedan": {"nose": 0.4, "hood": 0.52, "deck": 0.55, "scuttle": -0.2, "rear": 0.27, "a": -0.06, "c": 0.17, "roof": 1.1, "crown": 0.03, "taper": 0.2, "body_taper": 0.04, "round": 0.35},
	"coupe": {"nose": 0.3, "hood": 0.41, "deck": 0.45, "scuttle": -0.13, "rear": 0.36, "a": 0.02, "c": 0.15, "roof": 0.9, "crown": 0.02, "taper": 0.26, "body_taper": 0.05, "round": 0.4},
	"interceptor": {"nose": 0.36, "hood": 0.48, "deck": 0.51, "scuttle": -0.19, "rear": 0.27, "a": -0.04, "c": 0.17, "roof": 1.02, "crown": 0.02, "taper": 0.22, "body_taper": 0.04, "round": 0.3},
	"suv": {"nose": 0.62, "hood": 0.73, "deck": 0.75, "scuttle": -0.22, "rear": 0.47, "a": -0.11, "c": 0.43, "roof": 1.43, "crown": 0.02, "taper": 0.12, "body_taper": 0.03, "round": 0.3, "hatch": true},
	"police_jeep": {"nose": 0.68, "hood": 0.74, "deck": 0.75, "scuttle": -0.17, "rear": 0.48, "a": -0.1, "c": 0.46, "roof": 1.48, "crown": 0.01, "taper": 0.07, "body_taper": 0.02, "round": 0.2, "hatch": true},
}


static func has(body: String) -> bool:
	return SPECS.has(body)


static func roof_top(body: String, ride: float) -> float:
	return ride + float(SPECS[body].roof) if SPECS.has(body) else ride + 1.2


## Height of the bonnet, waist or boot lid at z, so decals can lie on the paint.
static func top_at(body: String, z: float, L: float) -> float:
	var s: Dictionary = SPECS[body]
	var pts := _top_line(s, L)
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		if z >= a.x and z <= b.x:
			return lerpf(a.y, b.y, (z - a.x) / maxf(b.x - a.x, 0.001))
	return float(s.deck)


## Half the body's width at height y above the ride: the sides lean in a little.
static func half_width(body: String, W: float, y: float) -> float:
	var s: Dictionary = SPECS[body]
	var top := maxf(float(s.hood), float(s.deck)) + 0.04
	return W * 0.5 * (1.0 - float(s.body_taper) * clampf(y / top, 0.0, 1.0))


## Build the sculpted body onto root. Returns the roof height above the ground.
static func build(root: Node3D, body: String, W: float, L: float, wb: float, r: float, ride: float, paint: Material, top: Material, trim: Material, dark: Material, glass: Material) -> float:
	var s: Dictionary = SPECS[body]
	var key := "%s_%.2f_%.2f_%.2f_%.2f" % [body, W, L, wb, r]
	if not _cache.has(key):
		_cache[key] = _make(s, W, L, wb, r)
	var m: Dictionary = _cache[key]
	_mesh(root, m.body, paint, ride)
	_mesh(root, m.glass, glass, ride)
	_mesh(root, m.roof, top, ride)
	_mesh(root, m.liners, dark, ride)
	_mesh(root, m.pillars, paint, ride)   # body colour: yellow pillars read as stray lines
	_mesh(root, m.trim, trim, ride)
	_mesh(root, m.dark, dark, ride)
	return ride + float(s.roof)


static func _mesh(root: Node3D, mesh: Mesh, mat: Material, ride: float) -> void:
	if mesh == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position.y = ride
	root.add_child(mi)


## The line along the top of the lower body, front to back: nose roll, bonnet,
## waist under the glass, boot lid and the tail's top edge.
static func _top_line(s: Dictionary, L: float) -> Array:
	var nose: float = s.nose
	var hood: float = s.hood
	var deck: float = s.deck
	var zs: float = float(s.scuttle) * L
	var zr: float = float(s.rear) * L
	var f := -L * 0.5
	var out := [Vector2(f + 0.02, nose - 0.05), Vector2(f + 0.08, nose)]
	for k in range(1, 5):
		var t := k / 4.0
		out.append(Vector2(lerpf(f + 0.08, zs, t), nose + (hood - nose) * (1.0 - (1.0 - t) * (1.0 - t))))
	out.append(Vector2(lerpf(zs, zr, 0.5), lerpf(hood, deck, 0.5) + 0.005))
	out.append(Vector2(zr, deck))
	var b := L * 0.5
	if s.get("hatch", false):
		out.append(Vector2(b - 0.05, deck - 0.03))
	else:
		out.append(Vector2(lerpf(zr, b - 0.1, 0.6), deck + 0.01))
		out.append(Vector2(b - 0.1, deck - 0.01))
	out.append(Vector2(b - 0.01, deck - 0.08))
	return out


static func _make(s: Dictionary, W: float, L: float, wb: float, r: float) -> Dictionary:
	var out := {}
	var hatch: bool = s.get("hatch", false)
	var nose: float = s.nose
	var hood: float = s.hood
	var deck: float = s.deck
	var roof: float = s.roof
	var crown: float = s.crown
	var zs: float = float(s.scuttle) * L
	var zr: float = float(s.rear) * L
	var za: float = float(s.a) * L
	var zc: float = float(s.c) * L
	var f := -L * 0.5
	var b := L * 0.5
	# lower body: front face, bonnet, waist, boot, tail, then the sills with arches
	var p := PackedVector2Array()
	p.append(Vector2(f + 0.1, 0.0))
	p.append(Vector2(f + 0.01, 0.1))
	p.append(Vector2(f, nose - 0.12))
	for q in _top_line(s, L):
		p.append(q)
	p.append(Vector2(b, deck - 0.16))
	p.append(Vector2(b + 0.005, 0.12))
	p.append(Vector2(b - 0.09, 0.0))
	var R := r + 0.07
	var cy := -0.08
	for zc_w: float in [wb * 0.5, -wb * 0.5]:
		var th0 := asin(clampf((0.0 - cy) / R, -1.0, 1.0))
		for k in 10:
			var th := lerpf(th0, PI - th0, k / 9.0)
			p.append(Vector2(zc_w + R * cos(th), cy + R * sin(th)))
	out.body = _shell(p, W, float(s.body_taper), float(s.round))
	# glass greenhouse, narrower and leaning in
	var gw := W - 0.1
	var gt := roof - 0.07
	var g := PackedVector2Array()
	g.append(Vector2(zs + 0.02, hood - 0.05))
	g.append(Vector2(za, gt))
	g.append(Vector2(lerpf(za, zc, 0.5), gt + crown))
	g.append(Vector2(zc, gt))
	if hatch:
		g.append(Vector2(lerpf(zc, zr, 0.7), lerpf(gt, deck, 0.75)))
	g.append(Vector2(zr - 0.02, deck - 0.05))
	var taper: float = s.taper
	out.glass = _shell(g, gw, taper, 0.25)
	# roof cap with a gentle crown, sitting on the glass
	var top_w := gw * (1.0 - taper) + 0.05
	var rf := PackedVector2Array()
	rf.append(Vector2(za + 0.02, gt - 0.03))
	rf.append(Vector2(za + 0.06, roof - 0.025))
	rf.append(Vector2(lerpf(za, zc, 0.5), roof + crown * 0.6))
	rf.append(Vector2(zc - 0.06, roof - 0.025))
	rf.append(Vector2(zc - 0.02, gt - 0.03))
	rf.append(Vector2(lerpf(za, zc, 0.5), gt - 0.04 + crown * 0.5))
	out.roof = _shell(rf, top_w, 0.08, 0.5)
	# pillars, liners, trim and dark details are merged into one mesh each
	var hx_glass := func(y: float) -> float:
		var t := clampf((y - (hood - 0.05)) / maxf(gt + crown - (hood - 0.05), 0.01), 0.0, 1.0)
		return gw * 0.5 * (1.0 - taper * t)
	var pil := SurfaceTool.new()
	pil.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sd: float in [-1.0, 1.0]:
		var a0 := Vector3(sd * (hx_glass.call(hood) + 0.012), hood - 0.02, zs + 0.06)
		var a1 := Vector3(sd * (hx_glass.call(gt) + 0.012), gt - 0.01, za + 0.04)
		_strut(pil, a0, a1, 0.09, 0.035, sd)
		var c0 := Vector3(sd * (hx_glass.call(gt) + 0.012), gt - 0.01, zc - 0.05)
		var c1 := Vector3(sd * (hx_glass.call(deck) + 0.012), deck - 0.02, zr - 0.06)
		_strut(pil, c0, c1, 0.14 if hatch else 0.11, 0.035, sd)
		if zc - za > 0.9:
			var zb := lerpf(za, zc, 0.48)
			var y0 := lerpf(hood, deck, 0.5) - 0.02
			_strut(pil, Vector3(sd * (hx_glass.call(y0) + 0.012), y0, zb), Vector3(sd * (hx_glass.call(gt) + 0.012), gt - 0.01, zb), 0.08, 0.03, sd)
	pil.generate_normals()
	out.pillars = pil.commit()
	# dark wheel-arch liners, so you never see through the body
	var lin := SurfaceTool.new()
	lin.begin(Mesh.PRIMITIVE_TRIANGLES)
	for zc_w: float in [wb * 0.5, -wb * 0.5]:
		_cyl_x(lin, Vector3(0, cy, zc_w), R - 0.015, W - 0.08, 12)
	# sills between the arches and the grille
	var sill_len := wb - 2.0 * R
	for sd: float in [-1.0, 1.0]:
		_box(lin, Vector3(sd * (W * 0.5 + 0.004), 0.05, 0), Vector3(0.03, 0.09, sill_len))
	_box(lin, Vector3(0, nose - 0.2, f - 0.006), Vector3(W * 0.36, 0.13, 0.03))
	_box(lin, Vector3(0, 0.07, f - 0.012), Vector3(W * 0.9, 0.08, 0.04))
	_box(lin, Vector3(0, 0.07, b + 0.012), Vector3(W * 0.9, 0.08, 0.04))
	# mirror faces
	for sd: float in [-1.0, 1.0]:
		var hw := W * 0.5 * (1.0 - float(s.body_taper))
		_box(lin, Vector3(sd * (hw + 0.13), hood + 0.08, zs + 0.17), Vector3(0.16, 0.09, 0.02))
		# door seams
		for z: float in [zs + 0.12, lerpf(za, zc, 0.48) + 0.03, zc + 0.02] if zc - za > 0.9 else [zs + 0.12, zr - 0.15]:
			var y_top := deck - 0.04
			_box(lin, Vector3(sd * (W * 0.5 * (1.0 - float(s.body_taper) * 0.5) + 0.004), y_top * 0.5 + 0.07, z), Vector3(0.008, y_top - 0.12, 0.012))
	lin.generate_normals()
	out.liners = lin.commit()
	# chrome or painted trim: belt line, handles, mirror shells
	var tr := SurfaceTool.new()
	tr.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sd: float in [-1.0, 1.0]:
		var hw := W * 0.5 * (1.0 - float(s.body_taper))
		_box(tr, Vector3(sd * (hw + 0.006), lerpf(hood, deck, 0.5) - 0.015, lerpf(zs, zr, 0.5)), Vector3(0.012, 0.025, zr - zs - 0.1))
		_box(tr, Vector3(sd * (hw + 0.13), hood + 0.08, zs + 0.19), Vector3(0.17, 0.11, 0.05))
		_box(tr, Vector3(sd * (hw + 0.05), hood + 0.06, zs + 0.2), Vector3(0.1, 0.04, 0.04))
		var doors := [zs + 0.5, lerpf(za, zc, 0.48) + 0.35] if zc - za > 0.9 else [zs + 0.55]
		for z: float in doors:
			_box(tr, Vector3(sd * (W * 0.5 * (1.0 - float(s.body_taper) * 0.8) + 0.01), deck - 0.12, z), Vector3(0.02, 0.03, 0.13))
	tr.generate_normals()
	out.trim = tr.commit()
	out.dark = null
	return out


## Extrude a (z, y) outline across width w, centred on x = 0. taper pulls the
## sides in toward the top; round blends the side and top normals at the edge
## so the panel shades like a rolled sheet instead of a cardboard box.
static func _shell(profile: PackedVector2Array, w: float, taper: float, round: float) -> ArrayMesh:
	var pts := profile.duplicate()
	var area := 0.0
	for i in pts.size():
		var a: Vector2 = pts[i]
		var c: Vector2 = pts[(i + 1) % pts.size()]
		area += a.x * c.y - c.x * a.y
	if area < 0.0:
		pts.reverse()
	var n := pts.size()
	var ymin := INF
	var ymax := -INF
	for q in pts:
		ymin = minf(ymin, q.y)
		ymax = maxf(ymax, q.y)
	var hgt := maxf(ymax - ymin, 0.01)
	var hx := PackedFloat32Array()
	for q in pts:
		hx.append(w * 0.5 * (1.0 - taper * (q.y - ymin) / hgt))
	var lean := w * 0.5 * taper / hgt
	# outward normals of each edge, (z, y) -> 3D (0, y, z)
	var en: Array[Vector3] = []
	for i in n:
		var d: Vector2 = pts[(i + 1) % n] - pts[i]
		var nn := Vector2(d.y, -d.x).normalized()
		en.append(Vector3(0, nn.y, nn.x))
	var vn: Array[Vector3] = []
	for i in n:
		var pa: Vector3 = en[(i - 1 + n) % n]
		var pb: Vector3 = en[i]
		vn.append((pa + pb).normalized() if pa.dot(pb) > 0.6 else Vector3.ZERO)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# perimeter skin
	for i in n:
		var j := (i + 1) % n
		var ni: Vector3 = vn[i] if vn[i] != Vector3.ZERO else en[i]
		var nj: Vector3 = vn[j] if vn[j] != Vector3.ZERO else en[i]
		var a0 := Vector3(-hx[i], pts[i].y, pts[i].x)
		var a1 := Vector3(hx[i], pts[i].y, pts[i].x)
		var b0 := Vector3(-hx[j], pts[j].y, pts[j].x)
		var b1 := Vector3(hx[j], pts[j].y, pts[j].x)
		var nl_i := (ni + Vector3(-round, 0, 0)).normalized()
		var nr_i := (ni + Vector3(round, 0, 0)).normalized()
		var nl_j := (nj + Vector3(-round, 0, 0)).normalized()
		var nr_j := (nj + Vector3(round, 0, 0)).normalized()
		_tri(st, [a0, a1, b1], [nl_i, nr_i, nr_j], en[i])
		_tri(st, [a0, b1, b0], [nl_i, nr_j, nl_j], en[i])
	# side caps
	var tris := Geometry2D.triangulate_polygon(pts)
	for sd: float in [-1.0, 1.0]:
		var side := Vector3(sd, lean, 0).normalized()
		for t in range(0, tris.size(), 3):
			var vs: Array = []
			var ns: Array = []
			for k in 3:
				var ix: int = tris[t + k]
				vs.append(Vector3(sd * hx[ix], pts[ix].y, pts[ix].x))
				var edge: Vector3 = vn[ix] if vn[ix] != Vector3.ZERO else en[ix]
				ns.append((side + edge * round * 0.6).normalized())
			_tri(st, vs, ns, Vector3(sd, 0, 0))
	return st.commit()


## Add a triangle facing `facing` (Godot draws clockwise faces as the front).
static func _tri(st: SurfaceTool, v: Array, nrm: Array, facing: Vector3) -> void:
	var order := [0, 1, 2]
	if (v[1] - v[0]).cross(v[2] - v[0]).dot(facing) > 0.0:
		order = [0, 2, 1]
	for k in order:
		st.set_normal(nrm[k])
		st.add_vertex(v[k])


## A flat strip from a to b, lying on the glass and facing outward on side sd.
static func _strut(st: SurfaceTool, a: Vector3, b: Vector3, width: float, thick: float, sd: float) -> void:
	var along := (b - a).normalized()
	var across := along.cross(Vector3(sd, 0, 0)).normalized()
	var out := across.cross(along).normalized()
	if out.x * sd < 0.0:
		out = -out
	var c := (a + b) * 0.5
	var basis := Basis(across * width, out * thick, along * a.distance_to(b))
	_box_xf(st, Transform3D(basis, c))


static func _box(st: SurfaceTool, c: Vector3, size: Vector3) -> void:
	_box_xf(st, Transform3D(Basis.from_scale(size), c))


## A unit cube transformed by xf, with flat faces.
static func _box_xf(st: SurfaceTool, xf: Transform3D) -> void:
	var faces := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	for f in faces:
		var nrm: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var q := [nrm * 0.5 - u * 0.5 - v * 0.5, nrm * 0.5 + u * 0.5 - v * 0.5, nrm * 0.5 + u * 0.5 + v * 0.5, nrm * 0.5 - u * 0.5 + v * 0.5]
		var w: Array = []
		for k in 4:
			w.append(xf * q[k])
		var wn := (xf.basis.inverse().transposed() * nrm).normalized()
		_tri(st, [w[0], w[1], w[2]], [wn, wn, wn], wn)
		_tri(st, [w[0], w[2], w[3]], [wn, wn, wn], wn)


## A capped cylinder lying along x.
static func _cyl_x(st: SurfaceTool, c: Vector3, rad: float, len: float, segs: int) -> void:
	for i in segs:
		var t0 := TAU * i / segs
		var t1 := TAU * (i + 1) / segs
		var d0 := Vector3(0, sin(t0), cos(t0))
		var d1 := Vector3(0, sin(t1), cos(t1))
		var l := Vector3(len * 0.5, 0, 0)
		var p0 := c + d0 * rad
		var p1 := c + d1 * rad
		_tri(st, [p0 - l, p0 + l, p1 + l], [d0, d0, d1], (d0 + d1) * 0.5)
		_tri(st, [p0 - l, p1 + l, p1 - l], [d0, d1, d1], (d0 + d1) * 0.5)
		_tri(st, [c + l, p0 + l, p1 + l], [Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT], Vector3.RIGHT)
		_tri(st, [c - l, p1 - l, p0 - l], [Vector3.LEFT, Vector3.LEFT, Vector3.LEFT], Vector3.LEFT)
