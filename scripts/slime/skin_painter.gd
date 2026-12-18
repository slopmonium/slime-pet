class_name SlimeSkinPainter
extends RefCounted
## Paints the slime's face and the snacks in its belly, with ordinary 2D
## drawing calls, into the two skin textures that the body shader wraps onto
## the front of the 3D body (slime_view.gd): the belly under the glossy
## highlights, the face over them. Coordinates are skin pixels; k = pixels per
## rest unit.

const HALF_W := SlimeShape.HALF_W
const HEIGHT := SlimeShape.HEIGHT
const INK := Color(0.16, 0.11, 0.22)
const MOUTH := Color(0.45, 0.14, 0.24)
const TONGUE := Color(1.0, 0.5, 0.6)
const BLUSH := Color(1.0, 0.42, 0.58, 0.45)
const BLUSH_FACES: PackedStringArray = ["happy", "chew", "wheee", "content", "sing", "puff", "blow", "melt", "yum"]
const NOSE := Color(1.0, 0.5, 0.62)
## As a cat, these faces keep their own mouth; the rest get a cat's "ω".
const CAT_KEEPS: PackedStringArray = ["happy", "wheee", "yum", "chew", "surprised", "yawn", "sleep", "sing", "blow", "sad", "dizzy", "melt"]

var _s: Slime


func _init(slime: Slime) -> void:
	_s = slime


## A face point: u = -1..1 across, v = 0 (feet) .. 1 (top), plus the gaze.
func _fp(u: float, v: float) -> Vector2:
	var p := _s.view.skin_point(Vector2(u * HALF_W, v * HEIGHT - _s.body.rc))
	return p + Vector2(_s.gaze.look.x * 3.5, _s.gaze.look.y * 3.0) * _s.view.skin_scale


func draw_belly(ci: CanvasItem, k: float) -> void:
	# Snacks being digested, seen through the jelly, plus a few bubbles.
	var col := _s.body_color()
	var tint := Color.WHITE.lerp(col, 0.45)
	var center := Vector2(0.0, 0.36 * HEIGHT - _s.body.rc)
	for b in _s.belly.items:
		var t: float = b.t
		var arrive := clampf(t / 0.3, 0.0, 1.0)
		var p: Vector2 = (b.from as Vector2).lerp(center, ease(arrive, -2.0))
		p += Vector2(sin(t * 2.0) * 2.0, cos(t * 1.7) * 1.5)
		var size := Food.BASE_RADIUS * (1.0 - ease(clampf(t / 4.0, 0.0, 1.0), 2.2)) * 0.85
		if size > 0.3:
			tint.a = 0.75 * (1.0 - clampf((t - 3.0), 0.0, 1.0))
			Food.draw_food(ci, b.kind, _s.view.skin_point(p), size * k, b.rot + t * 0.6, tint)
	# Slimelings merged into it, drifting from the side they came in by
	# toward the side they'll pop out of.
	if _s.toys != null:
		for kid: Slimeling in _s.toys.all("slimeling"):
			if not kid.in_big_slime():
				continue
			var r := Slimeling.RADIUS * kid.ui / maxf(_s.body.px, 0.01) * 0.85
			var t := kid.inside_for()
			var x := kid.came_from() * 0.75 * HALF_W
			x = lerpf(x, 0.0, ease(clampf(t / 0.5, 0.0, 1.0), 0.4))
			x = lerpf(x, kid.leaves_by() * 0.45 * HALF_W, ease(clampf(1.0 - kid.inside_left() / 1.2, 0.0, 1.0), 2.0))
			var p := center + Vector2(x + sin(t * 2.3) * 2.0, r * 0.15 + sin(t * 3.1) * 2.0)
			kid.draw_small(ci, _s.view.skin_point(p), r * k, col)
	var bubble_col := col.lightened(0.6)
	for bb in _s.belly.bubbles:
		var p := _s.view.skin_point(Vector2(bb.x * 0.8 * HALF_W, bb.y * HEIGHT - _s.body.rc))
		bubble_col.a = 0.55 * (1.0 - bb.y)
		ci.draw_arc(p, bb.r * k, 0.0, TAU, 10, bubble_col, 1.0 * k, true)


