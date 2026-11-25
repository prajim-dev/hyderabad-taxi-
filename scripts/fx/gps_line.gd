class_name GpsLine
extends MeshInstance3D
## A painted GPS ribbon on the road itself: glowing chevrons that run from the
## taxi along the route for the next couple of hundred metres, with a pulse
## flowing towards the target. One small mesh, rebuilt a few times a second,
## so it costs next to nothing on the phone.
##
## It also works out the next turn ("Right in 120 m") for the HUD.

const SPACING := 6.0
const AHEAD := 210.0
const LIFT := 0.14

var route := PackedVector3Array()
var color := Color("#7fd0ff")
var _mat: ShaderMaterial
var _hint := -1                 # the route segment the car was last on
var _cum := PackedFloat32Array()   # distance along the route at each point

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.5, 0.82, 1.0, 1.0);
varying float along;
varying float route_s;
void vertex() { along = UV.x; route_s = UV.y; }
void fragment() {
	float wave = fract(route_s / 30.0 - TIME * 0.9);
	float pulse = 0.55 + 0.45 * smoothstep(0.75, 1.0, wave);
	float fade = 1.0 - smoothstep(0.55, 1.0, along / 210.0);
	float near = smoothstep(2.0, 9.0, along);
	ALBEDO = mix(tint.rgb, vec3(1.0), pulse * 0.35);
	ALPHA = tint.a * (0.6 + 0.4 * pulse) * fade * near;
}
"""


func _ready() -> void:
	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	global_transform = Transform3D.IDENTITY


func set_route(pts: PackedVector3Array, col: Color) -> void:
	if pts != route:
		_hint = -1
		_cum.resize(pts.size())
		var s := 0.0
		for i in pts.size():
			if i > 0:
				s += pts[i].distance_to(pts[i - 1])
			_cum[i] = s
	route = pts
	color = col
	if _mat:
		_mat.set_shader_parameter("tint", col)


func clear() -> void:
	route = PackedVector3Array()
	_hint = -1
	mesh = null


## The part of the route still ahead of `from`: starts at the closest point on
## the closest segment, so chevrons never trail behind the car.
static func trim(pts: PackedVector3Array, from: Vector3) -> PackedVector3Array:
	if pts.size() < 2:
		return pts
	var best := INF
	var best_i := 0
	var best_p := pts[0]
	for i in pts.size() - 1:
		var q := Geometry3D.get_closest_point_to_segment(from, pts[i], pts[i + 1])
		var d := q.distance_squared_to(from)
		if d < best:
			best = d
			best_i = i
			best_p = q
	var out := PackedVector3Array([best_p])
	for i in range(best_i + 1, pts.size()):
		out.append(pts[i])
	return out


## The first real turn along a trimmed route: {dir: "left"/"right"/"", dist, remaining}.
static func next_turn(pts: PackedVector3Array) -> Dictionary:
	var total := RoadNet.path_length(pts)
	var walked := 0.0
	for i in range(1, pts.size() - 1):
		walked += pts[i - 1].distance_to(pts[i])
		var a := pts[i] - pts[i - 1]
		var b := pts[i + 1] - pts[i]
		a.y = 0
		b.y = 0
		if a.length() < 0.5 or b.length() < 0.5:
			continue
		a = a.normalized()
		b = b.normalized()
		if a.dot(b) < cos(deg_to_rad(35.0)):
			var cross := a.x * b.z - a.z * b.x
			return {"dir": "right" if cross > 0.0 else "left", "dist": walked, "remaining": total}
	return {"dir": "", "dist": total, "remaining": total}


## True when the route ahead starts off behind a car facing `fwd`: time to turn round.
static func points_back(pts: PackedVector3Array, from: Vector3, fwd: Vector3) -> bool:
	if pts.size() < 2:
		return false
	var walked := 0.0
	var probe := pts[pts.size() - 1]
	for i in range(1, pts.size()):
		walked += pts[i - 1].distance_to(pts[i])
		if walked > 18.0:
			probe = pts[i]
			break
	var d := probe - from
	d.y = 0.0
	fwd.y = 0.0
	if d.length() < 8.0 or fwd.length() < 0.1:
		return false
	return d.normalized().dot(fwd.normalized()) < -0.35


var ahead := PackedVector3Array()


func refresh(from: Vector3) -> Dictionary:
	if route.size() < 2:
		mesh = null
		ahead = PackedVector3Array()
		return {}
	# where the car is on the route. Search near the last match first, so a
	# route that doubles back past itself doesn't make the arrows jump ahead
	var lo := 0
	var hi := route.size() - 1
	if _hint >= 0:
		lo = maxi(0, _hint - 3)
		hi = mini(route.size() - 1, _hint + 30)
	var best := INF
	var best_i := 0
	var best_p := route[0]
	for i in range(lo, hi):
		var q := Geometry3D.get_closest_point_to_segment(from, route[i], route[i + 1])
		var d := q.distance_squared_to(from)
		if d < best:
			best = d
			best_i = i
			best_p = q
	if _hint >= 0 and best > 25.0 * 25.0:
		_hint = -1          # off the route: look along all of it next time
		return refresh(from)
	_hint = best_i
	var pts := PackedVector3Array([best_p])
	for i in range(best_i + 1, route.size()):
		pts.append(route[i])
	ahead = pts
	var s0: float = _cum[best_i] + route[best_i].distance_to(best_p) if _cum.size() == route.size() else 0.0
	_build(pts, s0)
	return next_turn(pts)


## Chevrons sit at fixed spots along the route (every SPACING metres from its
## start), so they stay put on the road as the car drives over them instead
## of sliding along with it, and each one is laid on the road surface under
## it: on a ramp, a flyover or a speed breaker as much as on flat ground.
func _build(pts: PackedVector3Array, s0 := 0.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	var along := 0.0
	var next := SPACING - fmod(s0, SPACING)
	var laid := 0
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var seg := a.distance_to(b)
		if seg < 0.01:
			continue
		var t := (b - a) / seg
		t.y = 0
		if t.length() < 0.01:
			along += seg
			continue
		t = t.normalized()
		while next <= along + seg and next < AHEAD:
			var p := a.lerp(b, (next - along) / seg)
			p.y = _surface_y(space, p) + LIFT
			_chevron(st, p, t, next, s0 + next)
			laid += 1
			next += SPACING
		along += seg
		if along >= AHEAD:
			break
	if laid == 0:
		mesh = null
		return
	mesh = st.commit()


## The height of the drivable surface at p (ground, road, deck or bump).
func _surface_y(space: PhysicsDirectSpaceState3D, p: Vector3) -> float:
	if space == null:
		return p.y
	# layer 1 is the world only: the taxi and traffic (layer 2) are skipped
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.8, 0), p - Vector3(0, 1.5, 0), 1)
	var hit := space.intersect_ray(q)
	return float(hit.position.y) if not hit.is_empty() else p.y


## A ">" shape pointing along t: two slanted bars meeting at the tip.
func _chevron(st: SurfaceTool, p: Vector3, t: Vector3, dist: float, route_s := 0.0) -> void:
	var side := Vector3(-t.z, 0, t.x)
	var tip := p + t * 1.1
	for s: float in [-1.0, 1.0]:
		var back := p - t * 0.6 + side * s * 1.25
		var d := (tip - back).normalized()
		var n := Vector3(-d.z, 0, d.x) * 0.28
		var q := [back - n, back + n, tip + n, tip - n]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_uv(Vector2(dist, route_s))
			st.add_vertex(q[idx])
