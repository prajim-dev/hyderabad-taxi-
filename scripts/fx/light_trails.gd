class_name LightTrails
extends MeshInstance3D
## Streaks of light that hang in the air behind moving cars, like a long
## exposure photo of a Hyderabad flyover at night:
## - red tail-light trails behind the taxi and the traffic around it after dusk,
##   with faint warm headlight trails in front of oncoming cars;
## - glowing saffron ribbons painted on the road by the rear tyres in a drift;
## - blue-white ribbons from the exhausts while the nitro burns.
## In the flow state (see FlowState) the taxi's own trails grow longer and wider
## and slowly cycle through colours.
##
## Everything is one ImmediateMesh rebuilt each frame from short ring buffers of
## points, with one additive unshaded material, so it costs one draw call.
## Worst case (every trail full) is about 1 ms of script a frame on a laptop.

const MAX_PTS := 20              # points kept per emitter
const STEP := 0.45               # metres between stored points
const TRAFFIC_RANGE := 140.0     # traffic further away gets no trails
const TRAFFIC_MAX := 8           # nearest cars that get trails

var car: Vehicle
var traffic: TrafficManager
var skids: SkidMarks
var cam: Camera3D
var night := 0.0                 # set by the world, 0 day .. 1 night
var flow := 0.0                  # set by the flow state, 0..1
var enabled := true
var segments := 0                # quads drawn last frame (for tests)
var traffic_max := TRAFFIC_MAX   # fewer on the low preset

var _am := ArrayMesh.new()
var _arrays := []
var _verts := PackedVector3Array()
var _cols := PackedColorArray()
var _player: Array = []          # emitters on the taxi
var _others := {}                # traffic instance id -> {node, emitters}
var _t := 0.0


func setup(taxi: Vehicle, tm: TrafficManager, sk: SkidMarks, camera: Camera3D) -> void:
	car = taxi
	traffic = tm
	skids = sk
	cam = camera
	mesh = _am
	_arrays.resize(Mesh.ARRAY_MAX)
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-20000, -50, -20000), Vector3(40000, 200, 40000))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material_override = mat
	# the low preset (phones that struggle) gets trails on the four nearest cars
	if int(Settings.preset.get("post", 2)) < 2:
		traffic_max = 4
	_build_player()


static func _emitter(local: Vector3, color: Color, width: float, life: float, flat := false, step := STEP) -> Dictionary:
	return {"local": local, "color": color, "width": width, "life": life, "flat": flat, "on": false, "step": step,
		"pts": PackedVector3Array(), "ts": PackedFloat32Array()}


## The taxi's lamps, rear tyres and exhausts, from the car's own size.
func _build_player() -> void:
	_player.clear()
	if car == null:
		return
	var r := float(car.stats.get("wheel_radius", 0.34))
	var wb := float(car.stats.get("wheelbase", 2.7))
	var tr := float(car.stats.get("track", 1.6))
	var L := wb + 1.3
	var W := tr + 0.18
	var ride := r + 0.08
	for s in [-1.0, 1.0]:
		var e := _emitter(Vector3(s * (W * 0.5 - 0.2), ride + 0.42, L * 0.5 + 0.05), Color(1.0, 0.13, 0.08), 0.12, 0.42)
		e.kind = "tail"
		_player.append(e)
	for s in [-1.0, 1.0]:
		var e := _emitter(Vector3(s * tr * 0.5, 0.07, wb * 0.5), Color(1.0, 0.62, 0.16), 0.32, 1.1, true)
		e.kind = "drift"
		_player.append(e)
	for s in [-0.42, 0.42]:
		var e := _emitter(Vector3(s, r + 0.22, L * 0.5 + 0.1), Color(0.45, 0.78, 1.0), 0.22, 0.6)
		e.kind = "nitro"
		_player.append(e)
	_player_body = car.stats


var _player_body = null