func draw_face(ci: CanvasItem, k: float) -> void:
	if _s.body.cube > 0.5:
		_draw_pixel_face(ci, k)
		return
	var le := _fp(-0.36, 0.5)
	var re := _fp(0.36, 0.5)
	var m := _fp(0.0, 0.33)
	var kind := _s.expression()
	var lw := 2.4 * k

	var blush := kind in BLUSH_FACES or _s.needs.happiness > 85.0 or (kind == "sleep" and _s.feelings.happy > 0.0)
	if blush:
		var big := 1.35 if kind == "puff" else 1.0
		var col := Color(BLUSH, 0.6) if kind == "puff" else BLUSH
		for side: float in [-1.0, 1.0]:
			ci.draw_colored_polygon(Shapes.ellipse(_fp(side * 0.6, 0.4), 5.2 * k * big, 2.8 * k * big, 0.0, 16), col)
	var cat := _s.form.is_cat()
	if cat:
		_draw_whiskers(ci, k)

	match kind:
		"happy", "chew", "wheee", "content", "sing", "yum":
			for e: Vector2 in [le, re]:
				ci.draw_arc(e + Vector2(0, 2.5 * k), 4.4 * k, PI + 0.5, TAU - 0.5, 10, INK, lw, true)
		"sleep":
			for e: Vector2 in [le, re]:
				ci.draw_arc(e + Vector2(0, -1.5 * k), 4.4 * k, 0.5, PI - 0.5, 10, INK, lw, true)
		"dizzy":
			for e: Vector2 in [le, re]:
				_draw_spiral(ci, e, k)
		"surprised":
			_draw_eye(ci, le, 1.25, 1.0, k)
			_draw_eye(ci, re, 1.25, 1.0, k)
		"tired", "melt":
			for e: Vector2 in [le, re]:
				ci.draw_colored_polygon(Shapes.half_ellipse(e + Vector2(0, -1.0 * k), 4.6 * k, 5.0 * k), INK)
				ci.draw_circle(e + Vector2(1.5 * k, 1.0 * k), 1.2 * k, Color(1, 1, 1, 0.8))
		"yawn":
			for e: Vector2 in [le, re]:
				ci.draw_line(e + Vector2(-4.0, 0.0) * k, e + Vector2(4.0, 0.0) * k, INK, lw, true)
		"puff", "blow":
			# Squeezed shut: > <
			for side: float in [-1.0, 1.0]:
				var e := le if side < 0.0 else re
				var tip := e + Vector2(-side * 2.5 * k, 0.0)
				ci.draw_polyline(PackedVector2Array([tip + Vector2(side * 5.0, -3.5) * k, tip, tip + Vector2(side * 5.0, 3.5) * k]), INK, lw, true)
		"focused":
			_draw_eye(ci, le, 1.05, 0.85, k)
			_draw_eye(ci, re, 1.05, 0.85, k)
			# Determined brows, low on the inside.
			ci.draw_line(le + Vector2(-5.0, -9.5) * k, le + Vector2(3.5, -7.0) * k, INK, 2.0 * k, true)
			ci.draw_line(re + Vector2(5.0, -9.5) * k, re + Vector2(-3.5, -7.0) * k, INK, 2.0 * k, true)
		_:
			var open := 1.0
			if _s.feelings.blink > 0.0:
				open = 1.0 - sin((1.0 - _s.feelings.blink / 0.15) * PI)
			_draw_eye(ci, le, 1.0, open, k)
			_draw_eye(ci, re, 1.0, open, k)
			if kind == "sad":
				ci.draw_line(le + Vector2(-4.5, -9.0) * k, le + Vector2(3.5, -11.5) * k, INK, 1.8 * k, true)
				ci.draw_line(re + Vector2(4.5, -9.0) * k, re + Vector2(-3.5, -11.5) * k, INK, 1.8 * k, true)

	if cat:
		_draw_nose(ci, m + Vector2(0.0, -4.6 * k), k)
		if not kind in CAT_KEEPS:
			_draw_cat_mouth(ci, m, k)
			return
	match kind:
		"happy", "wheee":
			_draw_open_mouth(ci, m, 5.0 * k)
		"yum":
			# Licking its lips: a little open mouth, its tongue going side to side.
			ci.draw_colored_polygon(Shapes.half_ellipse(m + Vector2(0, -1.8 * k), 4.4 * k, 3.6 * k), MOUTH)
			var lick := sin(_s.time * 7.0)
			ci.draw_colored_polygon(Shapes.ellipse(m + Vector2(lick * 2.4 * k, 1.4 * k), 2.6 * k, 2.1 * k, lick * 0.35, 12), TONGUE)
		"chew":
			if sin(_s.time * 20.0) > 0.0:
				ci.draw_colored_polygon(Shapes.ellipse(m, 3.0 * k, 2.4 * k, 0.0, 12), MOUTH)
			else:
				ci.draw_arc(m + Vector2(0, -2.0 * k), 3.2 * k, 0.4, PI - 0.4, 8, INK, 2.0 * k, true)
		"surprised":
			ci.draw_colored_polygon(Shapes.ellipse(m, 3.0 * k, 3.8 * k, 0.0, 14), MOUTH)
		"yawn":
			var open := sin(clampf(1.3 - _s.feelings.yawn, 0.0, 1.0) * PI)
			ci.draw_colored_polygon(Shapes.ellipse(m + Vector2(0, 1.0 * k), 4.0 * k, (1.5 + 5.0 * open) * k, 0.0, 14), MOUTH)
		"sleep":
			var breath := 0.5 + 0.5 * sin(_s.time * 1.5)
			ci.draw_colored_polygon(Shapes.ellipse(m, 1.8 * k, (1.0 + breath) * k, 0.0, 10), MOUTH)
		"sad":
			ci.draw_arc(m + Vector2(0, 3.0 * k), 3.4 * k, PI + 0.5, TAU - 0.5, 8, INK, 2.0 * k, true)
		"dizzy", "melt":
			var wave := PackedVector2Array()
			var speed := 6.0 if kind == "dizzy" else 2.0
			for i in 9:
				var x := (i / 8.0 - 0.5) * 9.0 * k
				wave.append(m + Vector2(x, sin(i * 1.6 + _s.time * speed) * 1.3 * k))
			ci.draw_polyline(wave, INK, 1.8 * k, true)
		"tired":
			ci.draw_line(m + Vector2(-2.5, 0.0) * k, m + Vector2(2.5, 0.0) * k, INK, 2.0 * k, true)
		"sing":
			var open := 0.5 + 0.5 * sin(_s.time * 9.0)
			ci.draw_colored_polygon(Shapes.ellipse(m + Vector2(0, 0.5 * k), 3.0 * k, (1.6 + 2.4 * open) * k, 0.0, 14), MOUTH)
		"puff":
			ci.draw_line(m + Vector2(-1.6, 0.0) * k, m + Vector2(1.6, 0.0) * k, INK, 2.0 * k, true)
		"blow":
			ci.draw_arc(m, 2.1 * k, 0.0, TAU, 12, INK, 1.8 * k, true)
		"focused":
			ci.draw_line(m + Vector2(-2.8, 0.5) * k, m + Vector2(2.8, -0.3) * k, INK, 2.0 * k, true)
		_:
			ci.draw_arc(m + Vector2(0, -2.6 * k), 3.6 * k, 0.35, PI - 0.35, 10, INK, 2.0 * k, true)


