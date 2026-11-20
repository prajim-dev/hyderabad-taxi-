class_name FoodIcon
extends Control
## Little painted icons for menus and HUD pop-ups: dishes from the food stops
## and garage add-ons. Drawn with shapes, so they cost no texture memory and
## stay crisp at any size.

var kind := "chai"


static func make(k: String, px := 44.0) -> FoodIcon:
	var f := FoodIcon.new()
	f.kind = k
	f.custom_minimum_size = Vector2(px, px)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := Vector2(size.x * 0.5, size.y * 0.5)
	var u := s / 44.0
	# a soft paper disc behind every icon
	draw_circle(c, s * 0.48, Color(0.96, 0.92, 0.84, 0.95))
	match kind:
		"chai", "coffee":
			var liquid := Color("#9a5b2e") if kind == "chai" else Color("#5a3a22")
			var glass := PackedVector2Array([c + Vector2(-9, -12) * u, c + Vector2(9, -12) * u, c + Vector2(7, 13) * u, c + Vector2(-7, 13) * u])
			draw_colored_polygon(glass, Color(0.85, 0.9, 0.92, 0.9))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8.4, -6) * u, c + Vector2(8.4, -6) * u, c + Vector2(7, 13) * u, c + Vector2(-7, 13) * u]), liquid)
			for i in 3:
				draw_arc(c + Vector2(-4 + i * 4, -17) * u, 2.5 * u, PI * 0.5, PI * 1.5, 6, Color(1, 1, 1, 0.8), 1.5 * u)
		"biscuit":
			draw_circle(c, 12 * u, Color("#e0b066"))
			for p in [Vector2(-5, -4), Vector2(4, -5), Vector2(0, 3), Vector2(-4, 6), Vector2(6, 4)]:
				draw_circle(c + p * u, 1.4 * u, Color("#a8763a"))
		"bun":
			draw_circle(c + Vector2(0, -2) * u, 12 * u, Color("#d99a52"))
			draw_rect(Rect2(c + Vector2(-12, 0) * u, Vector2(24, 4) * u), Color("#f7e7a0"))
			draw_rect(Rect2(c + Vector2(-12, 4) * u, Vector2(24, 6) * u), Color("#e8b06a"))
		"samosa":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -13) * u, c + Vector2(13, 10) * u, c + Vector2(-13, 10) * u]), Color("#d9a04a"))
			draw_polyline(PackedVector2Array([c + Vector2(0, -13) * u, c + Vector2(13, 10) * u, c + Vector2(-13, 10) * u, c + Vector2(0, -13) * u]), Color("#a8702a"), 1.5 * u)
		"biryani", "haleem":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-15, 0) * u, c + Vector2(15, 0) * u, c + Vector2(10, 12) * u, c + Vector2(-10, 12) * u]), Color("#c4473e"))
			if kind == "biryani":
				draw_circle(c + Vector2(0, -1) * u, 13 * u, Color("#f2c230"))
				draw_circle(c + Vector2(-4, -5) * u, 5 * u, Color("#f4f1ea"))
				draw_circle(c + Vector2(5, -3) * u, 3 * u, Color("#8a4a2a"))
				draw_circle(c + Vector2(1, -9) * u, 2 * u, Color("#4f9d4a"))
			else:
				draw_circle(c + Vector2(0, -1) * u, 13 * u, Color("#8a5a3a"))
				for p in [Vector2(-5, -5), Vector2(3, -6), Vector2(6, -1)]:
					draw_circle(c + p * u, 2 * u, Color("#d98a3a"))
			draw_rect(Rect2(c + Vector2(-15, -1) * u, Vector2(30, 3) * u), Color("#8a2f2f"))
		"kebab":
			draw_line(c + Vector2(-16, 12) * u, c + Vector2(16, -12) * u, Color("#b9a27e"), 2 * u)
			for i in 4:
				var p := c + Vector2(-9 + i * 6, 7 - i * 4.5) * u
				draw_circle(p, 4.5 * u, Color("#7a3e22"))
		"sweet":
			draw_rect(Rect2(c + Vector2(-12, -6) * u, Vector2(24, 16) * u), Color("#c98a3a"))
			draw_rect(Rect2(c + Vector2(-12, -9) * u, Vector2(24, 4) * u), Color("#f2d9a0"))
			for p in [Vector2(-6, -11), Vector2(1, -12), Vector2(7, -11)]:
				draw_circle(c + p * u, 1.8 * u, Color("#4f9d4a"))
		"corn":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -14) * u, c + Vector2(5, -14) * u, c + Vector2(6, 10) * u, c + Vector2(-6, 10) * u]), Color("#f2c230"))
			for y in range(-12, 10, 4):
				draw_line(c + Vector2(-5, y) * u, c + Vector2(5, y) * u, Color("#d99a20"), 1.0 * u)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-6, 6) * u, c + Vector2(-14, 14) * u, c + Vector2(0, 12) * u]), Color("#4f9d4a"))
			draw_circle(c + Vector2(3, -4) * u, 2 * u, Color("#2a2420"))
		"mirchi":
			for i in 2:
				var o := Vector2(-5 + i * 9, 0)
				draw_colored_polygon(PackedVector2Array([c + (o + Vector2(-3, -12)) * u, c + (o + Vector2(3, -12)) * u, c + (o + Vector2(2, 12)) * u, c + (o + Vector2(-1, 13)) * u]), Color("#d9a04a"))
				draw_line(c + (o + Vector2(0, -12)) * u, c + (o + Vector2(2, -16)) * u, Color("#4f9d4a"), 2 * u)
		"sandwich":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-13, 10) * u, c + Vector2(13, 10) * u, c + Vector2(-13, -12) * u]), Color("#e8c27a"))
			draw_line(c + Vector2(-13, 4) * u, c + Vector2(6, 4) * u, Color("#4f9d4a"), 2.5 * u)
		"idli":
			draw_circle(c + Vector2(-6, 2) * u, 8 * u, Color("#f4f1ea"))
			draw_circle(c + Vector2(6, 2) * u, 8 * u, Color("#eae4d4"))
			draw_circle(c + Vector2(0, -8) * u, 5 * u, Color("#d98a3a"))
		"dosa":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-15, 8) * u, c + Vector2(15, 8) * u, c + Vector2(0, -14) * u]), Color("#d99a52"))
			draw_line(c + Vector2(-15, 8) * u, c + Vector2(15, 8) * u, Color("#a8702a"), 2 * u)
		# garage add-ons
		"bull_bar":
			draw_rect(Rect2(c + Vector2(-13, -8) * u, Vector2(26, 3) * u), Color("#1d1a24"))
			draw_rect(Rect2(c + Vector2(-13, 5) * u, Vector2(26, 3) * u), Color("#1d1a24"))
			for x in [-9, 7]:
				draw_rect(Rect2(c + Vector2(x, -10) * u, Vector2(3, 20) * u), Color("#1d1a24"))
		"roof_carrier":
			draw_rect(Rect2(c + Vector2(-14, 4) * u, Vector2(28, 3) * u), Color("#1d1a24"))
			draw_rect(Rect2(c + Vector2(-8, -10) * u, Vector2(16, 13) * u), Color("#8a2f2f"))
			draw_rect(Rect2(c + Vector2(-3, -13) * u, Vector2(6, 3) * u), Color("#1d1a24"))
		"fog_lamps":
			for x in [-7, 7]:
				draw_circle(c + Vector2(x, 0) * u, 6 * u, Color("#f2a630"))
				draw_circle(c + Vector2(x, 0) * u, 3 * u, Color("#fff3c0"))
		"air_horn":
			for y in [-5, 5]:
				draw_colored_polygon(PackedVector2Array([c + Vector2(-12, y - 1) * u, c + Vector2(6, y - 2) * u, c + Vector2(12, y - 6) * u, c + Vector2(12, y + 6) * u, c + Vector2(6, y + 2) * u, c + Vector2(-12, y + 1) * u]), Color("#c9c2b0"))
		"seat_covers":
			draw_rect(Rect2(c + Vector2(-9, -13) * u, Vector2(18, 16) * u), Color("#7b4fa0"))
			draw_rect(Rect2(c + Vector2(-11, 3) * u, Vector2(22, 8) * u), Color("#6a3f8f"))
		"music_system":
			draw_rect(Rect2(c + Vector2(-13, -7) * u, Vector2(26, 14) * u), Color("#26232e"))
			draw_circle(c + Vector2(-6, 0) * u, 4 * u, Color("#9aa3ad"))
			draw_circle(c + Vector2(6, 0) * u, 4 * u, Color("#9aa3ad"))
		"cng_kit":
			draw_rect(Rect2(c + Vector2(-6, -12) * u, Vector2(12, 24) * u), Color("#4f9d4a"))
			draw_rect(Rect2(c + Vector2(-2, -15) * u, Vector2(4, 4) * u), Color("#c9c2b0"))
		"dash_charm":
			for i in 6:
				var a := PI * 0.15 + i * PI * 0.14
				draw_circle(c + Vector2(cos(a), sin(a)) * 11 * u + Vector2(0, -6) * u, 2.6 * u, Color("#f4f1ea"))
			draw_circle(c + Vector2(0, 8) * u, 3 * u, Color("#e8513a"))
		"paint":
			draw_rect(Rect2(c + Vector2(-8, -6) * u, Vector2(16, 16) * u), Color("#c9c2b0"))
			draw_circle(c + Vector2(0, -6) * u, 8 * u, Color("#f2c230"))
			draw_rect(Rect2(c + Vector2(-8, -6) * u, Vector2(16, 3) * u), Color("#26232e"))
		_:
			draw_circle(c, 10 * u, Color("#f2c230"))
