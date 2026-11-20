class_name Minimap
extends Control
## Rotating minimap (and the full-screen city map when `full` is true).
## The road picture is painted once into an image from the road graph.

const MPP := 3.0          # metres per map pixel
static var _tex: ImageTexture
static var _origin := Vector2.ZERO

var city: CityBuilder
var player: Node3D
var full := false
var zoom := 1.0           # map pixels per screen pixel inverse
var markers := []         # [{pos: Vector3, color: Color, size: float}]
var route := PackedVector3Array()


static func texture_for(c: CityBuilder) -> ImageTexture:
	if _tex:
		return _tex
	var minx := INF
	var minz := INF
	var maxx := -INF
	var maxz := -INF
	for p in c.net.points:
		minx = minf(minx, p.x)
		minz = minf(minz, p.z)
		maxx = maxf(maxx, p.x)
		maxz = maxf(maxz, p.z)
	minx -= 200.0
	minz -= 200.0
	maxx += 200.0
	maxz += 200.0
	_origin = Vector2(minx, minz)
	var w := int((maxx - minx) / MPP)
	var h := int((maxz - minz) / MPP)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color("#2b2730"))
	# district tints
	for d in c.districts:
		var st: Dictionary = CityBuilder.STYLE.get(d.style, CityBuilder.STYLE.colonial)
		var col := Color(st.ground).darkened(0.55)
		var cx := int((d.center.x - minx) / MPP)
		var cz := int((d.center.z - minz) / MPP)
		var r := int(d.radius / MPP)
		for y in range(-r, r + 1, 1):
			var span := int(sqrt(float(r * r - y * y)))
			var yy := cz + y
			if yy < 0 or yy >= h:
				continue
			var x0 := maxi(0, cx - span)
			img.fill_rect(Rect2i(x0, yy, maxi(0, mini(w, cx + span) - x0), 1), col)
	for l in c.lakes:
		var cx2 := int((l.center.x - minx) / MPP)
		var cz2 := int((l.center.z - minz) / MPP)
		var r2 := int(l.radius / MPP)
		for y in range(-r2, r2 + 1):
			var span2 := int(sqrt(float(r2 * r2 - y * y)))
			var yy2 := cz2 + y
			if yy2 < 0 or yy2 >= h:
				continue
			var x1 := maxi(0, cx2 - span2)
			img.fill_rect(Rect2i(x1, yy2, maxi(0, mini(w, cx2 + span2) - x1), 1), Color("#3c6f86"))
	# roads from the graph edges
	var drawn := {}
	for id in c.net.points.size():
		for nb in c.net.neighbours(id):
			var key := Vector2i(mini(id, nb), maxi(id, nb))
			if drawn.has(key):
				continue
			drawn[key] = true
			var a := c.net.points[id]
			var b := c.net.points[nb]
			var art := c.net.district_of[id] == ""
			_line(img, Vector2((a.x - minx) / MPP, (a.z - minz) / MPP), Vector2((b.x - minx) / MPP, (b.z - minz) / MPP),
				Color("#f2d27a") if art else Color("#d9d2c3"), 2 if art else 1)
	_tex = ImageTexture.create_from_image(img)
	return _tex


static func _line(img: Image, a: Vector2, b: Vector2, col: Color, thick: int) -> void:
	var steps := int(maxf(absf(b.x - a.x), absf(b.y - a.y))) + 1
	var w := img.get_width()
	var h := img.get_height()
	for i in steps + 1:
		var p := a.lerp(b, float(i) / steps)
		for dx in range(-thick + 1, thick):
			for dy in range(-thick + 1, thick):
				var x := int(p.x) + dx
				var y := int(p.y) + dy
				if x >= 0 and y >= 0 and x < w and y < h:
					img.set_pixel(x, y, col)


static func world_to_map(p: Vector3) -> Vector2:
	return Vector2((p.x - _origin.x) / MPP, (p.z - _origin.y) / MPP)


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	if city == null or player == null:
		return
	var tex := texture_for(city)
	var sz := size
	draw_rect(Rect2(Vector2.ZERO, sz), Color("#1d1a24"))
	var me := world_to_map(player.global_position)
	var fwd := -player.global_transform.basis.z
	var heading := atan2(fwd.x, -fwd.z)
	if full:
		var scale_f := minf(sz.x / tex.get_width(), sz.y / tex.get_height())
		var off := (sz - Vector2(tex.get_width(), tex.get_height()) * scale_f) * 0.5
		draw_texture_rect(tex, Rect2(off, Vector2(tex.get_width(), tex.get_height()) * scale_f), false)
		_draw_route(func(p: Vector3): return off + world_to_map(p) * scale_f, 3.0)
		for m in markers:
			draw_circle(off + world_to_map(m.pos) * scale_f, float(m.get("size", 5.0)), m.color)
		for d in city.districts:
			var lp: Vector2 = off + world_to_map(d.center) * scale_f
			draw_string(get_theme_default_font(), lp + Vector2(-60, 4), d.name, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, Color(1, 1, 1, 0.85))
		_draw_arrow(off + me * scale_f, heading, 9.0)
		return
	var centre := sz * 0.5
	var k := 1.6 * zoom   # screen px per map px
	draw_set_transform(centre, -heading, Vector2(k, k))
	draw_texture(tex, -me)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var to_screen := func(p: Vector3) -> Vector2:
		var v: Vector2 = (world_to_map(p) - me) * k
		return centre + v.rotated(-heading)
	_draw_route(to_screen, 3.0)
	for m in markers:
		var sp: Vector2 = to_screen.call(m.pos)
		var r := float(m.get("size", 5.0))
		var edge := Rect2(Vector2(r, r), sz - Vector2(r, r) * 2)
		if not edge.has_point(sp):
			sp = Vector2(clampf(sp.x, r, sz.x - r), clampf(sp.y, r, sz.y - r))
			r *= 0.7
		draw_circle(sp, r, m.color)
	_draw_arrow(centre, 0.0, 8.0)
	draw_rect(Rect2(Vector2.ZERO, sz), Color(UIKit.SAFFRON, 0.6), false, 2.0)


func _draw_route(f: Callable, w: float) -> void:
	if route.size() < 2:
		return
	var pts := PackedVector2Array()
	for p in route:
		pts.append(f.call(p))
	draw_polyline(pts, Color("#7fd0ff"), w)


func _draw_arrow(at: Vector2, ang: float, s: float) -> void:
	var pts := PackedVector2Array([Vector2(0, -s * 1.4), Vector2(s, s), Vector2(0, s * 0.4), Vector2(-s, s)])
	var t := Transform2D(ang, at)
	draw_colored_polygon(t * pts, UIKit.SAFFRON)
	draw_polyline(t * PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), UIKit.INK, 1.5)
