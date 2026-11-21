class_name ServicePoint
extends Area3D
## A drive-in pad: fuel station, food stall, garage, home, hospital or safe
## house. Stop on it and press interact; the player never leaves the car.

signal entered_pad(sp: ServicePoint)
signal exited_pad(sp: ServicePoint)

var info := {}

const COLORS := {"fuel": "#e8513a", "food": "#f2c230", "garage": "#3e6fc4", "home": "#4f9d4a", "hospital": "#f4f4f4", "safehouse": "#8a5ac4"}
const ICONS := {"fuel": "⛽", "food": "☕", "garage": "🔧", "home": "🏠", "hospital": "✚", "safehouse": "🛡"}


func setup(service: Dictionary) -> void:
	info = service
	name = "Service_%s" % service.name.validate_node_name()
	position = service.pos
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 6.0
	shape.height = 4.0
	cs.shape = shape
	cs.position.y = 2.0
	add_child(cs)
	var col := Color(COLORS.get(service.type, "#ffffff"))
	# glowing pad ring
	var ring := Paint.part(self, Paint.cyl(6.0, 6.0, 0.06, 32), Paint.glow(col.lerp(Color.WHITE, 0.2), 0.9), Vector3(0, 0.07, 0))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Paint.part(self, Paint.cyl(5.4, 5.4, 0.07, 32), Paint.world(Color("#3a3632"), 0.9), Vector3(0, 0.08, 0))
	# a little building/canopy that says what it is
	var facing: Vector3 = service.facing
	var side := Vector3(facing.z, 0, -facing.x)
	var canopy := Node3D.new()
	add_child(canopy)
	canopy.rotation.y = atan2(-facing.x, -facing.z)
	# local X runs away from the road; buildings stand clear of the pad, the
	# fuel canopy stands over it with room to drive between the pillars
	var half_x := 0.0
	match service.type:
		"fuel":
			Paint.part(canopy, Paint.box(Vector3(12, 0.5, 9)), Paint.world(col), Vector3(0, 5.2, 0))
			for x in [-5.0, 5.0]:
				for z in [-3.8, 3.8]:
					Paint.part(canopy, Paint.box(Vector3(0.4, 5, 0.4)), Paint.world(Color("#dedad0")), Vector3(x, 2.5, z))
			Paint.part(canopy, Paint.box(Vector3(0.8, 1.6, 0.6)), Paint.world(Color("#2f4f7a")), Vector3(-5.0, 0.8, 0))
			half_x = -6.8   # centred on the pad
		"food":
			half_x = 2.5
			Paint.part(canopy, Paint.box(Vector3(5, 2.4, 3)), Paint.world(Color("#8a6a4a")), Vector3(0, 1.2, 0))
			Paint.part(canopy, Paint.box(Vector3(5.6, 0.2, 3.8)), Paint.world(col), Vector3(0, 2.6, 0.3))
		"garage":
			half_x = 4.5
			Paint.part(canopy, Paint.box(Vector3(9, 5, 8)), Paint.world(Color("#7a756c")), Vector3(0, 2.5, 0))
			Paint.part(canopy, Paint.box(Vector3(5, 3.6, 0.2)), Paint.world(col), Vector3(0, 1.8, -4.05))
		"home":
			half_x = 3.5
			Paint.part(canopy, Paint.box(Vector3(7, 7, 7)), Paint.world(Color("#e8a3a6")), Vector3(0, 3.5, 0))
			Paint.part(canopy, Paint.box(Vector3(1.2, 2.2, 0.2)), Paint.world(Color("#2f8f8a")), Vector3(0, 1.1, -3.55))
		"hospital":
			half_x = 7.0
			Paint.part(canopy, Paint.box(Vector3(14, 10, 10)), Paint.world(Color("#f4f1ea")), Vector3(0, 5, 0))
			Paint.part(canopy, Paint.box(Vector3(3, 0.8, 0.2)), Paint.glow(Color("#e8513a"), 1.5), Vector3(0, 8, -5.1))
			Paint.part(canopy, Paint.box(Vector3(0.8, 3, 0.2)), Paint.glow(Color("#e8513a"), 1.5), Vector3(0, 8, -5.1))
		"safehouse":
			half_x = 4.0
			Paint.part(canopy, Paint.box(Vector3(8, 6, 7)), Paint.world(Color("#9fc9c5")), Vector3(0, 3, 0))
	canopy.position = side * (6.8 + half_x)
	Landmarks.solidify(canopy)
	# a floating marker so it can be found from down the street
	var marker := Paint.part(self, Paint.sphere(0.6), Paint.glow(col, 2.0), Vector3(0, 6.0, 0))
	marker.name = "Marker"
	marker.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	body_entered.connect(func(b): if b is Vehicle and b.is_player: entered_pad.emit(self))
	body_exited.connect(func(b): if b is Vehicle and b.is_player: exited_pad.emit(self))


func _process(delta: float) -> void:
	var m := get_node_or_null("Marker")
	if m:
		m.position.y = 6.0 + sin(Time.get_ticks_msec() * 0.003) * 0.4
		m.rotate_y(delta)
