class_name Snowman
extends Toy
## A snowman the slime builds (snowman.gd in activities/): three snowballs,
## each rolled along the ground (growing as it rolls) and stacked, then coal
## eyes and buttons, a carrot nose, twig arms and, if the slime has knitted
## any, a scarf like its newest one. Snow falls round it while it's being
## built. It stands for a while, then the sun gets to it: it melts into a
## puddle with the carrot and the coal in it (Toy.happened "melting", then
## "melted"), and the slime is sad. Click it and a bit of snow puffs off.
##
## `position` is where it stands, on the floor.

enum Decor { EYES, NOSE, SMILE, BUTTONS, ARMS, SCARF }

const SIZES := [30.0, 22.0, 16.0]  # Each ball's radius when it's rolled (pixels at ui 1).
const SMALL := 6.0  # A snowball before it's rolled.
const STAND_TIME := 35.0  # Seconds it stands, built, before it starts to melt.
const MELT_TIME := 9.0
const PATCH := 90.0  # The snowy ground round it, half wide.
const FLAKES := 34
const COAL := Color(0.16, 0.15, 0.18)
const CARROT := Color(0.98, 0.55, 0.18)
const TWIG := Color(0.45, 0.3, 0.2)

## The balls: [where (window pixels), radius, on the snowman yet].
var balls: Array = []
var spin: PackedFloat32Array = []  # Each ball's roll (radians), for its markings.
var decor := 0  # How many of Decor it has.
var scarf_colors: Array[Color] = []  # [main, stripe], or none.
var melt := 0.0  # 0-1.
var melting := false
var snowing := true

var _built_t := -1.0  # When it was finished (its age), or -1.
var _wobble := 0.0
var _flakes: Array[Vector3] = []  # x, y (from the top of the snowfall), size.
var _toss: Array = []  # A ball flying up onto it: [index, from, t].


func _init() -> void:
	kind = "snowman"
	grabbable = false
	lifetime = STAND_TIME + MELT_TIME + 60.0
	play_limit = lifetime
	for i in FLAKES:
		_flakes.append(Vector3(randf_range(-1.0, 1.0), randf(), randf_range(0.6, 1.4)))


## Where ball `i` sits on the snowman (each a little sunk into the one under).
func stack_spot(i: int) -> Vector2:
	var y := position.y
	for k in i:
		y -= SIZES[k] * ui * 2.0 * (0.82 if k > 0 else 0.86)
	return Vector2(position.x, y - SIZES[i] * ui)


## How many balls are on it.
func stacked() -> int:
	var n := 0
	for b in balls:
		if b[2]:
			n += 1
	return n


func built() -> bool:
	return _built_t >= 0.0


## Starts ball `i` (the next one) as a small snowball at `at`.
func new_ball(at: Vector2) -> void:
	balls.append([at, SMALL * ui, false])
	spin.append(0.0)


## Rolls the newest ball to `x` along the floor: it grows (to `r`) and turns.
func roll(x: float, r: float) -> void:
	var b: Array = balls.back()
	var was: Vector2 = b[0]
	b[1] = r
	b[0] = Vector2(x, world.end.y - r)
	spin[spin.size() - 1] += (x - was.x) / maxf(r, 1.0)


## Puts the newest ball on: straight there (the bottom one), or tossed up.
func stack(toss: bool) -> void:
	var i := balls.size() - 1
	if toss:
		_toss = [i, balls[i][0], 0.0]
	else:
		_place(i)


func _place(i: int) -> void:
	balls[i][0] = stack_spot(i)
	balls[i][1] = SIZES[i] * ui
	balls[i][2] = true
	_wobble = 1.0
	happened.emit(&"snow_burst", balls[i][0] + Vector2(0.0, balls[i][1] * 0.6), 0)


## Whether a ball's flying up onto it.
func tossing() -> bool:
	return not _toss.is_empty()


## Adds the next decoration.
func add_decor() -> void:
	var last := Decor.SCARF if not scarf_colors.is_empty() else Decor.ARMS
	if decor > last:
		return
	decor += 1
	happened.emit(&"poof", stack_spot(2) + Vector2(0.0, 6.0 * ui), 0)
	if decor > last:
		_built_t = _age
		snowing = false


func decor_done() -> bool:
	return decor > (Decor.SCARF if not scarf_colors.is_empty() else Decor.ARMS)


func tick(delta: float) -> void:
	_wobble = maxf(_wobble - delta * 2.5, 0.0)
	if not _toss.is_empty():
		_toss[2] += delta / 0.55
		var i: int = _toss[0]
		var f: float = minf(_toss[2], 1.0)
		var from: Vector2 = _toss[1]
		var to := stack_spot(i)
		balls[i][0] = from.lerp(to, f) + Vector2(0.0, -sin(f * PI) * 50.0 * ui)
		balls[i][1] = SIZES[i] * ui
		spin[i] += delta * 6.0
		if f >= 1.0:
			_toss.clear()
			_place(i)
	if built():
		touched()  # It's still here, being a snowman.
		if not melting and _age - _built_t > STAND_TIME:
			start_melt()
	if melting:
		melt = minf(melt + delta / MELT_TIME, 1.0)
		if melt >= 1.0 and not _sent_away:
			happened.emit(&"melted", position, 0)
			send_away()
	queue_redraw()


