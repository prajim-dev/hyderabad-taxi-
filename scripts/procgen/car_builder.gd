class_name CarBuilder
## Builds unbranded cars from simple shapes with gouache paint. Each body type is
## inspired by a real Hyderabad street car without copying any brand.
## Returns a Node3D; wheel pivots are listed in meta "wheels" (FL, FR, RL, RR).

static func build(body: String, colors: Dictionary, wheel_radius := 0.34, wheelbase := 2.7, track := 1.6) -> Node3D:
	var root := Node3D.new()
	root.name = "CarVisual"
	var c_body := Color(colors.get("body", "#f2c230"))
	var c_top := Color(colors.get("top", "#26232e"))
	var c_trim := Color(colors.get("trim", "#dedad0"))
	var paint := Paint.gouache(c_body, 0.7)      # polished paint with a clear coat
	var top := Paint.gouache(c_top, 0.55)
	var trim := Paint.gouache(c_trim, 0.8)
	var dark := Paint.gouache(Color(0.12, 0.11, 0.14), 0.1)
	var glass := Paint.glass()
	var L := wheelbase + 1.3
	var W := track + 0.18
	var ride := wheel_radius + 0.08
	var shelled := CarShell.has(body)
	_contact_shadow(root, W, L)
	if shelled:
		var bw := W + (0.08 if body == "suv" else 0.0)
		var bl := L + (0.2 if body == "suv" else 0.0)
		var roof_y := CarShell.build(root, body, bw, bl, wheelbase, wheel_radius, ride, paint, top, trim, dark, glass)
		_details(root, body, bw, bl, ride, paint, trim, dark)
		match body:
			"classic":
				# chrome grille and a sun visor over the windscreen, like the old Hyderabad taxis
				Paint.part(root, Paint.box(Vector3(W * 0.42, 0.22, 0.05)), trim, Vector3(0, ride + 0.3, -L * 0.5 - 0.02))
				for k in 4:
					Paint.part(root, Paint.box(Vector3(W * 0.4, 0.015, 0.02)), dark, Vector3(0, ride + 0.22 + k * 0.05, -L * 0.5 - 0.05))
				_bumpers(root, trim, W, L, ride)
				_taxi_sign(root, roof_y + 0.09)
			"hatch", "sedan":
				_bumpers(root, dark if body == "hatch" else trim, W, L, ride)
				_taxi_sign(root, roof_y + 0.09)
			"coupe":
				# low duck-tail spoiler
				Paint.part(root, Paint.box(Vector3(W - 0.1, 0.04, 0.26)), top, Vector3(0, ride + 0.5, L * 0.5 - 0.14))
				for sd in [-1, 1]:
					Paint.part(root, Paint.box(Vector3(0.04, 0.07, 0.12)), top, Vector3(sd * W * 0.36, ride + 0.46, L * 0.5 - 0.14))
				_bumpers(root, dark, W, L, ride)
			"interceptor":
				for sd in [-1, 1]:
					Paint.part(root, Paint.box(Vector3(0.012, 0.1, L * 0.9)), trim, Vector3(sd * (CarShell.half_width(body, W, 0.3) + 0.008), ride + 0.3, 0))
				Paint.part(root, Paint.box(Vector3(W * 0.5, 0.05, 0.3)), top, Vector3(0, ride + CarShell.top_at(body, -L * 0.32, L) + 0.02, -L * 0.32))
				_bumpers(root, dark, W, L, ride)
				_police_kit(root, W, L, roof_y + 0.04, 0.05)
			"suv":
				for sd in [-1, 1]:
					Paint.part(root, Paint.box(Vector3(0.05, 0.05, bl * 0.5)), dark, Vector3(sd * W * 0.38, roof_y - 0.005, 0.1))
				Paint.part(root, Paint.box(Vector3(W * 0.7, 0.24, 0.05)), dark, Vector3(0, ride + 0.42, -bl * 0.5 - 0.02))
				_bumpers(root, dark, bw, bl, ride)
			"police_jeep":
				for sd in [-1, 1]:
					Paint.part(root, Paint.box(Vector3(0.012, 0.14, L * 0.94)), trim, Vector3(sd * (CarShell.half_width(body, W, 0.52) + 0.008), ride + 0.52, 0))
				Paint.part(root, Paint.box(Vector3(W * 0.8, 0.32, 0.06)), dark, Vector3(0, ride + 0.42, -L * 0.5 - 0.03))
				Paint.part(root, Paint.cyl(0.38, 0.38, 0.22, 12), dark, Vector3(0, ride + 0.72, L * 0.5 + 0.12), Vector3(PI / 2, 0, 0))
				_police_kit(root, W, L, roof_y, 0.1)
	match body:
		"auto":
			# Three-wheeled auto-rickshaw: yellow canopy, green body.
			Paint.part(root, Paint.box(Vector3(1.3, 0.5, 2.4)), paint, Vector3(0, ride + 0.2, 0))
			Paint.part(root, Paint.box(Vector3(1.32, 0.9, 1.6)), top, Vector3(0, ride + 1.05, 0.3))
			Paint.part(root, Paint.box(Vector3(1.0, 0.6, 0.06)), glass, Vector3(0, ride + 0.85, -0.55))
		"bus":
			Paint.part(root, Paint.box(Vector3(2.5, 2.6, 10.5)), paint, Vector3(0, ride + 1.4, 0))
			Paint.part(root, Paint.box(Vector3(2.52, 0.8, 9.6)), glass, Vector3(0, ride + 2.0, 0.2))
			Paint.part(root, Paint.box(Vector3(2.52, 0.3, 10.5)), top, Vector3(0, ride + 0.4, 0))
		"truck":
			Paint.part(root, Paint.box(Vector3(2.3, 1.6, 2.0)), paint, Vector3(0, ride + 0.9, -2.4))
			Paint.part(root, Paint.box(Vector3(2.32, 0.6, 0.05)), glass, Vector3(0, ride + 1.3, -3.41))
			Paint.part(root, Paint.box(Vector3(2.4, 2.0, 4.6)), top, Vector3(0, ride + 1.1, 0.9))
		"van":
			# Small boxy minivan with sliding door seams, a city workhorse.
			Paint.part(root, Paint.box(Vector3(W - 0.1, 1.3, L)), paint, Vector3(0, ride + 0.65, 0))
			Paint.part(root, Paint.box(Vector3(W - 0.08, 0.5, L * 0.82)), glass, Vector3(0, ride + 1.0, 0.1))
			Paint.part(root, Paint.box(Vector3(W - 0.04, 0.5, 0.05)), glass, Vector3(0, ride + 1.0, -L * 0.5 - 0.01))
			Paint.part(root, Paint.box(Vector3(W - 0.06, 0.04, L)), trim, Vector3(0, ride + 0.55, 0))
			_bumpers(root, dark, W - 0.1, L, ride)
		"pickup":
			# Mini load carrier: a small cab and an open bed with a tarp.
			Paint.part(root, Paint.box(Vector3(W - 0.1, 1.15, 1.3)), paint, Vector3(0, ride + 0.62, -L * 0.5 + 0.65))
			Paint.part(root, Paint.box(Vector3(W - 0.08, 0.45, 0.05)), glass, Vector3(0, ride + 0.95, -L * 0.5 - 0.01))
			Paint.part(root, Paint.box(Vector3(W, 0.35, L - 1.3)), trim, Vector3(0, ride + 0.3, 0.65))
			Paint.part(root, Paint.box(Vector3(W - 0.1, 0.5, L - 1.45)), top, Vector3(0, ride + 0.62, 0.7))
		"bike":
			# A motorbike with its rider: helmet, shirt, a pillion now and then.
			Paint.part(root, Paint.box(Vector3(0.22, 0.32, 1.3)), paint, Vector3(0, ride + 0.25, 0))
			Paint.part(root, Paint.box(Vector3(0.3, 0.1, 0.6)), dark, Vector3(0, ride + 0.45, 0.2))
			Paint.part(root, Paint.cyl(0.02, 0.02, 0.6, 5), trim, Vector3(0, ride + 0.75, -0.45), Vector3(0, 0, PI / 2))
			var shirt := Paint.gouache(c_top, 0.2)
			Paint.part(root, Paint.cyl(0.17, 0.19, 0.55, 8), shirt, Vector3(0, ride + 0.82, 0.15), Vector3(-0.25, 0, 0))
			Paint.part(root, Paint.sphere(0.15, 0.3, 8), Paint.gouache(c_trim, 0.5), Vector3(0, ride + 1.25, 0.05))
			for sd in [-1, 1]:
				Paint.part(root, Paint.cyl(0.05, 0.05, 0.5, 5), shirt, Vector3(sd * 0.2, ride + 0.88, -0.15), Vector3(1.1, 0, 0))
				Paint.part(root, Paint.cyl(0.06, 0.06, 0.5, 5), dark, Vector3(sd * 0.15, ride + 0.42, -0.05), Vector3(1.3, 0, 0))
		_:
			Paint.part(root, Paint.box(Vector3(W, 0.6, L)), paint, Vector3(0, ride + 0.3, 0))
	# lights
	var head := Paint.glow(Color(1.0, 0.95, 0.8), 1.5)
	var tail := Paint.glow(Color(0.9, 0.12, 0.1), 1.5)
	var hw := W * 0.36 if body != "bus" and body != "truck" else 0.95
	var front_z := -L * 0.5 if body != "bus" else -5.25
	var back_z := L * 0.5 if body != "bus" else 5.25
	if body == "truck":
		front_z = -3.42
		back_z = 3.2
	if body == "auto":
		Paint.part(root, Paint.sphere(0.12), head, Vector3(0, ride + 0.5, -1.22))
	elif body == "bike":
		Paint.part(root, Paint.sphere(0.09), head, Vector3(0, ride + 0.6, -0.68))
		Paint.part(root, Paint.box(Vector3(0.12, 0.06, 0.04)), tail, Vector3(0, ride + 0.45, 0.66))
	elif shelled:
		# lamps sit in the nose and tail, shaped to the body: round on the classic,
		# swept-back slim units on the modern cars, with an amber indicator beside
		var sp: Dictionary = CarShell.SPECS[body]
		var bl := L + (0.2 if body == "suv" else 0.0)
		var ny: float = ride + float(sp.nose) - 0.1
		var ty: float = ride + float(sp.deck) - 0.16
		var amber := Paint.glow(Color(1.0, 0.6, 0.15), 1.2)
		for s in [-1, 1]:
			if body == "classic":
				Paint.part(root, Paint.cyl(0.11, 0.11, 0.06, 14), head, Vector3(s * hw, ny, -bl * 0.5 - 0.01), Vector3(PI / 2, 0, 0))
				Paint.part(root, Paint.cyl(0.13, 0.13, 0.04, 14), trim, Vector3(s * hw, ny, -bl * 0.5 + 0.01), Vector3(PI / 2, 0, 0))
			else:
				var hl := Paint.part(root, Paint.box(Vector3(0.34, 0.09, 0.06)), head, Vector3(s * W * 0.33, ny + 0.02, -bl * 0.5 + 0.01))
				hl.rotation.y = s * -0.12
			Paint.part(root, Paint.box(Vector3(0.08, 0.05, 0.04)), amber, Vector3(s * W * 0.44, ny - 0.07, -bl * 0.5 - 0.005))
			var tl := Paint.part(root, Paint.box(Vector3(0.3, 0.1, 0.05)), tail, Vector3(s * W * 0.36, ty, bl * 0.5 + 0.005))
			tl.rotation.y = s * 0.1
	else:
		for s in [-1, 1]:
			Paint.part(root, Paint.box(Vector3(0.3, 0.12, 0.05)), head, Vector3(s * hw, ride + 0.38, front_z - 0.01))
			Paint.part(root, Paint.box(Vector3(0.25, 0.12, 0.05)), tail, Vector3(s * hw, ride + 0.4, back_z + 0.01))
	root.set_meta("wheels", _wheels(root, body, wheel_radius, wheelbase, track, dark, trim))
	return root


