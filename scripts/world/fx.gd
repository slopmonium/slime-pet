class_name Fx
extends Node2D
## Little particles: hearts, slime droplets, crumbs, sparkles, sleepy z's,
## music notes, soap bubbles (which you can pop with a click), and puffs of
## snow or smoke.

enum P { HEART, DROP, CRUMB, SPARKLE, ZZZ, NOTE, BUBBLE, PUFF }

const NOTE_COLORS := [Color(1.0, 0.45, 0.65), Color(0.6, 0.45, 0.95), Color(0.35, 0.62, 1.0), Color(1.0, 0.62, 0.3)]

var ui := 1.0
var world := Rect2(0, 0, 1280, 720)

var _parts: Array[Dictionary] = []
var _bounds := Rect2()


func hearts(at: Vector2, n := 1) -> void:
	for i in n:
		var p := at + Vector2(randf_range(-16.0, 16.0), randf_range(-8.0, 4.0)) * ui
		var v := Vector2(randf_range(-25.0, 25.0), randf_range(-85.0, -60.0)) * ui
		_add(P.HEART, p, v, randf_range(1.2, 1.6), randf_range(7.0, 9.0) * ui, Color(1.0, 0.4, 0.6))


func drops(at: Vector2, color: Color, n: int, speed: float) -> void:
	for i in n:
		var dir := Vector2.from_angle(randf_range(-PI * 0.92, -PI * 0.08))
		var v := dir * speed * randf_range(0.45, 1.0)
		_add(P.DROP, at + Vector2(randf_range(-20.0, 20.0) * ui, 0.0), v, randf_range(1.0, 1.5), randf_range(2.5, 4.5) * ui, color)


func crumbs(at: Vector2, color: Color, n: int) -> void:
	for i in n:
		var v := Vector2(randf_range(-110.0, 110.0), randf_range(-220.0, -80.0)) * ui
		_add(P.CRUMB, at, v, randf_range(0.7, 1.1), randf_range(1.5, 2.6) * ui, color)


func sparkles(at: Vector2, n: int, color := Color(1.0, 0.95, 0.6)) -> void:
	for i in n:
		var v := Vector2.from_angle(randf() * TAU) * randf_range(40.0, 120.0) * ui
		_add(P.SPARKLE, at, v, randf_range(0.5, 0.9), randf_range(4.0, 7.0) * ui, color)


## A puff (of snow, of smoke): soft balls that billow out and fade.
func puff(at: Vector2, color: Color, n: int, size := 8.0) -> void:
	for i in n:
		var v := Vector2.from_angle(randf() * TAU) * randf_range(30.0, 110.0) * ui + Vector2(0.0, -20.0 * ui)
		_add(P.PUFF, at + v * 0.05, v, randf_range(0.45, 0.8), randf_range(0.6, 1.1) * size * ui, color)


func zzz(at: Vector2) -> void:
	_add(P.ZZZ, at, Vector2(20.0, -34.0) * ui, 2.2, 11.0 * ui, Color(0.55, 0.5, 0.85))


func note(at: Vector2) -> void:
	var v := Vector2(randf_range(-30.0, 30.0), randf_range(-70.0, -50.0)) * ui
	_add(P.NOTE, at, v, randf_range(1.4, 1.8), randf_range(7.0, 9.0) * ui, NOTE_COLORS.pick_random())
	_parts[-1].double = randf() < 0.35


func bubble(at: Vector2, radius: float) -> void:
	_add(P.BUBBLE, at, Vector2(randf_range(-12.0, 12.0), -34.0) * ui, randf_range(4.5, 6.5), radius, Color.WHITE)


## Pops a bubble under `p`, if there is one.
func pop_at(p: Vector2) -> bool:
	for part in _parts:
		if part.k == P.BUBBLE and part.life > 0.0 and (part.p as Vector2).distance_to(p) < part.s + 5.0 * ui:
			part.life = 0.0
			return true
	return false


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if _bounds.has_area():
		out.append(Shapes.rect(Shapes.snap_rect(_bounds.grow(4.0 * ui), 8.0)))


func _add(kind: P, pos: Vector2, vel: Vector2, life: float, size: float, color: Color) -> void:
	_parts.append({"k": kind, "p": pos, "v": vel, "life": life, "max": life, "s": size, "c": color, "r": randf() * TAU, "landed": false, "double": false})
	if _parts.size() > 120:
		_parts.pop_front()