func _process(delta: float) -> void:
	_t += delta
	_am.clear_surfaces()
	segments = 0
	if not enabled or car == null or not is_instance_valid(car):
		return
	if not is_same(car.stats, _player_body):
		_build_player()   # the garage swapped the car
	var cam_pos := cam.global_position if cam else car.global_position + Vector3(0, 3, 6)
	var xf := car.get_global_transform_interpolated()
	var kmh := car.speed_kmh
	var drift := car.drifting or (car.handbrake and kmh > 20.0) or (skids != null and skids.intensity() > 0.55)
	var nitro := car.nitro and car.nitro_charge > 0.0 and car.throttle > 0.1 and kmh > 4.0
	var night_on := night > 0.3
	var life_k := 1.0 + flow * 1.2
	for e in _player:
		match String(e.kind):
			"tail": e.on = (night_on or flow > 0.5) and kmh > 25.0
			"drift": e.on = drift and kmh > 12.0
			"nitro": e.on = nitro
		_feed(e, xf * e.local, delta, life_k)
	_update_traffic(delta)
	var any := false
	for e in _player:
		any = (e.pts.size() > 0) or any
	if not any and _others.is_empty():
		return
	_verts.clear()
	_cols.clear()
	var night_k := clampf((night - 0.2) * 2.0, 0.0, 1.0)
	for e in _player:
		var bright := 1.0
		if String(e.kind) == "tail":
			bright = maxf(night_k, flow)
		_ribbon(e, cam_pos, bright, life_k, flow, xf * e.local)
	for id in _others:
		var o: Dictionary = _others[id]
		var node = o.node   # untyped: the car may have been freed
		var alive := is_instance_valid(node)
		var oxf := Transform3D()
		if alive:
			oxf = (node as Node3D).get_global_transform_interpolated()
		for e in o.emitters:
			# a lost car's trail has no head and just fades where it is
			_ribbon(e, cam_pos, night_k, 1.0, 0.0, (oxf * e.local) if alive else null)
	if _verts.is_empty():
		return
	_arrays[Mesh.ARRAY_VERTEX] = _verts
	_arrays[Mesh.ARRAY_COLOR] = _cols
	_am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays)


## Store the emitter's point when it has moved far enough, and drop points
## older than the trail's life.
func _feed(e: Dictionary, p: Vector3, _delta: float, life_k: float) -> void:
	var pts: PackedVector3Array = e.pts
	var ts: PackedFloat32Array = e.ts
	var life: float = float(e.life) * life_k
	# drop the old end
	var cut := 0
	while cut < ts.size() and _t - ts[cut] > life:
		cut += 1
	if cut > 0:
		pts = pts.slice(cut)
		ts = ts.slice(cut)
	if e.on:
		if pts.is_empty() or pts[pts.size() - 1].distance_to(p) > float(e.step):
			pts.append(p)
			ts.append(_t)
			if pts.size() > MAX_PTS:
				pts = pts.slice(1)
				ts = ts.slice(1)
	e.pts = pts
	e.ts = ts