func start_melt() -> void:
	if melting:
		return
	melting = true
	snowing = false
	happened.emit(&"melting", stack_spot(2), 0)


func click(at: Vector2) -> void:
	_wobble = 1.0
	happened.emit(&"snow_burst", at, 0)


func reach() -> float:
	return SIZES[0] * ui * 1.4


func hit(p: Vector2, slop: float) -> bool:
	for b in balls:
		if p.distance_to(b[0]) <= b[1] + slop:
			return true
	return false


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if _fade <= 0.0:
		return
	for b in balls:
		var r: float = b[1] + 6.0 * ui
		out.append(Shapes.ellipse((b[0] / 2.0).round() * 2.0, r, r, 0.0, 14))


func is_busy() -> bool:
	return snowing or melting or not _toss.is_empty() or _wobble > 0.0


# ---------------------------------------------------------------- Drawing


func _draw() -> void:
	var a := alpha()
	var u := ui
	var edge := Color(0.55, 0.62, 0.78, 0.8 * a)
	# The snowy ground (it melts too), and the puddle it melts into.
	var patch := PATCH * u * (1.0 - melt * 0.6)
	_ellipse(Vector2(0.0, -1.0 * u), patch, 5.0 * u * (1.0 - melt), Color(Snowball.SNOW, 0.9 * a * (1.0 - melt)))
	if melting:
		var pw := lerpf(10.0, 46.0, minf(melt * 1.5, 1.0)) * u
		_ellipse(Vector2(0.0, -1.5 * u), pw, pw * 0.16, Color(0.55, 0.75, 0.95, 0.6 * a))
		_ellipse(Vector2(-pw * 0.25, -2.0 * u), pw * 0.4, pw * 0.05, Color(1.0, 1.0, 1.0, 0.4 * a))
	# The balls (melting: smaller and lower, slumping).
	var sink := melt * melt
	var wob := sin(_age * 22.0) * _wobble * 2.5 * u
	for i in balls.size():
		var at: Vector2 = balls[i][0] - position
		var r: float = balls[i][1]
		if balls[i][2]:
			r *= 1.0 - sink * (0.75 + 0.08 * i)
			at = Vector2(at.x + wob * i * 0.5, lerpf(at.y, -r, sink))
			if r < 1.0:
				continue
		var squat := 1.0 - melt * 0.25
		_ball(at, r, squat, spin[i] if i < spin.size() else 0.0, edge, a)
	if balls.size() < 3 or not balls[2][2]:
		_draw_snow(a)
		return
	# The face and the rest, on the stacked balls.
	var head: Vector2 = balls[2][0] - position
	var hr: float = balls[2][1] * (1.0 - sink * 0.91)
	head = Vector2(head.x + wob, lerpf(head.y, -hr, sink))
	var mid: Vector2 = balls[1][0] - position
	var mr: float = balls[1][1] * (1.0 - sink * 0.83)
	mid = Vector2(mid.x + wob * 0.5, lerpf(mid.y, -mr, sink))
	var fall := clampf((melt - 0.55) / 0.45, 0.0, 1.0)  # The bits drop into the puddle.
	var floor_y := -2.5 * u
	if decor > Decor.ARMS:
		for side in [-1.0, 1.0]:
			var root := mid + Vector2(side * mr * 0.85, -mr * 0.2)
			var tip := root + Vector2(side * 22.0, -12.0 + 18.0 * melt).rotated(side * melt * 0.6) * u
			root = root.lerp(Vector2(side * 18.0 * u, floor_y), fall)
			tip = tip.lerp(Vector2(side * 34.0 * u, floor_y), fall)
			draw_line(root, tip, Color(TWIG, a), 2.2 * u, true)
			var twig := root.lerp(tip, 0.7)
			draw_line(twig, twig + (tip - root).normalized().rotated(-side * 0.7) * 7.0 * u, Color(TWIG, a), 1.6 * u, true)
	if decor > Decor.SCARF and scarf_colors.size() == 2:
		var neck := head + Vector2(0.0, hr * 0.92)
		var w := hr * 1.05
		var band := PackedVector2Array([neck + Vector2(-w, -3.0 * u), neck + Vector2(w, -3.0 * u), neck + Vector2(w * 0.95, 3.5 * u), neck + Vector2(-w * 0.95, 3.5 * u)])
		if fall < 1.0:
			draw_colored_polygon(band, Color(scarf_colors[0], a * (1.0 - fall)))
			draw_line(neck + Vector2(-w * 0.97, 0.3 * u), neck + Vector2(w * 0.97, 0.3 * u), Color(scarf_colors[1], a * (1.0 - fall)), 1.6 * u)
			var tail := PackedVector2Array([neck + Vector2(w * 0.35, 1.0 * u), neck + Vector2(w * 0.75, 1.0 * u), neck + Vector2(w * 0.85, 15.0 * u), neck + Vector2(w * 0.45, 14.0 * u)])
			draw_colored_polygon(tail, Color(scarf_colors[0], a * (1.0 - fall)))
	if decor > Decor.BUTTONS:
		for k in 3:
			var p := mid + Vector2(0.0, (-0.5 + k * 0.42) * mr)
			draw_circle(p.lerp(Vector2((k - 1) * 9.0 * u, floor_y), fall), 2.1 * u, Color(COAL, a))
	if decor > Decor.EYES:
		for side in [-1.0, 1.0]:
			var p := head + Vector2(side * hr * 0.36, -hr * 0.2)
			draw_circle(p.lerp(Vector2(side * 6.0 * u, floor_y), fall), 1.9 * u, Color(COAL, a))
	if decor > Decor.SMILE:
		for k in 5:
			var ang := lerpf(0.55, PI - 0.55, k / 4.0)
			var p := head + Vector2(cos(ang) * hr * 0.5, sin(ang) * hr * 0.42 + hr * 0.08)
			draw_circle(p.lerp(Vector2((k - 2) * 5.0 * u + 14.0 * u, floor_y), fall), 1.1 * u, Color(COAL, a))
	if decor > Decor.NOSE:
		var base := head + Vector2(hr * 0.05, hr * 0.02)
		var tip := base + Vector2(13.0, 2.0 + 8.0 * melt) * u
		var off := Vector2(-4.0 * u, floor_y) - base
		base += off * fall
		tip += off * fall
		var side := (tip - base).orthogonal().normalized() * 2.4 * u
		draw_colored_polygon(PackedVector2Array([base + side, tip, base - side]), Color(CARROT, a))
		draw_line(base.lerp(tip, 0.35) + side * 0.6, base.lerp(tip, 0.35) - side * 0.6, Color(CARROT.darkened(0.3), a), 0.8 * u)
	_draw_snow(a)