## Its face as a cube: blocky, like pixel art. Each "pixel" is `q` skin
## pixels (the cube's front is smaller than the gumdrop's, so the face shrinks
## onto it: q is about half a square of the cube's checks once it's there), and
## things are placed in pixels around the eyes and mouth.
func _draw_pixel_face(ci: CanvasItem, k: float) -> void:
	var q := 5.0 * k
	var le := _fp(-0.34, 0.52)
	var re := _fp(0.34, 0.52)
	var m := _fp(0.0, 0.3)
	var kind := _s.expression()
	var happy := kind in ["happy", "chew", "wheee", "content", "sing", "yum"]
	var shut := kind in ["sleep", "yawn", "tired", "melt", "puff", "blow"] or _s.feelings.blink > 0.0
	var px := func(at: Vector2, x: float, y: float, w: float, h: float, col: Color) -> void:
		ci.draw_rect(Rect2(at + Vector2(x, y) * q, Vector2(w, h) * q), col)

	if kind in BLUSH_FACES or _s.needs.happiness > 85.0:
		for e: Vector2 in [le, re]:
			px.call(e, -1.0 if e == le else 0.0, 1.5, 2.0, 1.0, BLUSH)
	for e: Vector2 in [le, re]:
		if happy:  # ^ ^
			px.call(e, -1.5, 0.0, 1.0, 1.0, INK)
			px.call(e, -0.5, -1.0, 1.0, 1.0, INK)
			px.call(e, 0.5, 0.0, 1.0, 1.0, INK)
		elif shut:
			px.call(e, -1.0, 0.0, 2.0, 1.0, INK)
		elif kind == "dizzy":
			px.call(e, -1.0, -1.0, 2.0, 2.0, INK)
			px.call(e, -0.5, -0.5, 1.0, 1.0, Color(1, 1, 1, 0.9))
		else:
			var tall := 3.0 if kind == "surprised" else 2.0
			px.call(e, -1.0, -tall * 0.5, 2.0, tall, INK)
			px.call(e, 0.0, -tall * 0.5, 1.0, 1.0, Color(1, 1, 1, 0.95))

	if _s.form.is_cat():
		for side: float in [-1.0, 1.0]:
			for i in 2:
				px.call(m, 2.5 if side > 0.0 else -4.5, -1.5 + i * 1.5, 2.0, 0.5, Color(INK, 0.75))
		px.call(m, -0.5, -1.5, 1.0, 0.5, NOSE)
		if not kind in CAT_KEEPS:  # "w"
			px.call(m, -1.5, -0.5, 0.5, 0.5, INK)
			px.call(m, -1.0, 0.0, 0.5, 0.5, INK)
			px.call(m, -0.5, -0.5, 1.0, 0.5, INK)
			px.call(m, 0.5, 0.0, 0.5, 0.5, INK)
			px.call(m, 1.0, -0.5, 0.5, 0.5, INK)
			return
	match kind:
		"happy", "wheee", "sing", "yum":
			px.call(m, -1.0, -0.5, 2.0, 1.5, MOUTH)
			px.call(m, -0.5, 0.5, 1.0, 0.5, TONGUE)
		"chew":
			px.call(m, -0.5, -0.5, 1.0, 1.0 if sin(_s.time * 20.0) > 0.0 else 0.5, MOUTH)
		"surprised", "yawn":
			px.call(m, -0.5, -0.5, 1.0, 1.5, MOUTH)
		"sleep", "blow":
			px.call(m, -0.5, -0.5, 1.0, 1.0, MOUTH)
		"sad":
			px.call(m, -1.0, 0.0, 2.0, 0.5, INK)
			px.call(m, -1.5, 0.5, 0.5, 0.5, INK)
			px.call(m, 1.0, 0.5, 0.5, 0.5, INK)
		"tired", "puff", "focused", "dizzy", "melt":
			px.call(m, -1.0, 0.0, 2.0, 0.5, INK)
		_:  # A little smile.
			px.call(m, -1.5, -0.5, 0.5, 0.5, INK)
			px.call(m, -1.0, 0.0, 2.0, 0.5, INK)
			px.call(m, 1.0, -0.5, 0.5, 0.5, INK)


