class_name Portrait
extends Control
## A painted bust of a story character, drawn from the "look" in
## data/story/story.json: skin, hair, facial hair, headwear, glasses and
## clothes, lit from the top left with soft brushy edges and a faint grain,
## on a wash of the character's colour. Everything is drawn in code, so it
## costs nothing to download and scales to any size.

const LIGHT := Vector2(-0.6, -0.8)

var who := ""
## Expression: "", smile, laugh, sad, angry, worried or surprised.
var mood := ""
## While true the mouth moves as if speaking (story scenes).
var talking := false
## Blink and talk on their own; off for still portraits such as the People page.
var animate := false
var _blink := 0.0       # > 0 while the eyes are shut
var _next_blink := 2.5
var _talk_t := 0.0
var _open := 0.0        # how far the mouth is open, 0..1
var _rng := RandomNumberGenerator.new()
var _u := 1.0   # side of the square we paint in, in pixels
var _o := Vector2.ZERO


func _init() -> void:
	clip_contents = true
	# stay square in boxes, so the overflow clip is the painted card's edge
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_character(id: String, new_mood := "") -> void:
	who = id
	mood = new_mood
	queue_redraw()


func _process(delta: float) -> void:
	if not animate or who == "" or not is_visible_in_tree():
		return
	var dirty := false
	_next_blink -= delta
	if _next_blink <= 0.0:
		_blink = 0.13
		_next_blink = randf_range(2.0, 5.0)
		dirty = true
	elif _blink > 0.0:
		_blink -= delta
		dirty = dirty or _blink <= 0.0
	var target := 0.0
	if talking:
		_talk_t += delta
		# syllable-ish flaps: two mixed rates read as speech, not a metronome
		target = clampf(0.55 + 0.45 * sin(_talk_t * 17.0) * sin(_talk_t * 6.3 + 1.0), 0.0, 1.0)
	var o := snappedf(target, 0.25)
	if o != _open:
		_open = o
		dirty = true
	if dirty:
		queue_redraw()


func _draw() -> void:
	if who == "":
		return
	var ch := Story.character(who)
	var look: Dictionary = ch.get("look", {})
	_rng.seed = hash(who)
	_u = minf(size.x, size.y)
	_o = (size - Vector2(_u, _u)) * 0.5
	var accent := Color(ch.get("color", "#dedad0"))
	_card(accent)
	if look.is_empty():
		_initials(ch)
		return
	var skin := Color(look.get("skin", "#a87452"))
	var hair := Color(look.get("hair_color", "#1e1a1c"))
	var outfit := Color(look.get("outfit_color", "#3e6fc4"))
	var head_col := Color(look.get("head_color", "#f4f1ea"))
	var age := int(look.get("age", 30))
	var female: bool = look.get("female", false)
	var head_kind := String(look.get("head", ""))
	var hair_kind := String(look.get("hair", "short"))
	# behind the head: long hair, a hijab or dupatta falling to the shoulders
	if head_kind == "hijab":
		_shape(_ellipse(Vector2(0.5, 0.5), 0.25, 0.33, 0.0, 0.012), head_col, 0.25)
	elif hair_kind in ["long", "bob", "bun"]:
		var drop := 0.36 if hair_kind == "long" else 0.25
		_shape(_ellipse(Vector2(0.5, 0.36 + drop * 0.35), 0.2, 0.17 + drop * 0.45, 0.0, 0.02), hair, 0.2)
	_torso(String(look.get("outfit", "shirt")), outfit, skin, look)
	if head_kind == "dupatta":
		_shape(_ellipse(Vector2(0.5, 0.62), 0.27, 0.2, 0.0, 0.02), head_col, 0.22)
	# neck and ears
	_shape(PackedVector2Array([Vector2(0.43, 0.52), Vector2(0.57, 0.52), Vector2(0.585, 0.7), Vector2(0.415, 0.7)]), skin.darkened(0.18), 0.12)
	if head_kind != "hijab":
		_shape(_ellipse(Vector2(0.345, 0.43), 0.03, 0.045, 0.0, 0.0), skin.darkened(0.08), 0.15)
		_shape(_ellipse(Vector2(0.655, 0.43), 0.03, 0.045, 0.0, 0.0), skin.darkened(0.12), 0.15)
	# head
	var jaw := 0.2 if not female else 0.19
	_shape(_head(jaw, female), skin, 0.28)
	_face(look, skin, hair, age, female)
	_rng.seed = hash(who) + 7   # the face varies by mood and blink; keep the rest steady
	_facial_hair(String(look.get("face", "")), hair if not String(look.get("face", "")).begins_with("white") else Color("#ece8e0"), skin, age)
	_hair_front(hair_kind, hair, head_kind)
	_headwear(head_kind, head_col)
	if look.get("glasses", false) or look.get("shades", false):
		_glasses(look.get("shades", false))
	if look.get("sepia", false):
		_sepia()
	_grain()
	# frame
	draw_rect(Rect2(_o, Vector2(_u, _u)), accent.darkened(0.6), false, maxf(2.0, _u * 0.02))


