class_name Effects
extends RefCounted
## One-shot particle bursts in the painted style: dust, splashes, sparks,
## paint splats, smoke. CPU particles, so they work on every renderer and
## cost nothing when idle. Each burst frees itself.

const KINDS := {
	# amount, lifetime, speed, spread, gravity, size, colours
	"pothole": [14, 0.7, 3.0, 50.0, -6.0, 0.25, ["#8a7a66", "#6d6255"]],
	"breaker": [10, 0.6, 2.5, 60.0, -6.0, 0.22, ["#9a8c78"]],
	"dust": [18, 1.2, 2.0, 70.0, -1.0, 0.45, ["#b9a27e", "#a08a68"]],
	"puddle": [40, 0.8, 5.5, 35.0, -12.0, 0.18, ["#cfe3ea", "#9bb8c4", "#ffffff"]],
	"sparks": [26, 0.45, 7.0, 70.0, -9.0, 0.08, ["#ffd98a", "#ff9a3c", "#fff3c0"]],
	"crash": [20, 0.9, 4.0, 80.0, -8.0, 0.2, ["#3a3a3a", "#c9c2b0", "#8a2f2f"]],
	"splat": [46, 0.9, 6.0, 80.0, -10.0, 0.3, ["#e8513a", "#f2c230", "#2f8f8a", "#c9408f", "#3e6fc4"]],
	"smoke": [12, 2.2, 1.2, 25.0, 1.5, 0.9, ["#4a4646", "#6a6464"]],
	"tyre_smoke": [6, 1.2, 1.0, 40.0, 1.0, 0.5, ["#e6e2da", "#c9c4ba"]],
	"knock": [16, 0.8, 3.5, 70.0, -9.0, 0.18, ["#e8513a", "#f2c230", "#c9c2b0", "#4f9d4a"]],
	"fruit": [22, 1.0, 4.0, 60.0, -10.0, 0.2, ["#e8513a", "#f2c230", "#4f9d4a", "#ff9a3c"]],
	"confetti": [60, 2.0, 7.0, 60.0, -4.0, 0.15, ["#e8513a", "#f2c230", "#4f9d4a", "#c9408f", "#3e6fc4"]],
}

static var _materials := {}


static func burst(parent: Node, kind: String, pos: Vector3, vel := Vector3.ZERO, scale := 1.0) -> void:
	if not KINDS.has(kind) or parent == null or not parent.is_inside_tree():
		return
	var k: Array = KINDS[kind]
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = int(float(k[0]) * clampf(scale, 0.3, 3.0))
	p.lifetime = float(k[1])
	p.explosiveness = 1.0   # every puff born at once: no unborn black discs
	p.direction = Vector3.UP
	p.spread = float(k[3])
	p.initial_velocity_min = float(k[2]) * 0.5 * scale
	p.initial_velocity_max = float(k[2]) * scale
	p.gravity = Vector3(0, float(k[4]), 0)
	p.scale_amount_min = float(k[5]) * 0.6
	p.scale_amount_max = float(k[5]) * 1.3
	var grad := Gradient.new()
	var cols: Array = k[6]
	grad.set_color(0, Color(cols[0], 0.55 if kind in ["tyre_smoke", "smoke", "dust"] else 1.0))
	grad.set_color(1, Color(cols[cols.size() - 1], 0.0))
	if cols.size() > 2:
		grad.add_point(0.5, Color(cols[1]))
	p.color_ramp = grad
	p.color_initial_ramp = grad if kind in ["splat", "confetti", "sparks", "fruit"] else null
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	p.mesh = quad
	p.material_override = _material(kind == "sparks")
	parent.add_child(p)
	p.global_position = pos + Vector3(0, 0.3, 0)
	if vel.length() > 0.1:
		p.direction = (Vector3.UP * 2.0 + vel.normalized() * 0.6).normalized()
	p.emitting = true
	p.finished.connect(p.queue_free)


static func _material(glow: bool) -> StandardMaterial3D:
	var key := "glow" if glow else "flat"
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	# soft round puffs and specks instead of hard squares
	m.albedo_texture = _soft_dot()
	if glow:
		m.emission_enabled = true
		m.emission = Color(1.0, 0.7, 0.3)
		m.emission_energy_multiplier = 2.0
	_materials[key] = m
	return m


static var _dot: GradientTexture2D

static func _soft_dot() -> GradientTexture2D:
	if _dot:
		return _dot
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.55, Color(1, 1, 1, 0.85))
	_dot = GradientTexture2D.new()
	_dot.gradient = g
	_dot.fill = GradientTexture2D.FILL_RADIAL
	_dot.fill_from = Vector2(0.5, 0.5)
	_dot.fill_to = Vector2(1.0, 0.5)
	_dot.width = 64
	_dot.height = 64
	return _dot


## A flat painted splat decal on the ground (races: whatever got hit leaves
## a gouache splash, never gore). Fades out after a while.
static func splat_decal(parent: Node, pos: Vector3, color: Color, size := 2.4) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var mi := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var n := 14
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var radii: Array[float] = []
	for i in n:
		radii.append(rng.randf_range(0.55, 1.0) * (1.4 if rng.randf() < 0.25 else 1.0))
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(cos(a1), 0, sin(a1)) * radii[(i + 1) % n] * size * 0.5)
		st.add_vertex(Vector3(cos(a0), 0, sin(a0)) * radii[i] * size * 0.5)
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.35
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = Vector3(pos.x, 0.125, pos.z)
	mi.rotation.y = rng.randf() * TAU
	var tw := mi.create_tween()
	tw.tween_interval(40.0)
	tw.tween_property(m, "albedo_color:a", 0.0, 5.0)
	tw.tween_callback(mi.queue_free)