## Garage add-ons bolted onto the taxi: bull bar, roof carrier with a suitcase,
## amber fog lamps, chrome air horns, a dashboard garland.
static func add_extras(root: Node3D, extras: Array, body: String, wheel_radius: float, wheelbase: float, track: float) -> void:
	var L := wheelbase + 1.3
	var W := track + 0.18
	var ride := wheel_radius + 0.08
	var roof0 := CarShell.roof_top(body, ride)
	# the carrier rides above the taxi sign
	var roof: float = roof0 + (0.16 if body in ["classic", "hatch", "sedan"] else 0.0)
	var dark := Paint.gouache(Color("#1d1a24"), 0.6)
	var chrome := Paint.gouache(Color("#dedad0"), 0.9)
	for id in extras:
		match id:
			"bull_bar":
				for s in [-1, 1]:
					Paint.part(root, Paint.cyl(0.04, 0.04, 0.55, 6), dark, Vector3(s * W * 0.3, ride + 0.35, -L * 0.5 - 0.16))
				Paint.part(root, Paint.cyl(0.035, 0.035, W * 0.75, 6), dark, Vector3(0, ride + 0.6, -L * 0.5 - 0.16), Vector3(0, 0, PI / 2))
				Paint.part(root, Paint.cyl(0.035, 0.035, W * 0.75, 6), dark, Vector3(0, ride + 0.22, -L * 0.5 - 0.18), Vector3(0, 0, PI / 2))
			"roof_carrier":
				for s in [-1, 1]:
					Paint.part(root, Paint.box(Vector3(0.05, 0.05, L * 0.42)), dark, Vector3(s * W * 0.38, roof + 0.12, 0.05))
				for z in [-0.35, 0.0, 0.35]:
					Paint.part(root, Paint.box(Vector3(W * 0.8, 0.04, 0.05)), dark, Vector3(0, roof + 0.14, z * L * 0.4 + 0.05))
				Paint.part(root, Paint.box(Vector3(W * 0.5, 0.3, 0.6)), Paint.gouache(Color("#8a2f2f"), 0.3), Vector3(0.05, roof + 0.32, 0.2))
				Paint.part(root, Paint.box(Vector3(W * 0.52, 0.04, 0.08)), Paint.gouache(Color("#f2c230"), 0.4), Vector3(0.05, roof + 0.48, 0.2))
			"fog_lamps":
				for s in [-1, 1]:
					Paint.part(root, Paint.sphere(0.09, 0.12, 8), Paint.glow(Color(1.0, 0.7, 0.2), 2.5), Vector3(s * W * 0.28, ride + 0.18, -L * 0.5 - 0.05))
			"air_horn":
				for s in [-1, 1]:
					Paint.part(root, Paint.cyl(0.07, 0.025, 0.42, 8), chrome, Vector3(s * 0.16, roof0 + 0.05, -L * 0.12), Vector3(PI / 2, 0, 0))
			"taxi_led":
				# a glowing roof sign, brighter than the stock one
				Paint.part(root, Paint.box(Vector3(0.62, 0.2, 0.16)), Paint.glow(Color(1.0, 0.85, 0.35), 3.0), Vector3(0, roof0 + 0.14, 0.05))
			"underglow":
				for s in [-1, 1]:
					Paint.part(root, Paint.box(Vector3(0.04, 0.03, L * 0.7)), Paint.glow(Color(1.0, 0.55, 0.15), 4.0), Vector3(s * W * 0.42, ride - 0.12, 0))
				var glow := OmniLight3D.new()
				glow.light_color = Color(1.0, 0.55, 0.2)
				glow.light_energy = 1.6
				glow.omni_range = 2.6
				glow.position = Vector3(0, 0.15, 0)
				root.add_child(glow)
			"chrome_kit":
				Paint.part(root, Paint.box(Vector3(W * 0.98, 0.1, 0.1)), chrome, Vector3(0, ride + 0.16, -L * 0.5 - 0.04))
				Paint.part(root, Paint.box(Vector3(W * 0.98, 0.1, 0.1)), chrome, Vector3(0, ride + 0.16, L * 0.5 + 0.04))
				for s in [-1, 1]:
					Paint.part(root, Paint.box(Vector3(0.03, 0.04, L * 0.8)), chrome, Vector3(s * (W * 0.5 + 0.01), ride + 0.42, 0))
					Paint.part(root, Paint.box(Vector3(0.14, 0.09, 0.05)), chrome, Vector3(s * (W * 0.5 + 0.07), roof0 - 0.3, -L * 0.16))
			"dash_charm":
				Paint.part(root, Paint.sphere(0.05, -1.0, 6), Paint.gouache(Color("#f4f1ea"), 0.4), Vector3(0, roof0 - 0.42, -L * 0.12))
				Paint.part(root, Paint.sphere(0.04, -1.0, 6), Paint.gouache(Color("#e8513a"), 0.4), Vector3(0.06, roof0 - 0.48, -L * 0.12))