# ------------------------------------------------------------------ pieces

func _card(accent: Color) -> void:
	var top := accent.lerp(Color("#f6efe0"), 0.35)
	var bottom := accent.darkened(0.35)
	draw_polygon(_px(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])),
		PackedColorArray([top, top.darkened(0.08), bottom, bottom.lightened(0.05)]))
	# a few loose brush washes
	for i in 7:
		var c := Vector2(_rng.randf_range(0.05, 0.95), _rng.randf_range(0.05, 0.95))
		var col := accent.lerp(Color.WHITE if _rng.randf() < 0.5 else Color.BLACK, 0.3)
		col.a = 0.13
		_fill(_px(_ellipse(c, _rng.randf_range(0.12, 0.3), _rng.randf_range(0.05, 0.12), _rng.randf_range(0, PI), 0.03)), col)


func _torso(kind: String, col: Color, skin: Color, look: Dictionary) -> void:
	var body := PackedVector2Array()
	for i in 25:
		var a := PI + PI * i / 24.0
		body.append(Vector2(0.5 + cos(a) * 0.45, 1.05 + sin(a) * 0.36))
	_shape(body, col, 0.3)
	match kind:
		"shirt":
			_shape(PackedVector2Array([Vector2(0.41, 0.66), Vector2(0.5, 0.78), Vector2(0.44, 0.8), Vector2(0.37, 0.69)]), col.lightened(0.18), 0.1)
			_shape(PackedVector2Array([Vector2(0.59, 0.66), Vector2(0.63, 0.69), Vector2(0.56, 0.8), Vector2(0.5, 0.78)]), col.lightened(0.1), 0.1)
			_shape(PackedVector2Array([Vector2(0.45, 0.66), Vector2(0.55, 0.66), Vector2(0.5, 0.76)]), skin.darkened(0.2), 0.05)
			_line([Vector2(0.5, 0.79), Vector2(0.5, 1.0)], col.darkened(0.3), 0.006)
		"kurta":
			_shape(PackedVector2Array([Vector2(0.42, 0.66), Vector2(0.58, 0.66), Vector2(0.58, 0.7), Vector2(0.42, 0.7)]), col.darkened(0.12), 0.08)
			_line([Vector2(0.5, 0.7), Vector2(0.5, 0.92)], col.darkened(0.3), 0.006)
			for y in [0.75, 0.81, 0.87]:
				draw_circle(_p(Vector2(0.5, y)), _u * 0.008, col.lightened(0.4))
		"tshirt":
			_shape(_ellipse(Vector2(0.5, 0.67), 0.085, 0.04, 0.0, 0.0), col.darkened(0.25), 0.05)
			_shape(_ellipse(Vector2(0.5, 0.66), 0.07, 0.03, 0.0, 0.0), skin.darkened(0.2), 0.05)
		"suit":
			_shape(PackedVector2Array([Vector2(0.44, 0.66), Vector2(0.56, 0.66), Vector2(0.53, 1.0), Vector2(0.47, 1.0)]), Color("#f1ede4"), 0.06)
			_shape(PackedVector2Array([Vector2(0.485, 0.7), Vector2(0.515, 0.7), Vector2(0.525, 0.9), Vector2(0.5, 0.94), Vector2(0.475, 0.9)]), Color(look.get("tie", "#7a2e3a")), 0.1)
			_shape(PackedVector2Array([Vector2(0.44, 0.66), Vector2(0.49, 0.95), Vector2(0.36, 0.8), Vector2(0.4, 0.68)]), col.lightened(0.12), 0.12)
			_shape(PackedVector2Array([Vector2(0.56, 0.66), Vector2(0.6, 0.68), Vector2(0.64, 0.8), Vector2(0.51, 0.95)]), col.lightened(0.06), 0.12)
		"uniform":
			_shape(PackedVector2Array([Vector2(0.43, 0.66), Vector2(0.5, 0.75), Vector2(0.57, 0.66), Vector2(0.6, 0.7), Vector2(0.5, 0.8), Vector2(0.4, 0.7)]), col.lightened(0.12), 0.08)
			_shape(PackedVector2Array([Vector2(0.14, 0.78), Vector2(0.3, 0.72), Vector2(0.31, 0.75), Vector2(0.15, 0.81)]), col.darkened(0.25), 0.05)
			_shape(PackedVector2Array([Vector2(0.86, 0.78), Vector2(0.7, 0.72), Vector2(0.69, 0.75), Vector2(0.85, 0.81)]), col.darkened(0.25), 0.05)
			draw_rect(Rect2(_p(Vector2(0.6, 0.84)), Vector2(_u * 0.1, _u * 0.07)), col.darkened(0.15))
			draw_circle(_p(Vector2(0.37, 0.87)), _u * 0.02, Color("#e0b850"))
		"sherwani":
			_shape(PackedVector2Array([Vector2(0.42, 0.64), Vector2(0.58, 0.64), Vector2(0.58, 0.71), Vector2(0.42, 0.71)]), col.darkened(0.08), 0.1)
			_line([Vector2(0.5, 0.71), Vector2(0.5, 1.0)], col.darkened(0.25), 0.005)
			for y in [0.76, 0.83, 0.9, 0.97]:
				draw_circle(_p(Vector2(0.5, y)), _u * 0.009, Color("#d9b24a"))
	if look.get("chain", false):
		_line([Vector2(0.42, 0.67), Vector2(0.46, 0.8), Vector2(0.5, 0.83), Vector2(0.54, 0.8), Vector2(0.58, 0.67)], Color("#e0b850"), 0.008)


