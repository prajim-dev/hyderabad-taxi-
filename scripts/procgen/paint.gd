class_name Paint
## Shared materials. gouache() is the lit model paint used for cars, people,
## animals and props (the name is historical: it is physically lit now).

static var _gouache := {}
static var _world := {}
static var _gouache_shader: Shader


static func gouache(color: Color, gloss := 0.25) -> ShaderMaterial:
	var key := "%s_%.2f" % [color.to_html(), gloss]
	if _gouache.has(key):
		return _gouache[key]
	if _gouache_shader == null:
		_gouache_shader = load("res://shaders/gouache.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _gouache_shader
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("gloss", gloss)
	# shadows lean cool and slightly toward the complementary hue, like real gouache
	var sh := color.darkened(0.55).lerp(Color(0.28, 0.3, 0.55), 0.45)
	m.set_shader_parameter("shadow_tint", sh)
	_gouache[key] = m
	return m


static func world(color: Color, roughness := 0.85, metallic := 0.0) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f" % [color.to_html(), roughness, metallic]
	if _world.has(key):
		return _world[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	_world[key] = m
	return m


static func vertex_colored(roughness := 0.9) -> StandardMaterial3D:
	var key := "vc_%.2f" % roughness
	if _world.has(key):
		return _world[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = roughness
	_world[key] = m
	return m


static func glow(color: Color, energy := 2.0) -> StandardMaterial3D:
	var key := "glow_%s_%.1f" % [color.to_html(), energy]
	if _world.has(key):
		return _world[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_world[key] = m
	return m


static func glass(tint := Color(0.18, 0.22, 0.3)) -> StandardMaterial3D:
	var key := "glass_%s" % tint.to_html()
	if _world.has(key):
		return _world[key]
	var m := StandardMaterial3D.new()
	# dark tinted glass that mirrors the sky and street: reads as glass, not paint
	m.albedo_color = tint.darkened(0.35)
	m.roughness = 0.04
	m.metallic = 0.75
	m.metallic_specular = 0.8
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.02
	m.rim_enabled = true
	m.rim = 0.3
	_world[key] = m
	return m


## Helper: add a primitive mesh child.
static func part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


## Primitive meshes are shared: the same size is generated once and reused,
## so building cars and people at runtime stays cheap. Never modify one.
static var _meshes := {}


static func box(size: Vector3) -> BoxMesh:
	var key := "b%s" % size
	if _meshes.has(key):
		return _meshes[key]
	var b := BoxMesh.new()
	b.size = size
	_meshes[key] = b
	return b


static func cyl(r_top: float, r_bot: float, h: float, segs := 16) -> CylinderMesh:
	var key := "c%.3f_%.3f_%.3f_%d" % [r_top, r_bot, h, segs]
	if _meshes.has(key):
		return _meshes[key]
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	_meshes[key] = c
	return c


static func sphere(r: float, h := -1.0, segs := 16) -> SphereMesh:
	var key := "s%.3f_%.3f_%d" % [r, h, segs]
	if _meshes.has(key):
		return _meshes[key]
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0 if h < 0.0 else h
	s.radial_segments = segs
	s.rings = maxi(4, segs / 2)
	_meshes[key] = s
	return s


static func prism(size: Vector3) -> PrismMesh:
	var p := PrismMesh.new()
	p.size = size
	return p


## A soft light beam for markers: glows brightest at its edges, fades out
## upward and blends additively, so at night it reads as light, not as a
## flat coloured pillar.
static func beam(color: Color) -> ShaderMaterial:
	var key := "beam_%s" % color.to_html()
	if _world.has(key):
		return _world[key]
	if not _world.has("beam_shader"):
		var bs := Shader.new()
		bs.code = _BEAM
		_world["beam_shader"] = bs
	var m := ShaderMaterial.new()
	m.shader = _world["beam_shader"]
	m.set_shader_parameter("tint", color)
	_world[key] = m
	return m


const _BEAM := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color;
void fragment() {
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	float up = 1.0 - UV.y;
	float fade = smoothstep(0.0, 0.15, UV.y) * (1.0 - smoothstep(0.35, 1.0, up));
	ALBEDO = tint.rgb * (0.25 + 0.75 * rim * rim) * 0.9;
	ALPHA = fade;
	ALBEDO *= fade;
}
"""


## A glowing ring on the ground (for a flat PlaneMesh): a bright pulsing rim
## and a faint wash inside, instead of a solid coloured disc.
static func ground_ring(color: Color) -> ShaderMaterial:
	var key := "ring_%s" % color.to_html()
	if _world.has(key):
		return _world[key]
	if not _world.has("ring_shader"):
		var rs := Shader.new()
		rs.code = _RING
		_world["ring_shader"] = rs
	var m := ShaderMaterial.new()
	m.shader = _world["ring_shader"]
	m.set_shader_parameter("tint", color)
	_world[key] = m
	return m


const _RING := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float rim = smoothstep(0.80, 0.92, r) * (1.0 - smoothstep(0.94, 1.0, r));
	float pulse = 0.75 + 0.25 * sin(TIME * 3.0);
	float wash = (1.0 - smoothstep(0.0, 0.95, r)) * 0.12;
	vec3 c = tint.rgb * (rim * pulse + wash);
	ALBEDO = c;
	ALPHA = clamp(rim + wash, 0.0, 1.0);
}
"""