## Livery decals painted over the body: checks, stripes, flames, kites, gold
## trim or hazard bands. Thin painted boxes just proud of the panels, so they
## cost a handful of extra meshes and read clearly from the chase camera.
static func add_livery(root: Node3D, id: String, colors: Dictionary, body: String, wheel_radius: float, wheelbase: float, track: float) -> void:
	if id == "" or id == "none" or not body in ["classic", "hatch", "sedan", "coupe"]:
		return
	var L := wheelbase + 1.3
	var W := track + 0.18
	var ride := wheel_radius + 0.08
	var sp: Dictionary = CarShell.SPECS[body]
	var roof_y := CarShell.roof_top(body, ride)
	var waist := ride + (0.3 if body != "coupe" else 0.22)
	var xs := CarShell.half_width(body, W, waist - ride) + 0.008
	var zs: float = float(sp.scuttle) * L
	var zr: float = float(sp.rear) * L
	var za: float = float(sp.a) * L
	var zc: float = float(sp.c) * L
	var crown: float = sp.crown
	var bonnet := _top_points(body, -L * 0.5 + 0.14, zs - 0.06, L, ride)
	var boot := _top_points(body, zr + 0.06, L * 0.5 - 0.14, L, ride)
	var roof_line := [Vector2(za + 0.08, roof_y - 0.02), Vector2(lerpf(za, zc, 0.5), roof_y + crown * 0.6), Vector2(zc - 0.08, roof_y - 0.02)]
	var body_col := Color(colors.get("body", "#f2c230"))
	var black := Paint.gouache(Color("#1d1a24"), 0.3)
	var white := Paint.gouache(Color("#f4f1ea"), 0.3)
	var node := Node3D.new()
	node.name = "Livery"
	root.add_child(node)
	match id:
		"checker":
			var n := int(L * 0.8 / 0.13)
			for i in n:
				var z := -L * 0.4 + (i + 0.5) * L * 0.8 / n
				for row in 2:
					var m := black if (i + row) % 2 == 0 else white
					for sd: float in [-1.0, 1.0]:
						Paint.part(node, Paint.box(Vector3(0.01, 0.12, L * 0.8 / n)), m, Vector3(sd * xs, waist + 0.06 + row * 0.12, z))
		"stripes":
			var stripe := Paint.gouache(Color("#f4f1ea") if body_col.get_luminance() < 0.5 else Color("#1d1a24"), 0.3)
			for sx: float in [-0.17, 0.17]:
				_lay(node, stripe, sx, bonnet, 0.16)
				_lay(node, stripe, sx, boot, 0.16)
				_lay(node, stripe, sx, roof_line, 0.16)
		"flames":
			var cols := [Paint.gouache(Color("#e8513a"), 0.4), Paint.gouache(Color("#f28a2a"), 0.4), Paint.gouache(Color("#f2c230"), 0.4)]
			for k in 5:
				var len := L * (0.42 - k * 0.05)
				var y := waist - 0.05 + k * 0.06
				for sd: float in [-1.0, 1.0]:
					var mi := Paint.part(node, Paint.box(Vector3(0.01, 0.07, len)), cols[k % 3], Vector3(sd * xs, y, -L * 0.5 + len * 0.5 + 0.1))
					mi.rotation.x = -0.12 + k * 0.05
		"kites":
			var kc := [Color("#e8513a"), Color("#3e6fc4"), Color("#4f9d4a"), Color("#c9408f"), Color("#f2c230")]
			for k in 4:
				for sd: float in [-1.0, 1.0]:
					var mi := Paint.part(node, Paint.box(Vector3(0.01, 0.2, 0.2)), Paint.gouache(kc[(k + int(sd > 0)) % kc.size()], 0.4), Vector3(sd * xs, waist + 0.05 + (k % 2) * 0.12, -L * 0.3 + k * L * 0.2))
					mi.rotation.x = PI * 0.25
					Paint.part(node, Paint.box(Vector3(0.01, 0.16, 0.012)), black, Vector3(sd * xs, waist - 0.1 + (k % 2) * 0.12, -L * 0.3 + k * L * 0.2))
		"nizami":
			var gold := Paint.gouache(Color("#d4a640"), 0.7)
			for sd: float in [-1.0, 1.0]:
				Paint.part(node, Paint.box(Vector3(0.01, 0.025, L * 0.9)), gold, Vector3(sd * xs, waist + 0.2, 0))
				Paint.part(node, Paint.box(Vector3(0.01, 0.015, L * 0.9)), gold, Vector3(sd * xs, waist - 0.05, 0))
				for k in 7:
					var z := -L * 0.36 + k * L * 0.12
					Paint.part(node, Paint.sphere(0.05, 0.1, 6), gold, Vector3(sd * xs, waist + 0.08, z), Vector3.ZERO, Vector3(0.2, 1.4, 1.0))
			Paint.part(node, Paint.box(Vector3(W * 0.7, 0.012, 0.03)), gold, Vector3(0, ride + CarShell.top_at(body, -L * 0.3, L) + 0.008, -L * 0.3))
		"rush":
			var yel := Paint.gouache(Color("#f2c230"), 0.4)
			for k in 6:
				for sd: float in [-1.0, 1.0]:
					var mi := Paint.part(node, Paint.box(Vector3(0.01, 0.42, 0.11)), yel if k % 2 == 0 else black, Vector3(sd * xs, waist + 0.08, L * 0.18 + k * 0.13))
					mi.rotation.x = 0.6


