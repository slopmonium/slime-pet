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
	built_from_parts = true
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
	_draw_parts()


## The falling snow, in front of it.
func _draw_over(ci: CanvasItem) -> void:
	_draw_snow(ci, alpha())


## Its shapes (Flat3D): a thin layer of snow on the floor, the balls, and on
## them coal eyes, a carrot nose, a coal smile and buttons, twig arms and a
## scarf. Melting, the balls shrink, slump and sink, a puddle spreads, and
## the bits drop into it.
func parts() -> Array[Flat3D.Part]:
	var u := ui
	var out: Array[Flat3D.Part] = []
	var snow := Color(0.97, 0.98, 1.0)
	# The snow on the floor, and the puddle.
	var patch := PATCH * u * (1.0 - melt * 0.6)
	if melt < 0.98:
		var ground := Flat3D.rod(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 2.0 * u * (1.0 - melt), 0.0), 1.0, snow)
		ground.xf.basis = Basis.from_scale(Vector3(patch, 2.0 * u * (1.0 - melt) + 0.1, 7.0 * u))
		ground.outline = false
		ground.shade = 0.85
		ground.bias = -1000.0
		out.append(ground)
	if melting:
		var pw := lerpf(10.0, 46.0, minf(melt * 1.5, 1.0)) * u
		var pool := Flat3D.rod(Vector3.ZERO, Vector3(0.0, 1.0, 0.0), 1.0, Color(0.55, 0.75, 0.95), Flat3D.Kind.CYLINDER, 0.9)
		pool.xf = Transform3D(Basis.from_scale(Vector3(pw, 1.2 * u, pw * 0.3)), Vector3(0.0, 0.6 * u, 0.0))
		pool.outline = false
		pool.bias = -900.0
		out.append(pool)
	var sink := melt * melt
	var wob := sin(_age * 22.0) * _wobble * 2.5 * u
	var wide := 1.0 + melt * 0.3
	var squat := 1.0 - melt * 0.25
	var centres: Array[Vector3] = []
	var radii: Array[float] = []
	for i in balls.size():
		var at: Vector2 = balls[i][0] - position
		var r: float = balls[i][1]
		if balls[i][2]:
			r *= 1.0 - sink * (0.75 + 0.08 * i)
			at = Vector2(at.x + wob * i * 0.5, lerpf(at.y, -r * squat, sink))
		centres.append(Vector3(at.x, -at.y, 0.0))
		radii.append(r)
		if r < 1.0:
			continue
		var turn := Basis(Vector3.BACK, -(spin[i] if i < spin.size() else 0.0))
		out.append(Flat3D.ball(centres[i], Vector3(r * wide, r * squat, r * wide), snow, 0.0, turn))
		out.back().shade = 0.8
	if balls.size() < 3 or not balls[2][2]:
		return out
	var head := centres[2]
	var hr := radii[2]
	var mid := centres[1]
	var mr := radii[1]
	var fall := clampf((melt - 0.55) / 0.45, 0.0, 1.0)  # The bits drop into the puddle.
	var floor_at := func(x: float) -> Vector3: return Vector3(x * u, 1.5 * u, 4.0 * u)
	# A point on a ball's surface toward `dir` (x right, y up; it's on the front).
	var on := func(c: Vector3, r: float, dir: Vector2) -> Vector3:
		var d := Vector3(dir.x, dir.y, sqrt(maxf(1.0 - dir.length_squared(), 0.0)))
		return c + Vector3(d.x * wide, d.y * squat, d.z * wide) * r
	if decor > Decor.ARMS:
		for side in [-1.0, 1.0]:
			var root: Vector3 = on.call(mid, mr, Vector2(side * 0.85, 0.2))
			var tip := root + Vector3(side * 22.0, 12.0 - 18.0 * melt, -4.0).rotated(Vector3.BACK, -side * melt * 0.6) * u
			root = root.lerp(floor_at.call(side * 18.0), fall)
			tip = tip.lerp(floor_at.call(side * 34.0), fall)
			out.append(Flat3D.rod(root, tip, 1.2 * u, TWIG))
			var twig := root.lerp(tip, 0.7)
			var dir := (tip - root).normalized()
			out.append(Flat3D.rod(twig, twig + (dir.rotated(Vector3.BACK, side * 0.7)) * 7.0 * u, 0.9 * u, TWIG))
	if decor > Decor.SCARF and scarf_colors.size() == 2 and fall < 1.0:
		# Round the neck, where the head sits on the middle: as wide as the
		# snow is there, a band's thickness up and down.
		var neck := head + Vector3(0.0, -hr * squat * 0.8, 0.0)
		var nr := 0.0
		for dy in [-2.5 * u, 0.0, 2.5 * u]:
			for c: Array in [[head, hr], [mid, mr]]:
				var cy: float = (c[0] as Vector3).y
				var rr: float = c[1]
				var h: float = (neck.y + dy - cy) / maxf(rr * squat, 0.01)
				if absf(h) < 1.0:
					nr = maxf(nr, rr * wide * sqrt(1.0 - h * h))
		nr += 1.5 * u
		out.append(Flat3D.ring(neck, nr, 3.0 * u, scarf_colors[0]))
		var band := Flat3D.ring(neck, nr + 0.4 * u, 1.0 * u, scarf_colors[1])
		band.outline = false
		band.bias = 1.0
		out.append(band)
		var tail := Flat3D.box(neck + Vector3(nr * 0.5, -7.0 * u, nr * 0.87 + 1.5 * u), Vector3(5.5 * u, 14.0 * u, 2.0 * u), scarf_colors[0], Basis(Vector3.BACK, 0.15))
		tail.bias = 30.0
		out.append(tail)
	var coal := func(at: Vector3, r: float) -> void:
		var c := Flat3D.ball(at, r, COAL, 0.6)
		c.outline = false
		c.bias = 40.0
		out.append(c)
	if decor > Decor.BUTTONS:
		for k in 3:
			coal.call((on.call(mid, mr, Vector2(0.0, 0.5 - k * 0.42)) as Vector3).lerp(floor_at.call((k - 1) * 9.0), fall), 2.1 * u)
	if decor > Decor.EYES:
		for side in [-1.0, 1.0]:
			coal.call((on.call(head, hr, Vector2(side * 0.36, 0.2)) as Vector3).lerp(floor_at.call(side * 6.0), fall), 1.9 * u)
	if decor > Decor.SMILE:
		for k in 5:
			var ang := lerpf(0.55, PI - 0.55, k / 4.0)
			var d := Vector2(cos(ang) * 0.5, -(sin(ang) * 0.42 + 0.08))
			coal.call((on.call(head, hr, d) as Vector3).lerp(floor_at.call((k - 2) * 5.0 + 14.0), fall), 1.1 * u)
	if decor > Decor.NOSE:
		var base: Vector3 = on.call(head, hr, Vector2(0.05, -0.02))
		var tip := base + Vector3(11.0, -2.0 - 8.0 * melt, 7.0) * u
		var off: Vector3 = floor_at.call(-4.0) - base
		base += off * fall
		tip += off * fall
		var nose := Flat3D.rod(base - (tip - base).normalized() * 2.0 * u, tip, 2.6 * u, CARROT, Flat3D.Kind.CONE)
		nose.bias = 50.0
		out.append(nose)
	return out


func _draw_snow(ci: CanvasItem, a: float) -> void:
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
		ci.draw_circle(p, 1.6 * ui * f.z, Color(1.0, 1.0, 1.0, 0.85 * a * fade * edge_fade))