func _head(jaw: float, female: bool) -> PackedVector2Array:
	# an egg: rounder at the crown, narrowing to the chin
	var pts := PackedVector2Array()
	var n := 36
	for i in n:
		var a := TAU * i / n
		var x := cos(a)
		var y := sin(a)
		var rx := 0.155 if y < 0.0 else lerpf(0.155, 0.155 * (0.7 if female else 0.78), y * y)
		var ry := 0.18 if y < 0.0 else jaw
		pts.append(Vector2(0.5 + x * rx, 0.42 + y * ry) + _jit(0.003))
	return pts


func _face(look: Dictionary, skin: Color, hair: Color, age: int, female: bool) -> void:
	var brow := hair if age < 55 else hair.lerp(Color("#d8d2c8"), 0.6)
	if look.get("hair", "") == "bald" and age > 60:
		brow = Color("#e0dad0")
	# brows
	var inner := 0.0   # + lowers the inner ends (a frown), - raises them (worry)
	var lift := 0.0
	match mood:
		"angry": inner = 0.014
		"sad", "worried": inner = -0.014
		"surprised": lift = -0.014
		"laugh": lift = -0.004
	for s in [-1.0, 1.0]:
		var a := Vector2(0.5 + s * 0.035, 0.395 + inner + lift)
		var b := Vector2(0.5 + s * 0.105, 0.39 + (0.004 if female else 0.0) + lift)
		_line([a, (a + b) * 0.5 + Vector2(0, -0.012), b], brow, 0.012 if not female else 0.008)
	# eyes
	for s in [-1.0, 1.0]:
		var c := Vector2(0.5 + s * 0.068, 0.425)
		if not look.get("shades", false) and (_blink > 0.0 or mood == "laugh"):
			# shut (a blink) or creased with laughter
			var bend := -0.008 if mood == "laugh" else 0.004
			_line([c + Vector2(-0.03, 0.0), c + Vector2(0, bend), c + Vector2(0.03, 0.0)], skin.darkened(0.55), 0.006)
		elif not look.get("shades", false):
			var ry := 0.013
			match mood:
				"surprised": ry = 0.017
				"angry", "smile": ry = 0.010
			_shape(_ellipse(c, 0.03, ry, 0.0, 0.0), Color("#f3ece2"), 0.0)
			draw_circle(_p(c + Vector2(s * -0.004, 0.001)), _u * 0.011, Color("#3a2618"))
			draw_circle(_p(c + Vector2(s * -0.004, 0.001)), _u * 0.005, Color("#120c0a"))
			draw_circle(_p(c + Vector2(-0.007, -0.004)), _u * 0.003, Color(1, 1, 1, 0.8))
			_line([c + Vector2(-0.032, -0.004), c + Vector2(0, -0.016), c + Vector2(0.032, -0.004)], skin.darkened(0.5), 0.005 if not female else 0.008)
	# nose: a shadow down the lit side and the nostrils
	_line([Vector2(0.515, 0.43), Vector2(0.522, 0.49), Vector2(0.506, 0.505)], skin.darkened(0.32), 0.007)
	draw_circle(_p(Vector2(0.485, 0.503)), _u * 0.006, skin.darkened(0.45))
	draw_circle(_p(Vector2(0.517, 0.503)), _u * 0.006, skin.darkened(0.45))
	# mouth
	var lip := skin.darkened(0.3).lerp(Color("#a84a4a"), 0.45 if female else 0.15)
	var corner := 0.0   # - lifts the corners (smile), + drops them (sad)
	var open := _open * 0.016
	match mood:
		"smile": corner = -0.01
		"laugh":
			corner = -0.012
			open = maxf(open, 0.018)
		"sad": corner = 0.01
		"worried": corner = 0.005
		"surprised": open = maxf(open, 0.014)
	var l := Vector2(0.455, 0.546 + corner)
	var r := Vector2(0.545, 0.546 + corner)
	_shape(PackedVector2Array([l, Vector2(0.5, 0.538), r, Vector2(0.5, 0.562 + open)]), lip, 0.1)
	if open > 0.002:
		# the open mouth: dark inside with a hint of teeth
		_shape(PackedVector2Array([l + Vector2(0.008, 0.0), Vector2(0.5, 0.545), r - Vector2(0.008, 0.0), Vector2(0.5, 0.55 + open)]), Color("#3a1a1a"), 0.0)
		_line([l + Vector2(0.012, 0.001), Vector2(0.5, 0.548), r - Vector2(0.012, -0.001)], Color("#efe6da"), 0.004)
	else:
		_line([l, Vector2(0.5, 0.551 - corner * 0.3), r], skin.darkened(0.55), 0.004)
	if female:
		for s in [-1.0, 1.0]:
			var blush := Color("#e07a7a")
			blush.a = 0.18
			_fill(_px(_ellipse(Vector2(0.5 + s * 0.085, 0.49), 0.03, 0.018, 0.0, 0.0)), blush)
	if look.get("bindi", false):
		draw_circle(_p(Vector2(0.5, 0.375)), _u * 0.007, Color("#b8263a"))
	# age: forehead lines and the folds beside the mouth
	if age >= 50:
		var crease := skin.darkened(0.28)
		crease.a = 0.7
		_line([Vector2(0.44, 0.35), Vector2(0.5, 0.345), Vector2(0.56, 0.35)], crease, 0.004)
		_line([Vector2(0.455, 0.505), Vector2(0.44, 0.545)], crease, 0.004)
		_line([Vector2(0.545, 0.505), Vector2(0.56, 0.545)], crease, 0.004)
		if age >= 65:
			_line([Vector2(0.45, 0.335), Vector2(0.55, 0.335)], crease, 0.0035)
	if look.get("scar", false):
		_line([Vector2(0.58, 0.38), Vector2(0.6, 0.47)], skin.darkened(0.4), 0.006)