func _ball(at: Vector2, r: float, squat: float, turn: float, edge: Color, a: float) -> void:
	var pts := PackedVector2Array()
	for k in 28:
		var ang := TAU * k / 28.0
		var p := Vector2(cos(ang) * r * (2.0 - squat), sin(ang) * r * squat)
		pts.append(at + p + Vector2(0.0, r * (1.0 - squat)))
	draw_colored_polygon(pts, Color(Snowball.SNOW, a))
	pts.append(pts[0])
	draw_polyline(pts, edge, maxf(1.0, 1.2 * ui), true)
	# Shade underneath, and a few lumps that turn as it rolls.
	var shade := PackedVector2Array()
	for k in 13:
		var ang := lerpf(0.15, PI - 0.15, k / 12.0)
		shade.append(at + Vector2(cos(ang) * r * 0.92 * (2.0 - squat), sin(ang) * r * 0.92 * squat + r * (1.0 - squat)))
	for k in 13:
		var ang := lerpf(PI - 0.3, 0.3, k / 12.0)
		shade.append(at + Vector2(cos(ang) * r * 0.75, sin(ang) * r * 0.45 + r * 0.25))
	draw_colored_polygon(shade, Color(Snowball.SHADE, 0.45 * a))
	for k in 3:
		var ang := turn + k * TAU / 3.0
		var p := at + Vector2(cos(ang), sin(ang)) * r * 0.55
		draw_arc(p, r * 0.16, ang, ang + 2.2, 6, Color(Snowball.SHADE, 0.6 * a), maxf(1.0, 0.9 * ui), true)


func _draw_snow(a: float) -> void:
	if not snowing and melt > 0.0:
		return
	var fade := 1.0 if snowing else clampf(1.0 - (_age - _built_t) / 3.0, 0.0, 1.0)
	if fade <= 0.0:
		return
	var h := 260.0 * ui
	for f in _flakes:
		var y := fmod(f.y * h + _age * 38.0 * ui * f.z, h)
		var x := f.x * (PATCH + 40.0) * ui + sin(_age * 1.3 + f.y * 9.0) * 6.0 * ui
		var p := Vector2(x, -h + y)
		var edge_fade := minf(y / (40.0 * ui), 1.0) * minf((h - y) / (20.0 * ui), 1.0)
		draw_circle(p, 1.6 * ui * f.z, Color(1.0, 1.0, 1.0, 0.85 * a * fade * edge_fade))


func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	if rx <= 0.5 or ry <= 0.2:
		return
	var pts := PackedVector2Array()
	for k in 24:
		var ang := TAU * k / 24.0
		pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
	draw_colored_polygon(pts, col)