## Points along the top of the bonnet or boot between z0 and z1.
static func _top_points(body: String, z0: float, z1: float, L: float, ride: float) -> Array:
	var out := []
	if z1 - z0 < 0.2:
		return out
	for k in 6:
		var z := lerpf(z0, z1, k / 5.0)
		out.append(Vector2(z, ride + CarShell.top_at(body, z, L)))
	return out


## Lay a thin painted strip along a line of (z, y) points, hugging the curve.
static func _lay(node: Node3D, mat: Material, x: float, pts: Array, width: float) -> void:
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var d := b - a
		var mi := Paint.part(node, Paint.box(Vector3(width, 0.012, d.length() + 0.01)), mat, Vector3(x, (a.y + b.y) * 0.5 + 0.008, (a.x + b.x) * 0.5))
		mi.rotation.x = -atan2(d.y, d.x)


## Yellow commercial number plates, front and back, as Hyderabad taxis carry.
static func add_plates(root: Node3D, body: String, wheel_radius: float, wheelbase: float, track: float) -> void:
	if not body in ["classic", "hatch", "sedan", "coupe"]:
		return
	var L := wheelbase + 1.3
	var ride := wheel_radius + 0.08
	var plate := Paint.gouache(Color("#f2c230"), 0.5)
	for sd: float in [-1.0, 1.0]:
		var z := sd * (L * 0.5 + 0.03)
		Paint.part(root, Paint.box(Vector3(0.5, 0.12, 0.012)), plate, Vector3(0, ride + 0.2, z))
		var l := Label3D.new()
		l.text = "TS 09 UA 1591"
		l.font_size = 32
		l.pixel_size = 0.0026
		l.modulate = Color("#1d1a24")
		l.outline_size = 0
		l.position = Vector3(0, ride + 0.2, z + sd * 0.008)
		l.rotation.y = 0.0 if sd > 0.0 else PI
		root.add_child(l)


