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

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.5, 0.82, 1.0, 1.0);
varying float along;
void vertex() { along = UV.x; }
void fragment() {
	float wave = fract(along / 30.0 - TIME * 0.9);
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
	route = pts
	color = col
	if _mat:
		_mat.set_shader_parameter("tint", col)


func clear() -> void:
	route = PackedVector3Array()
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
	var pts := trim(route, from)
	ahead = pts
	_build(pts)
	return next_turn(pts)


func _build(pts: PackedVector3Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	var next := SPACING * 0.5
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var seg := a.distance_to(b)
		if seg < 0.01:
			continue
		var t := (b - a) / seg
		t.y = 0
		if t.length() < 0.01:
			continue
		t = t.normalized()
		while next <= along + seg and next < AHEAD:
			var p := a.lerp(b, (next - along) / seg) + Vector3(0, LIFT, 0)
			_chevron(st, p, t, next)
			next += SPACING
		along += seg
		if along >= AHEAD:
			break
	if next <= SPACING:
		mesh = null
		return
	mesh = st.commit()


## A ">" shape pointing along t: two slanted bars meeting at the tip.
func _chevron(st: SurfaceTool, p: Vector3, t: Vector3, dist: float) -> void:
	var side := Vector3(-t.z, 0, t.x)
	var tip := p + t * 1.1
	for s: float in [-1.0, 1.0]:
		var back := p - t * 0.6 + side * s * 1.25
		var d := (tip - back).normalized()
		var n := Vector3(-d.z, 0, d.x) * 0.28
		var q := [back - n, back + n, tip + n, tip - n]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_uv(Vector2(dist, 0))
			st.add_vertex(q[idx])
