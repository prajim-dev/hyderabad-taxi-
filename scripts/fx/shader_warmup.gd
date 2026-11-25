class_name ShaderWarmup
## Draws one tiny quad with every kind of material in the world for a few
## frames, behind the loading screen. Vulkan builds each shader the first
## time something uses it, which froze the game for a moment the first time
## a procession, the rain, a police beacon or a new landmark came into view.
## After this, the driver's cache keeps them for later sessions too.

## Material settings that change the generated shader (materials that only
## differ in colour share one shader, so one quad covers them all).
static func _key(m: Material) -> String:
	if m is ShaderMaterial:
		var sh: Shader = (m as ShaderMaterial).shader
		return "S" + (str(sh.get_rid()) if sh else "none")
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		return "B%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d" % [b.transparency, b.shading_mode, int(b.vertex_color_use_as_albedo),
			int(b.emission_enabled), int(b.metallic > 0.0), b.cull_mode, b.billboard_mode, int(b.no_depth_test),
			int(b.albedo_texture != null), int(b.normal_enabled), b.blend_mode]
	return m.get_class()


static func _collect(root: Node, out: Dictionary) -> void:
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mats: Array = []
		if n is GeometryInstance3D and (n as GeometryInstance3D).material_override:
			mats.append((n as GeometryInstance3D).material_override)
		var mesh: Mesh = null
		if n is MeshInstance3D:
			mesh = (n as MeshInstance3D).mesh
			for i in (n as MeshInstance3D).get_surface_override_material_count():
				mats.append((n as MeshInstance3D).get_surface_override_material(i))
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
			mesh = (n as MultiMeshInstance3D).multimesh.mesh
		elif n is CPUParticles3D:
			mesh = (n as CPUParticles3D).mesh
		if mesh:
			for i in mesh.get_surface_count():
				mats.append(mesh.surface_get_material(i))
		for m in mats:
			if m is Material and not out.has(_key(m)):
				out[_key(m)] = m


## Every material in the tree under root, plus the common Paint kinds and
## every spatial shader in res://shaders, drawn in front of the camera.
static func run(root: Node, cam: Camera3D, frames := 3) -> int:
	var found := {}
	_collect(root, found)
	for m in [Paint.world(Color.WHITE), Paint.world(Color.WHITE, 0.2, 0.4), Paint.vertex_colored(),
			Paint.glow(Color.WHITE), Paint.glass(), Paint.gouache(Color.WHITE),
			Paint.beam(Color.WHITE), Paint.ground_ring(Color.WHITE)]:
		if not found.has(_key(m)):
			found[_key(m)] = m
	var dir := DirAccess.open("res://shaders")
	if dir:
		for f in dir.get_files():
			if not f.ends_with(".gdshader"):
				continue
			var sh: Shader = load("res://shaders/" + f)
			if sh and sh.get_mode() == Shader.MODE_SPATIAL:
				var sm := ShaderMaterial.new()
				sm.shader = sh
				if not found.has(_key(sm)):
					found[_key(sm)] = sm
	if cam == null or not cam.is_inside_tree():
		return found.size()
	var holder := Node3D.new()
	holder.name = "ShaderWarmup"
	cam.add_child(holder)
	holder.position = Vector3(0, 0, -4.0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.05, 0.05)
	var i := 0
	for k in found:
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = found[k]
		mi.position = Vector3((i % 20 - 10) * 0.06, (i / 20 - 3) * 0.06, 0)
		holder.add_child(mi)
		i += 1
	for f in frames:
		await cam.get_tree().process_frame
	holder.queue_free()
	return found.size()