## Light bar (red and blue halves the police script flashes) and POLICE lettering.
static func _police_kit(root: Node3D, W: float, L: float, roof_y: float, z: float) -> void:
	Paint.part(root, Paint.box(Vector3(W * 0.7, 0.08, 0.3)), Paint.gouache(Color("#1d1a24"), 0.4), Vector3(0, roof_y, z))
	var red := Paint.part(root, Paint.box(Vector3(W * 0.33, 0.13, 0.26)), Paint.glow(Color(1.0, 0.12, 0.1), 3.0), Vector3(-W * 0.18, roof_y + 0.1, z))
	red.name = "LightRed"
	var blue := Paint.part(root, Paint.box(Vector3(W * 0.33, 0.13, 0.26)), Paint.glow(Color(0.15, 0.35, 1.0), 3.0), Vector3(W * 0.18, roof_y + 0.1, z))
	blue.name = "LightBlue"
	for s in [-1, 1]:
		var l := Label3D.new()
		l.text = "POLICE"
		l.font_size = 64
		l.pixel_size = 0.004
		l.modulate = Color("#2f4f7a")
		l.outline_size = 0
		l.position = Vector3(s * (W * 0.5 + 0.02), roof_y - 0.9, 0.1)
		l.rotation.y = s * PI * 0.5
		root.add_child(l)
	var f := Label3D.new()
	f.text = "POLICE"
	f.font_size = 48
	f.pixel_size = 0.004
	f.modulate = Color("#2f4f7a")
	f.position = Vector3(0, roof_y - 0.85, -L * 0.5 - 0.04)
	f.rotation.y = PI
	root.add_child(f)


