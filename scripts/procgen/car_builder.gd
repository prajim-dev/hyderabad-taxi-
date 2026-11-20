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
	var paint := Paint.gouache(c_body, 0.35)
	var top := Paint.gouache(c_top, 0.2)
	var trim := Paint.gouache(c_trim, 0.5)
	var dark := Paint.gouache(Color(0.12, 0.11, 0.14), 0.1)
	var glass := Paint.glass()
	var L := wheelbase + 1.3
	var W := track + 0.18
	var ride := wheel_radius + 0.08
	match body:
		"classic":
			# Rounded 1950s-style taxi: tall cabin, domed roof, long bonnet, chrome grille.
			Paint.part(root, Paint.box(Vector3(W, 0.62, L)), paint, Vector3(0, ride + 0.28, 0))
			Paint.part(root, Paint.cyl(W * 0.5, W * 0.5, L * 0.98, 20), paint, Vector3(0, ride + 0.55, 0), Vector3(PI / 2, 0, 0), Vector3(1, 1, 0.22))
			Paint.part(root, Paint.box(Vector3(W - 0.12, 0.62, L * 0.48)), glass, Vector3(0, ride + 0.92, -0.1))
			Paint.part(root, Paint.box(Vector3(W - 0.08, 0.1, L * 0.46)), top, Vector3(0, ride + 1.25, -0.1))
			Paint.part(root, Paint.sphere(W * 0.5, 0.36), top, Vector3(0, ride + 1.28, -0.1), Vector3.ZERO, Vector3(1, 1, 1.5))
			Paint.part(root, Paint.box(Vector3(W * 0.7, 0.3, 0.06)), trim, Vector3(0, ride + 0.32, -L * 0.5 - 0.02))
			_bumpers(root, trim, W, L, ride)
			_taxi_sign(root, ride + 1.48)
		"hatch":
			Paint.part(root, Paint.box(Vector3(W, 0.55, L)), paint, Vector3(0, ride + 0.25, 0))
			Paint.part(root, Paint.box(Vector3(W - 0.1, 0.55, L * 0.6)), glass, Vector3(0, ride + 0.8, 0.25))
			Paint.part(root, Paint.box(Vector3(W - 0.06, 0.08, L * 0.58)), top, Vector3(0, ride + 1.1, 0.25))
			_bumpers(root, dark, W, L, ride)
			_taxi_sign(root, ride + 1.25)
		"sedan":
			Paint.part(root, Paint.box(Vector3(W, 0.55, L)), paint, Vector3(0, ride + 0.25, 0))
			Paint.part(root, Paint.box(Vector3(W - 0.12, 0.5, L * 0.45)), glass, Vector3(0, ride + 0.77, 0.05))
			Paint.part(root, Paint.box(Vector3(W - 0.1, 0.08, L * 0.42)), top, Vector3(0, ride + 1.05, 0.05))
			_bumpers(root, trim, W, L, ride)
			_taxi_sign(root, ride + 1.2)
		"coupe":
			Paint.part(root, Paint.box(Vector3(W, 0.45, L)), paint, Vector3(0, ride + 0.2, 0))
			Paint.part(root, Paint.prism(Vector3(W - 0.1, 0.45, L * 0.5)), glass, Vector3(0, ride + 0.65, 0.2), Vector3(0, 0, 0))
			Paint.part(root, Paint.box(Vector3(W + 0.1, 0.06, 0.35)), top, Vector3(0, ride + 0.62, L * 0.5 - 0.1))
			_bumpers(root, dark, W, L, ride)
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
		"police_jeep":
			# Tall, boxy white patrol SUV: flat roof, upright glass, a blue waist band.
			Paint.part(root, Paint.box(Vector3(W, 0.75, L)), paint, Vector3(0, ride + 0.35, 0))
			Paint.part(root, Paint.box(Vector3(W - 0.06, 0.7, L * 0.68)), glass, Vector3(0, ride + 1.05, 0.25))
			Paint.part(root, Paint.box(Vector3(W - 0.02, 0.1, L * 0.7)), top, Vector3(0, ride + 1.43, 0.25))
			Paint.part(root, Paint.box(Vector3(W + 0.02, 0.14, L * 0.98)), trim, Vector3(0, ride + 0.55, 0))
			Paint.part(root, Paint.box(Vector3(W * 0.8, 0.35, 0.08)), dark, Vector3(0, ride + 0.4, -L * 0.5 - 0.03))
			Paint.part(root, Paint.cyl(0.38, 0.38, 0.22, 12), dark, Vector3(0, ride + 0.75, L * 0.5 + 0.12), Vector3(PI / 2, 0, 0))
			_police_kit(root, W, L, ride + 1.48, 0.1)
		"interceptor":
			Paint.part(root, Paint.box(Vector3(W, 0.52, L)), paint, Vector3(0, ride + 0.24, 0))
			Paint.part(root, Paint.box(Vector3(W - 0.12, 0.46, L * 0.45)), glass, Vector3(0, ride + 0.72, 0.05))
			Paint.part(root, Paint.box(Vector3(W - 0.1, 0.08, L * 0.42)), paint, Vector3(0, ride + 0.98, 0.05))
			Paint.part(root, Paint.box(Vector3(W + 0.02, 0.12, L * 0.98)), trim, Vector3(0, ride + 0.38, 0))
			Paint.part(root, Paint.box(Vector3(W * 0.6, 0.06, 0.4)), top, Vector3(0, ride + 0.55, L * 0.5 - 0.2))
			_bumpers(root, dark, W, L, ride)
			_police_kit(root, W, L, ride + 1.04, 0.05)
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
	else:
		for s in [-1, 1]:
			Paint.part(root, Paint.sphere(0.12) if body == "classic" else Paint.box(Vector3(0.3, 0.12, 0.05)), head, Vector3(s * hw, ride + 0.38, front_z - 0.01))
			Paint.part(root, Paint.box(Vector3(0.25, 0.12, 0.05)), tail, Vector3(s * hw, ride + 0.4, back_z + 0.01))
	root.set_meta("wheels", _wheels(root, body, wheel_radius, wheelbase, track, dark, trim))
	return root