func _facial_hair(kind: String, col: Color, skin: Color, age: int) -> void:
	match kind:
		"stubble":
			var c := col
			c.a = 0.15
			_fill(_px(_jaw_band(0.5, 0.62, 0.015)), c)
		"moustache":
			_shape(PackedVector2Array([Vector2(0.45, 0.535), Vector2(0.5, 0.52), Vector2(0.55, 0.535), Vector2(0.55, 0.545), Vector2(0.5, 0.535), Vector2(0.45, 0.545)]), col, 0.05)
		"moustache_grand":
			_shape(PackedVector2Array([Vector2(0.4, 0.52), Vector2(0.45, 0.535), Vector2(0.5, 0.518), Vector2(0.55, 0.535), Vector2(0.6, 0.52), Vector2(0.585, 0.545), Vector2(0.5, 0.536), Vector2(0.415, 0.545)]), col, 0.05)
		"beard", "white_beard":
			_fill(_px(_jaw_band(0.505, 0.66, 0.02)), col)
			# the lips show through the beard
			_line([Vector2(0.475, 0.566), Vector2(0.525, 0.566)], skin.darkened(0.25), 0.01)
			_shape(PackedVector2Array([Vector2(0.45, 0.535), Vector2(0.5, 0.52), Vector2(0.55, 0.535), Vector2(0.55, 0.548), Vector2(0.5, 0.538), Vector2(0.45, 0.548)]), col.darkened(0.1), 0.05)
			# lips show through
			_line([Vector2(0.47, 0.552), Vector2(0.53, 0.552)], skin.darkened(0.35), 0.006)
		"goatee":
			_shape(_ellipse(Vector2(0.5, 0.6), 0.03, 0.03, 0.0, 0.004), col, 0.05)