static func _bumpers(root: Node3D, mat: Material, W: float, L: float, ride: float) -> void:
	Paint.part(root, Paint.box(Vector3(W + 0.06, 0.16, 0.14)), mat, Vector3(0, ride + 0.05, -L * 0.5 - 0.04))
	Paint.part(root, Paint.box(Vector3(W + 0.06, 0.16, 0.14)), mat, Vector3(0, ride + 0.05, L * 0.5 + 0.04))


static func _taxi_sign(root: Node3D, y: float) -> void:
	Paint.part(root, Paint.box(Vector3(0.62, 0.16, 0.24)), Paint.glow(Color(1.0, 0.85, 0.35), 1.2), Vector3(0, y, 0))


static func _wheels(root: Node3D, body: String, r: float, wb: float, tr: float, tyre: Material, hub: Material) -> Array:
	var out := []
	var spots := []
	if body == "auto":
		spots = [Vector3(0, r, -1.0), Vector3(-0.6, r, 0.7), Vector3(0.6, r, 0.7)]
	elif body == "bike":
		spots = [Vector3(0, r, -0.62), Vector3(0, r, 0.62)]
	elif body == "bus":
		spots = [Vector3(-1.1, r, -3.6), Vector3(1.1, r, -3.6), Vector3(-1.1, r, 3.4), Vector3(1.1, r, 3.4)]
	elif body == "truck":
		spots = [Vector3(-1.05, r, -2.4), Vector3(1.05, r, -2.4), Vector3(-1.05, r, 2.0), Vector3(1.05, r, 2.0)]
	else:
		spots = [Vector3(-tr * 0.5, r, -wb * 0.5), Vector3(tr * 0.5, r, -wb * 0.5), Vector3(-tr * 0.5, r, wb * 0.5), Vector3(tr * 0.5, r, wb * 0.5)]
	for p in spots:
		var pivot := Node3D.new()
		pivot.position = p
		root.add_child(pivot)
		var spin := Node3D.new()
		spin.name = "Spin"
		pivot.add_child(spin)
		Paint.part(spin, Paint.cyl(r, r, 0.1 if body == "bike" else 0.24, 14), tyre, Vector3.ZERO, Vector3(0, 0, PI / 2))
		if body != "bike" and body != "auto":
			# a dark wheel well behind bright five-spoke rims
			Paint.part(spin, Paint.cyl(r * 0.55, r * 0.55, 0.26, 10), tyre, Vector3.ZERO, Vector3(0, 0, PI / 2))
			Paint.part(spin, _rim(r), hub, Vector3.ZERO)
		else:
			Paint.part(spin, Paint.cyl(r * 0.55, r * 0.55, 0.26, 10), hub, Vector3.ZERO, Vector3(0, 0, PI / 2))
		out.append(pivot)
	return out