## The window moved by `-offset`: keeps the particles where they are on the desktop.
func shift(offset: Vector2) -> void:
	for p in _parts:
		p.p += offset


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if _parts.is_empty():
		if _bounds.has_area():
			_bounds = Rect2()
			queue_redraw()
		return
	var floor_y := world.end.y - 1.0
	var bounds := Rect2()
	var first := true
	for p in _parts:
		p.life -= delta
		var pos: Vector2 = p.p
		var vel: Vector2 = p.v
		match p.k:
			P.HEART:
				vel.x = sin(p.life * 5.0 + p.r) * 22.0 * ui
				pos += vel * delta
			P.ZZZ:
				vel.x = sin(p.life * 3.0) * 18.0 * ui + 8.0 * ui
				pos += vel * delta
			P.SPARKLE:
				vel *= exp(-3.5 * delta)
				pos += vel * delta
				p.r += delta * 4.0
			P.PUFF:
				vel *= exp(-4.0 * delta)
				pos += vel * delta
				p.s += delta * 9.0 * ui
			P.NOTE:
				vel.x = sin(p.life * 4.0 + p.r) * 26.0 * ui
				pos += vel * delta
			P.BUBBLE:
				vel.x = lerpf(vel.x, sin(p.life * 1.7 + p.r) * 16.0 * ui, delta * 2.0)
				pos += vel * delta
				p.s += delta * 0.6 * ui
				pos.y = maxf(pos.y, world.position.y + p.s + 2.0)
			_:
				if not p.landed:
					vel.y += 1400.0 * delta
					pos += vel * delta
					p.r += delta * 8.0
					if pos.y >= floor_y:
						pos.y = floor_y
						vel = Vector2.ZERO
						p.landed = true
		p.p = pos
		p.v = vel
		var size: float = p.s
		var box := Rect2(pos - Vector2.ONE * size * 1.6, Vector2.ONE * size * 3.2)
		if p.k == P.ZZZ:
			box = Rect2(pos - Vector2(size, size * 2.5), Vector2(size * 2.5, size * 3.5))
		bounds = box if first else bounds.merge(box)
		first = false
	var pops: Array[Vector2] = []
	for p in _parts:
		if p.k == P.BUBBLE and p.life <= 0.0:
			pops.append(p.p)
	_parts = _parts.filter(func(p: Dictionary) -> bool: return p.life > 0.0)
	for at in pops:
		sparkles(at, 5, Color(0.85, 0.95, 1.0))
	_bounds = bounds
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	for p in _parts:
		var age: float = p.max - p.life
		var a := clampf(p.life / p.max * 1.8, 0.0, 1.0)
		var c: Color = p.c
		c.a *= a
		var pos: Vector2 = p.p
		var s: float = p.s
		match p.k:
			P.HEART:
				var grow := clampf(age * 7.0, 0.2, 1.0)
				draw_colored_polygon(Shapes.heart(pos, s * grow + 1.0), Color(0.7, 0.15, 0.35, c.a))
				draw_colored_polygon(Shapes.heart(pos, s * grow), c)
				draw_circle(pos + Vector2(-s * 0.35, -s * 0.15) * grow, s * 0.16 * grow, Color(1, 1, 1, 0.8 * a))
			P.DROP:
				if p.landed:
					draw_colored_polygon(Shapes.ellipse(pos, s * 1.5, s * 0.55, 0.0, 12), c)
				else:
					draw_circle(pos, s, c)
					draw_circle(pos + Vector2(-s, -s) * 0.35, s * 0.3, Color(1, 1, 1, 0.7 * a))
			P.CRUMB:
				draw_colored_polygon(Shapes.ellipse(pos, s, s * 0.75, p.r, 6), c)
			P.SPARKLE:
				draw_colored_polygon(Shapes.star(pos, s, s * 0.3, 4, p.r * 0.3), c)
			P.PUFF:
				var edge := c.darkened(0.25)
				edge.a = c.a * 0.5
				draw_circle(pos, s + 1.0 * ui, edge)
				draw_circle(pos, s, c)
				draw_circle(pos + Vector2(-0.3, -0.35) * s, s * 0.4, Color(1, 1, 1, 0.35 * c.a))
			P.NOTE:
				_draw_note(pos, s, c, p.double, a)
			P.BUBBLE:
				_draw_bubble(pos, s, age, p.r, minf(1.0, age * 3.0) * clampf(p.life * 4.0, 0.0, 1.0))
			P.ZZZ:
				var fs := int(s * (1.0 + age * 0.45))
				draw_string_outline(font, pos, "z", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(4.0 * ui)), Color(1, 1, 1, 0.85 * a))
				draw_string(font, pos, "z", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


func _draw_note(pos: Vector2, s: float, c: Color, double: bool, a: float) -> void:
	var halo := Color(1, 1, 1, 0.85 * a)
	var heads: Array[Vector2] = [pos]
	if double:
		heads = [pos + Vector2(-s * 0.55, s * 0.15), pos + Vector2(s * 0.55, -s * 0.1)]
	var tops: Array[Vector2] = []
	for h in heads:
		tops.append(h + Vector2(s * 0.38, -s * 1.5))
	for pass_i in 2:
		var col := halo if pass_i == 0 else c
		var grow := 1.6 * ui if pass_i == 0 else 0.0
		var w := 1.6 * ui + grow * 1.2
		for i in heads.size():
			var h := heads[i]
			draw_colored_polygon(Shapes.ellipse(h, s * 0.45 + grow, s * 0.33 + grow, -0.45, 12), col)
			draw_line(h + Vector2(s * 0.38, 0.0), tops[i], col, w, true)
		if double:
			draw_line(tops[0], tops[1], col, s * 0.28 + grow, true)
		else:
			draw_polyline(PackedVector2Array([tops[0], tops[0] + Vector2(s * 0.45, s * 0.4), tops[0] + Vector2(s * 0.4, s * 0.85)]), col, w, true)


func _draw_bubble(pos: Vector2, s: float, age: float, hue: float, a: float) -> void:
	var tint := Color.from_hsv(fmod(age * 0.15 + hue, 1.0), 0.35, 1.0, 0.55 * a)
	draw_circle(pos, s, Color(1, 1, 1, 0.1 * a))
	draw_arc(pos, s - 1.2 * ui, -0.4, PI * 1.1, 20, tint, 1.6 * ui, true)
	draw_arc(pos, s, 0.0, TAU, 28, Color(1, 1, 1, 0.75 * a), 1.3 * ui, true)
	draw_arc(pos, s * 0.62, PI * 1.08, PI * 1.42, 8, Color(1, 1, 1, 0.9 * a), maxf(1.5, s * 0.13), true)