## Garage add-ons bolted onto the taxi: bull bar, roof carrier with a suitcase,
## amber fog lamps, chrome air horns, a dashboard garland.
static func add_extras(root: Node3D, extras: Array, body: String, wheel_radius: float, wheelbase: float, track: float) -> void:
	var L := wheelbase + 1.3
	var W := track + 0.18
	var ride := wheel_radius + 0.08
	var roof: float = {"classic": ride + 1.52, "hatch": ride + 1.15, "sedan": ride + 1.1, "coupe": ride + 0.9}.get(body, ride + 1.2)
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
					Paint.part(root, Paint.cyl(0.07, 0.025, 0.42, 8), chrome, Vector3(s * 0.16, roof + 0.07, -L * 0.18), Vector3(PI / 2, 0, 0))
			"dash_charm":
				Paint.part(root, Paint.sphere(0.05, -1.0, 6), Paint.gouache(Color("#f4f1ea"), 0.4), Vector3(0, roof - 0.42, -L * 0.18))
				Paint.part(root, Paint.sphere(0.04, -1.0, 6), Paint.gouache(Color("#e8513a"), 0.4), Vector3(0.06, roof - 0.48, -L * 0.18))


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
		Paint.part(spin, Paint.cyl(r, r, 0.24, 14), tyre, Vector3.ZERO, Vector3(0, 0, PI / 2))
		Paint.part(spin, Paint.cyl(r * 0.55, r * 0.55, 0.26, 10), hub, Vector3.ZERO, Vector3(0, 0, PI / 2))
		out.append(pivot)
	return out