static var _detail_cache := {}
static var _rim_cache := {}


## Door shut-lines, handles, wing mirrors and wipers. Built once per body size
## and merged into three meshes (paint, chrome, black), so the detail costs
## three draws a car however many pieces it has.
static func _details(root: Node3D, body: String, W: float, L: float, ride: float, paint: Material, trim: Material, dark: Material) -> void:
	var key := "%s_%.2f_%.2f" % [body, W, L]
	if not _detail_cache.has(key):
		_detail_cache[key] = _make_details(body, W, L)
	var d: Dictionary = _detail_cache[key]
	Paint.part(root, d.paint, paint, Vector3(0, ride, 0))
	Paint.part(root, d.trim, trim, Vector3(0, ride, 0))
	Paint.part(root, d.dark, dark, Vector3(0, ride, 0))


static func _make_details(body: String, W: float, L: float) -> Dictionary:
	var sp: Dictionary = CarShell.SPECS[body]
	var hood: float = sp.hood
	var belt := hood + 0.02
	var z_ws := float(sp.scuttle) * L
	var z_c := float(sp.c) * L
	var seams := [z_ws + 0.04, (z_ws + z_c) * 0.5, z_c + 0.06]
	if body in ["coupe", "hatch"]:
		seams = [z_ws + 0.04, z_c * 0.6 + 0.08]
	var st_p := SurfaceTool.new()
	var st_t := SurfaceTool.new()
	var st_d := SurfaceTool.new()
	for st in [st_p, st_t, st_d]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sd in [-1.0, 1.0]:
		# shut-lines from the sill up to the waist
		var y0 := 0.12
		var yc := (y0 + belt) * 0.5
		for z in seams:
			var x: float = sd * (CarShell.half_width(body, W, yc) + 0.002)
			_add_box(st_d, Vector3(x, yc, float(z)), Vector3(0.012, belt - y0 - 0.04, 0.014))
		# door handles just behind each front shut-line
		for i in seams.size() - 1:
			var hy := belt - 0.09
			_add_box(st_t, Vector3(sd * (CarShell.half_width(body, W, hy) + 0.01), hy, float(seams[i + 1]) - 0.17), Vector3(0.025, 0.035, 0.13))
		# wing mirror on a short stalk, black glass facing back
		var mx: float = sd * (CarShell.half_width(body, W, belt) + 0.12)
		var mz := z_ws + 0.12
		_add_box(st_p, Vector3(mx, belt + 0.07, mz), Vector3(0.17, 0.11, 0.08))
		_add_box(st_d, Vector3(mx - sd * 0.08, belt + 0.03, mz + 0.01), Vector3(0.1, 0.03, 0.04))
		_add_box(st_d, Vector3(mx, belt + 0.07, mz + 0.045), Vector3(0.14, 0.085, 0.012))
		# wipers parked at the base of the windscreen
		var wy := CarShell.top_at(body, z_ws - 0.05, L) + 0.02
		_add_box(st_d, Vector3(sd * 0.25, wy, z_ws - 0.05), Vector3(0.46, 0.015, 0.025), sd * 0.12)
	return {"paint": st_p.commit(), "trim": st_t.commit(), "dark": st_d.commit()}