## One camera-facing (or flat, for tyre ribbons) strip through the stored
## points, fading out toward the old end and joined to the live head.
func _ribbon(e: Dictionary, cam_pos: Vector3, bright: float, life_k: float, rainbow: float, head) -> void:
	var pts: PackedVector3Array = e.pts
	var n := pts.size()
	if n == 0 or bright <= 0.01:
		return
	var ts: PackedFloat32Array = e.ts
	var life: float = float(e.life) * life_k
	var w: float = float(e.width) * (1.0 + rainbow * 0.35)
	var base: Color = e.color
	var flat: bool = e.flat
	# the live head joins the strip to the lamp while it is on
	var all := pts
	var times := ts
	if e.on and head != null:
		all = pts.duplicate()
		all.append(head)
		times = ts.duplicate()
		times.append(_t)
	var m := all.size()
	if m < 2:
		return
	for i in m - 1:
		var a: Vector3 = all[i]
		var b: Vector3 = all[i + 1]
		var d := b - a
		if d.length_squared() < 0.0001 or d.length_squared() > 64.0:
			continue
		var fa := clampf(1.0 - (_t - times[i]) / life, 0.0, 1.0)
		var fb := clampf(1.0 - (_t - times[i + 1]) / life, 0.0, 1.0)
		if fa <= 0.0 and fb <= 0.0:
			continue
		# fade out what comes close to the camera, so a trail never smears
		# across the view from right behind the car
		var near_lo := 1.5 if flat else 3.0
		var near_hi := 5.0 if flat else 9.0
		fa *= smoothstep(near_lo, near_hi, a.distance_to(cam_pos))
		fb *= smoothstep(near_lo, near_hi, b.distance_to(cam_pos))
		var side: Vector3
		if flat:
			side = d.cross(Vector3.UP).normalized()
		else:
			side = d.cross(cam_pos - a).normalized()
		var sa := side * w * (0.35 + 0.65 * fa)
		var sb := side * w * (0.35 + 0.65 * fb)
		var ca := base
		var cb := base
		if rainbow > 0.01:
			ca = base.lerp(Color.from_hsv(fmod(_t * 0.15 + i * 0.035, 1.0), 0.65, 1.0), rainbow * 0.8)
			cb = base.lerp(Color.from_hsv(fmod(_t * 0.15 + (i + 1) * 0.035, 1.0), 0.65, 1.0), rainbow * 0.8)
		ca.a = fa * fa * bright
		cb.a = fb * fb * bright
		_verts.append_array([a - sa, b - sb, b + sb, a - sa, b + sb, a + sa])
		_cols.append_array([ca, cb, cb, ca, cb, ca])
		segments += 1


## Tail and head lamps on the nearest moving traffic after dusk.
func _update_traffic(delta: float) -> void:
	if traffic == null:
		return
	var on_night := night > 0.3
	var here := car.global_position
	var near := {}
	if on_night:
		var cands: Array = []
		for tc in traffic.cars():
			if not is_instance_valid(tc):
				continue
			var dd := tc.global_position.distance_squared_to(here)
			if dd < TRAFFIC_RANGE * TRAFFIC_RANGE:
				cands.append([dd, tc])
		cands.sort_custom(func(x, y): return x[0] < y[0])
		for i in mini(cands.size(), traffic_max):
			near[cands[i][1].get_instance_id()] = cands[i][1]
	for id in near:
		if not _others.has(id):
			_others[id] = {"node": near[id], "emitters": _traffic_emitters(near[id])}
	for id in _others.keys():
		var o: Dictionary = _others[id]
		var node = o.node
		var alive := is_instance_valid(node)
		var moving := alive and (node as RigidBody3D).linear_velocity.length() > 4.0
		var oxf := Transform3D()
		if alive:
			oxf = (node as Node3D).get_global_transform_interpolated()
		var empty := true
		for e in o.emitters:
			e.on = alive and moving and near.has(id)
			if alive:
				_feed(e, oxf * e.local, delta, 1.0)
			else:
				_feed(e, Vector3.ZERO, delta, 1.0)
			empty = empty and (e.pts.size() == 0)
		if empty and not near.has(id):
			_others.erase(id)


func _traffic_emitters(tc: Node3D) -> Array:
	var size := Vector3(1.7, 1.2, 3.8)
	for ch in tc.get_children():
		if ch is CollisionShape3D and (ch as CollisionShape3D).shape is BoxShape3D:
			size = ((ch as CollisionShape3D).shape as BoxShape3D).size
			break
	var y := 0.2 + size.y * 0.38
	var out: Array = []
	var xs := [0.0] if size.x < 1.0 else [-size.x * 0.36, size.x * 0.36]
	for x in xs:
		var tail := _emitter(Vector3(x, y, size.z * 0.5 + 0.05), Color(1.0, 0.12, 0.08), 0.13, 0.4, false, 0.8)
		out.append(tail)
		var head := _emitter(Vector3(x, y, -size.z * 0.5 - 0.05), Color(1.0, 0.86, 0.62) * 0.55, 0.12, 0.3, false, 0.8)
		out.append(head)
	return out