## A cat's whiskers: three a side, fanning out from its cheeks past the
## edges of its face, swaying a little.
func _draw_whiskers(ci: CanvasItem, k: float) -> void:
	var col := Color(INK, 0.75)
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var fan := (i - 1.0) * 0.07
			var sway := sin(_s.time * 1.7 + i * 1.3 + side) * 0.012
			var from := _fp(side * 0.5, 0.37 - (i - 1.0) * 0.025)
			var mid := _fp(side * 0.8, 0.385 - fan * 0.8 + sway)
			var to := _fp(side * 1.08, 0.37 - fan * 1.9 + sway * 2.0)
			ci.draw_polyline(PackedVector2Array([from, mid, to]), col, 1.3 * k, true)


## A little pink nose, a rounded triangle pointing down.
func _draw_nose(ci: CanvasItem, c: Vector2, k: float) -> void:
	var tri := PackedVector2Array([c + Vector2(-2.3, -1.0) * k, c + Vector2(2.3, -1.0) * k, c + Vector2(0.0, 1.4) * k])
	ci.draw_colored_polygon(tri, NOSE)
	tri.append(tri[0])
	ci.draw_polyline(tri, Color(INK, 0.6), 0.9 * k, true)


## A cat's mouth: "ω", hanging from its nose.
func _draw_cat_mouth(ci: CanvasItem, m: Vector2, k: float) -> void:
	var top := m + Vector2(0.0, -3.0 * k)
	ci.draw_line(top, top + Vector2(0.0, 1.6 * k), INK, 1.8 * k, true)
	for side: float in [-1.0, 1.0]:
		ci.draw_arc(top + Vector2(side * 2.5 * k, 0.9 * k), 2.5 * k, 0.15, PI - 0.15, 10, INK, 1.8 * k, true)


func _draw_eye(ci: CanvasItem, c: Vector2, scale: float, open: float, k: float) -> void:
	var rx := 4.6 * k * scale
	var ry := 6.4 * k * scale * open
	if ry < 1.2 * k:
		ci.draw_line(c - Vector2(rx, 0.0), c + Vector2(rx, 0.0), INK, 2.2 * k, true)
		return
	ci.draw_colored_polygon(Shapes.ellipse(c, rx, ry, 0.0, 20), INK)
	ci.draw_circle(c + Vector2(rx * 0.3, -ry * 0.38), rx * 0.42, Color(1, 1, 1, 0.95))
	ci.draw_circle(c + Vector2(-rx * 0.32, ry * 0.36), rx * 0.18, Color(1, 1, 1, 0.7))


func _draw_open_mouth(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_colored_polygon(Shapes.half_ellipse(c + Vector2(0, -r * 0.35), r, r), MOUTH)
	ci.draw_colored_polygon(Shapes.half_ellipse(c + Vector2(0, r * 0.2), r * 0.55, r * 0.4), TONGUE)


func _draw_spiral(ci: CanvasItem, c: Vector2, k: float) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var f := i / 23.0
		var a := f * TAU * 2.2 + _s.time * 7.0
		pts.append(c + Vector2(cos(a), sin(a)) * f * 5.2 * k)
	ci.draw_polyline(pts, INK, 1.8 * k, true)
