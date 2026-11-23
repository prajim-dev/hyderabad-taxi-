class_name ChunkedMM
extends RefCounted
## Many copies of one mesh, drawn in small square cells with one
## MultiMeshInstance3D each.
##
## Godot hides a geometry instance by the distance from the camera to the
## centre of its bounds. One multimesh for the whole city has its centre in
## the middle of the map, so with a short draw distance (the Low preset) it
## vanished almost everywhere while the colliders under it stayed: speed
## breakers, bollards and lamp posts you could hit but not see. Small cells
## keep every batch's centre close to its own copies, and the range is
## padded by the cell size so a copy within `range_end` of the camera always
## draws.
##
## Use: var c := ChunkedMM.new(mesh, mat, range_end); c.add(xf, col) ...;
## c.commit(parent, "Name"). Handles from add() can move a copy later with
## set_xf() (props that get knocked over and come back).

const CELL := 96.0

var mesh: Mesh
var material: Material
var range_end := 0.0
var cell := CELL
var shadows := true
var use_colors := false
var _cells := {}        # Vector2i -> {"xf": Array[Transform3D], "col": Array[Color]}
var _handles := []      # handle -> [Vector2i, slot]
var _mms := {}          # Vector2i -> MultiMesh, after commit
var instances: Array[MultiMeshInstance3D] = []


func _init(m: Mesh, mat: Material, draw_range: float, cell_size := 0.0) -> void:
	mesh = m
	material = mat
	range_end = draw_range
	# by default the cell grows with the draw distance, so a long range
	# (High preset) still needs only a couple of dozen batches in view
	cell = cell_size if cell_size > 0.0 else maxf(CELL, draw_range * 0.5)


## Add one copy; returns a handle for set_xf().
func add(xf: Transform3D, col := Color.WHITE) -> int:
	var key := Vector2i(floori(xf.origin.x / cell), floori(xf.origin.z / cell))
	if not _cells.has(key):
		_cells[key] = {"xf": [], "col": []}
	var c: Dictionary = _cells[key]
	c.xf.append(xf)
	c.col.append(col)
	if col != Color.WHITE:
		use_colors = true
	_handles.append([key, c.xf.size() - 1])
	return _handles.size() - 1


func size() -> int:
	return _handles.size()


## Build the multimeshes under `parent`. Returns the instances made.
func commit(parent: Node, base_name: String) -> Array[MultiMeshInstance3D]:
	for key: Vector2i in _cells:
		var c: Dictionary = _cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = use_colors
		mm.mesh = mesh
		mm.instance_count = c.xf.size()
		for i in c.xf.size():
			mm.set_instance_transform(i, c.xf[i])
			if use_colors:
				mm.set_instance_color(i, c.col[i])
		_mms[key] = mm
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d_%d" % [base_name, key.x, key.y]
		mmi.multimesh = mm
		mmi.material_override = material
		if not shadows:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if range_end > 0.0:
			# bounds centre is at most ~0.71 cell (plus a tall mesh) from any copy
			mmi.visibility_range_end = range_end + cell * 0.75
		parent.add_child(mmi)
		instances.append(mmi)
	_cells.clear()
	return instances


func set_xf(handle: int, xf: Transform3D) -> void:
	var h: Array = _handles[handle]
	var mm: MultiMesh = _mms.get(h[0])
	if mm:
		mm.set_instance_transform(h[1], xf)