## The lower face, from cheek line y0 down past the chin.
func _jaw_band(y0: float, chin: float, jit: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI * i / 12.0
		pts.append(Vector2(0.5 + cos(a) * 0.15, y0 + sin(a) * (chin - y0)) + _jit(jit * 0.3))
	pts.append(Vector2(0.36, y0 - 0.03))
	pts.append(Vector2(0.64, y0 - 0.03))
	# order the outline: right cheek, round the chin, left cheek
	var out := PackedVector2Array([Vector2(0.65, y0 - 0.04)])
	for i in 13:
		out.append(pts[i])
	out.append(Vector2(0.35, y0 - 0.04))
	return out


func _hair_front(kind: String, col: Color, head_kind: String) -> void:
	if head_kind == "hijab":
		return
	var crown := PackedVector2Array()
	match kind:
		"bald":
			for s in [-1.0, 1.0]:
				_shape(_ellipse(Vector2(0.5 + s * 0.15, 0.4), 0.02, 0.05, 0.0, 0.006), col, 0.1)
			return
		"long", "bob", "bun":
			crown = _cap(0.17, 0.12, 0.3)
			crown.append(Vector2(0.62, 0.36))
			crown.append(Vector2(0.5, 0.31))
			crown.append(Vector2(0.4, 0.37))
			if kind == "bun":
				_shape(_ellipse(Vector2(0.5, 0.22), 0.06, 0.05, 0.0, 0.006), col, 0.2)
		"side":
			crown = _cap(0.165, 0.11, 0.31)
			crown.append(Vector2(0.64, 0.34))
			crown.append(Vector2(0.44, 0.33))
			crown.append(Vector2(0.37, 0.37))
		"slick":
			crown = _cap(0.162, 0.1, 0.315)
			crown.append(Vector2(0.62, 0.33))
			crown.append(Vector2(0.38, 0.33))
		"curly", "spiky":
			crown = _cap(0.175, 0.13, 0.3)
			crown.append(Vector2(0.62, 0.34))
			crown.append(Vector2(0.38, 0.34))
		_:
			crown = _cap(0.16, 0.095, 0.315)
			crown.append(Vector2(0.62, 0.34))
			crown.append(Vector2(0.38, 0.34))
	_shape(crown, col, 0.3)
	if kind == "curly":
		for i in 14:
			var a := PI + PI * i / 13.0
			draw_circle(_p(Vector2(0.5 + cos(a) * 0.155, 0.31 + sin(a) * 0.115)), _u * 0.025, col.lightened(0.06 * (i % 2)))
	elif kind == "spiky":
		for i in 7:
			var x := 0.39 + i * 0.037
			_shape(PackedVector2Array([Vector2(x - 0.02, 0.24), Vector2(x, 0.19 + _rng.randf() * 0.02), Vector2(x + 0.02, 0.24)]), col, 0.1)
	# a few lit strands
	for i in 4:
		var x := 0.42 + i * 0.04
		var c := col.lightened(0.25)
		c.a = 0.5
		_line([Vector2(x, 0.23), Vector2(x - 0.02, 0.3)], c, 0.004)


## The top of the head, as a cap of the given half-width and height whose
## lower edge sits at y.
func _cap(rx: float, h: float, y: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 19:
		var a := PI + PI * i / 18.0
		pts.append(Vector2(0.5 + cos(a) * rx, y + 0.06 + sin(a) * (h + 0.06)) + _jit(0.003))
	return pts


func _headwear(kind: String, col: Color) -> void:
	match kind:
		"topi":
			_shape(_cap(0.15, 0.06, 0.27), col, 0.25)
			for i in 6:
				var x := 0.38 + i * 0.048
				_line([Vector2(x, 0.25), Vector2(x, 0.3)], col.darkened(0.15), 0.004)
		"cap_back":
			_shape(_cap(0.165, 0.09, 0.3), col, 0.3)
			_shape(PackedVector2Array([Vector2(0.33, 0.33), Vector2(0.67, 0.33), Vector2(0.66, 0.35), Vector2(0.34, 0.35)]), col.darkened(0.25), 0.05)
		"police":
			_shape(_cap(0.17, 0.08, 0.28), col, 0.3)
			_shape(PackedVector2Array([Vector2(0.33, 0.3), Vector2(0.67, 0.3), Vector2(0.64, 0.345), Vector2(0.36, 0.345)]), Color("#1d1a24"), 0.1)
			_shape(PackedVector2Array([Vector2(0.35, 0.29), Vector2(0.65, 0.29), Vector2(0.65, 0.305), Vector2(0.35, 0.305)]), Color("#c23b2e"), 0.0)
			draw_circle(_p(Vector2(0.5, 0.25)), _u * 0.018, Color("#e0b850"))
		"hijab", "dupatta":
			var outer := 0.205 if kind == "hijab" else 0.19
			var band := PackedVector2Array()
			for i in 21:
				var a := PI + PI * i / 20.0
				band.append(Vector2(0.5 + cos(a) * outer, 0.42 + sin(a) * (outer + 0.04)) + _jit(0.003))
			for i in 21:
				var a := TAU - PI * i / 20.0
				var inner := 0.135 if kind == "hijab" else 0.165
				band.append(Vector2(0.5 + cos(a) * inner, 0.4 + sin(a) * (inner - 0.02)))
			_shape(band, col, 0.3)
			if kind == "hijab":
				# under the chin
				_shape(PackedVector2Array([Vector2(0.295, 0.42), Vector2(0.37, 0.43), Vector2(0.42, 0.58), Vector2(0.5, 0.66), Vector2(0.58, 0.58), Vector2(0.63, 0.43), Vector2(0.705, 0.42), Vector2(0.68, 0.62), Vector2(0.5, 0.74), Vector2(0.32, 0.62)]), col.darkened(0.08), 0.2)


func _glasses(shades: bool) -> void:
	var rim := Color("#1d1a24")
	for s in [-1.0, 1.0]:
		var c := Vector2(0.5 + s * 0.068, 0.428)
		var r := Rect2(_p(c - Vector2(0.045, 0.028)), Vector2(_u * 0.09, _u * 0.056))
		if shades:
			draw_rect(r, Color(0.08, 0.08, 0.1, 0.92))
			draw_line(r.position + Vector2(r.size.x * 0.2, r.size.y * 0.3), r.position + Vector2(r.size.x * 0.5, r.size.y * 0.15), Color(1, 1, 1, 0.35), maxf(1.0, _u * 0.006))
		draw_rect(r, rim, false, maxf(1.0, _u * 0.007))
	_line([Vector2(0.477, 0.425), Vector2(0.523, 0.425)], rim, 0.006)


func _sepia() -> void:
	var c := Color("#a0784a")
	c.a = 0.38
	draw_rect(Rect2(_o, Vector2(_u, _u)), c)


func _grain() -> void:
	for i in 140:
		var p := Vector2(_rng.randf(), _rng.randf())
		var c := Color(0, 0, 0, 0.06) if _rng.randf() < 0.5 else Color(1, 1, 1, 0.06)
		draw_circle(_p(p), _u * _rng.randf_range(0.002, 0.006), c)


func _initials(ch: Dictionary) -> void:
	var font := get_theme_default_font()
	var s := ""
	for part in String(ch.get("name", who)).split(" "):
		if part.length() > 0 and s.length() < 2 and part[0] != "(":
			s += part[0]
	draw_string(font, _o + Vector2(0, _u * 0.62), s, HORIZONTAL_ALIGNMENT_CENTER, _u, int(_u * 0.3), Color("#1d1a24"))


# ------------------------------------------------------------------ painting helpers

func _p(v: Vector2) -> Vector2:
	# the figure is drawn a little larger than the card, anchored at the bottom
	# centre, so the face fills the frame; clip_contents trims the overflow
	return _o + ((v - Vector2(0.5, 1.0)) * 1.14 + Vector2(0.5, 1.0)) * _u


func _px(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in pts:
		out.append(_p(v))
	return out


func _jit(a: float) -> Vector2:
	return Vector2(_rng.randf_range(-a, a), _rng.randf_range(-a, a))


func _ellipse(c: Vector2, rx: float, ry: float, rot: float, jit: float) -> PackedVector2Array:
	jit = minf(jit, minf(rx, ry) * 0.25)   # a wobbly edge, never a folded one
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot) + _jit(jit))
	return pts


## Fill a shape lit from the top left: each corner is lighter or darker by
## how much it faces the light, which reads as soft painted form.
func _shape(pts: PackedVector2Array, col: Color, form: float) -> void:
	if pts.size() < 3:
		return
	var c := Vector2.ZERO
	for v in pts:
		c += v
	c /= pts.size()
	var cols := PackedColorArray()
	for v in pts:
		var n := (v - c).normalized()
		var k := n.dot(LIGHT.normalized())
		cols.append(col.lightened(k * form * 0.5) if k > 0.0 else col.darkened(-k * form))
	var px := _px(pts)
	if Geometry2D.triangulate_polygon(px).is_empty():
		_fill(px, col)   # odd outline: flat fill rather than nothing
		return
	draw_polygon(px, cols)


## A flat fill that never errors: a folded outline falls back to its hull.
func _fill(px: PackedVector2Array, col: Color) -> void:
	if Geometry2D.triangulate_polygon(px).is_empty():
		px = Geometry2D.convex_hull(px)
		if px.size() < 4:
			return
		px.remove_at(px.size() - 1)   # the hull repeats its first point
	draw_colored_polygon(px, col)


func _line(pts: Array, col: Color, w: float) -> void:
	var px := PackedVector2Array()
	for v in pts:
		px.append(_p(v))
	draw_polyline(px, col, maxf(1.0, _u * w), true)