static func _add_box(st: SurfaceTool, c: Vector3, size: Vector3, yaw := 0.0) -> void:
	st.append_from(Paint.box(size), 0, Transform3D(Basis(Vector3.UP, yaw), c))


## Five-spoke wheel faces on both sides of a tyre, one merged mesh per size.
static func _rim(r: float) -> Mesh:
	var key := snappedf(r, 0.01)
	if _rim_cache.has(key):
		return _rim_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		for k in 5:
			var ang := k * TAU / 5.0
			var b := Basis(Vector3.RIGHT, ang)
			st.append_from(Paint.box(Vector3(0.02, r * 0.42, 0.05)), 0, Transform3D(b, Vector3(side * 0.136, 0, 0) + b.y * r * 0.3))
		# a rim lip around the spokes
		st.append_from(Paint.cyl(r * 0.6, r * 0.6, 0.012, 16), 0, Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(side * 0.131, 0, 0)))
	var m := st.commit()
	_rim_cache[key] = m
	return m


static var _shadow_mat: StandardMaterial3D

## A soft dark patch on the road under the car. Real shadows come from the sun,
## but this grounds the car in overcast light, at night and on low settings.
static func _contact_shadow(root: Node3D, W: float, L: float) -> void:
	if _shadow_mat == null:
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 0.62))
		g.add_point(0.55, Color(0, 0, 0, 0.35))
		g.set_color(g.get_point_count() - 1, Color(0, 0, 0, 0.0))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_mat.albedo_texture = tex
		_shadow_mat.albedo_color = Color.WHITE
		_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_shadow_mat.render_priority = -1
	var q := PlaneMesh.new()
	q.size = Vector2(W + 0.5, L + 0.6)
	var mi := MeshInstance3D.new()
	mi.name = "ContactShadow"
	mi.mesh = q
	mi.material_override = _shadow_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0.035, 0)
	root.add_child(mi)
