class_name Kite
extends Toy
## A kite on a string. While the slime holds the string (`anchor`), the kite
## flies in a gusty breeze: the wind pushes it along and lifts it, the string
## holds it, and it tugs (`pull`) as the gusts come and go. Let go of, it
## flutters down to the floor.
##
## Grab the kite and pull: once the string is tight, `pull` grows with how
## far you stretch it, and the kite activity drags the slime along by it.

const LINE := 300.0  # Length of the string.
const GRAVITY := 220.0
const DRAG := 1.5  # How quickly it takes up the wind's speed (per second).
const LIFT := 3.4  # Upward push per pixel/second of wind across it.
const BREEZE := 150.0  # Typical wind speed.
const HAND_PULL := 30.0  # Pull per pixel you stretch the string (pixels/second²).
const KITE_PULL := 0.18  # Share of the kite's tug the slime feels.
const TAIL := 9  # Points in its tail.
const COLORS := [Color(1.0, 0.42, 0.45), Color(1.0, 0.82, 0.32), Color(0.4, 0.68, 1.0), Color(0.45, 0.82, 0.55)]

var vel := Vector2.ZERO
## Where the string is held (returns a Vector2 in window pixels): set by the
## kite activity while the slime holds it. Unset: the string hangs loose.
var anchor := Callable()
## How hard, and which way, the string pulls on whoever holds it
## (pixels/second²). Read by the kite activity.
var pull := Vector2.ZERO
## Which way the wind blows (-1 left, 1 right).
var wind_dir := 1.0

var _wind := 0.0
var _gust := 0.0  # Extra wind from a gust, easing in and out.
var _gust_t := 3.0  # Seconds to the next gust.
var _gust_goal := 0.0
var _t := 0.0
var _ang := 0.0  # Tilt.
var _rest := false
var _tail := PackedVector2Array()
var _tail_prev := PackedVector2Array()
var _seed := randf() * TAU


func _init() -> void:
	kind = "kite"
	lifetime = 30.0


func is_flying() -> bool:
	return anchor.is_valid() and not held


func is_resting() -> bool:
	return _rest


func is_busy() -> bool:
	return not _rest


func reach() -> float:
	return 22.0 * ui


func line_length() -> float:
	return LINE * ui


## The breeze at `p` (pixels/second) while it flies, for the other toys
## (Toy.air): weaker near the floor, full strength up at its height.
func wind_at(p: Vector2) -> Vector2:
	if not is_flying():
		return Vector2.ZERO
	var up := clampf((world.end.y - p.y) / (LINE * ui), 0.0, 1.0)
	return Vector2(_wind * wind_dir * lerpf(0.35, 1.0, up), 0.0)


## Strength of the wind right now, 0-1 (1 at a strong gust).
func gustiness() -> float:
	return clampf((_wind / ui - BREEZE * 0.6) / (BREEZE * 1.4), 0.0, 1.0)


func tick(delta: float) -> void:
	_t += delta
	_blow(delta)
	pull = Vector2.ZERO
	var tied := anchor.is_valid()
	var a: Vector2 = anchor.call() if tied else Vector2.ZERO
	if held:
		if tied:
			var d := position - a
			var excess := d.length() - line_length()
			if excess > 0.0:
				pull = d.normalized() * excess * HAND_PULL
		_ang = lerpf(_ang, clampf(-(position - a).x * 0.001, -0.5, 0.5), 1.0 - exp(-6.0 * delta))
		_move_tail(delta)
		return
	if _rest and not tied:
		_move_tail(delta)
		return
	_rest = false
	var rel := Vector2(_wind * wind_dir, 0.0) - vel
	var acc := rel * DRAG + Vector2(0.0, GRAVITY * ui)
	if tied:
		acc.y -= LIFT * absf(rel.x)  # The string holds it into the wind: it climbs.
	else:
		# Loose, it can't hold itself into the wind: it flutters down.
		acc.y -= LIFT * 0.22 * absf(rel.x)
		acc.x += sin(_t * 4.3 + _seed) * 120.0 * ui
	vel += acc * delta
	position += vel * delta
	if tied:
		var d := position - a
		var dist := d.length()
		if dist > line_length():
			var n := d / dist
			position = a + n * line_length()
			var vn := vel.dot(n)
			if vn > 0.0:
				vel -= n * vn
			pull = n * maxf(0.0, acc.dot(n) + vn * 4.0) * KITE_PULL
	var r := 18.0 * ui
	if position.y + r > world.end.y:
		position.y = world.end.y - r
		vel.y = minf(vel.y, 0.0)
		vel.x *= exp(-6.0 * delta)
		if not tied and absf(vel.x) < 20.0 * ui:
			_rest = true
			vel = Vector2.ZERO
	if position.y - r < world.position.y:
		position.y = world.position.y + r
		vel.y = maxf(vel.y, 0.0)
	if position.x - r < world.position.x or position.x + r > world.end.x:
		position.x = clampf(position.x, world.position.x + r, world.end.x - r)
		vel.x = 0.0
	var lean := clampf(vel.x * 0.0015 + wind_dir * gustiness() * 0.35, -0.6, 0.6)
	if not tied:
		lean = sin(_t * 3.1 + _seed) * 0.5 if not _rest else wind_dir * 1.2
	_ang = lerpf(_ang, lean + sin(_t * 7.0 + _seed) * 0.04, 1.0 - exp(-5.0 * delta))
	_move_tail(delta)


## The breeze: always blowing, rising and falling, with a gust now and then.
func _blow(delta: float) -> void:
	_gust_t -= delta
	if _gust_t <= 0.0:
		_gust_t = randf_range(3.0, 7.0)
		_gust_goal = randf_range(80.0, 160.0)
	_gust_goal = move_toward(_gust_goal, 0.0, delta * 70.0)
	_gust = lerpf(_gust, _gust_goal, 1.0 - exp(-3.0 * delta))
	var swell := 1.0 + 0.3 * sin(_t * 0.7 + _seed) + 0.15 * sin(_t * 1.9 + 1.0)
	_wind = (BREEZE * swell + _gust) * ui


## Its ribbon tail trails in the wind (a chain of points, Verlet).
func _move_tail(delta: float) -> void:
	var seg := 8.0 * ui
	var root := _bottom()
	if _tail.size() != TAIL:
		_tail.resize(TAIL)
		_tail_prev.resize(TAIL)
		for i in TAIL:
			_tail[i] = root + Vector2(0.0, seg * i)
			_tail_prev[i] = _tail[i]
	var push := Vector2(_wind * wind_dir * 2.0, 500.0 * ui) * delta * delta
	for i in range(1, TAIL):
		var p := _tail[i]
		var flap := Vector2(0.0, sin(_t * 9.0 - i * 0.8) * 40.0 * ui) * delta * delta
		_tail[i] = p + (p - _tail_prev[i]) * 0.94 + push + flap
		_tail_prev[i] = p
	_tail[0] = root
	for k in 3:
		for i in range(1, TAIL):
			var d := _tail[i] - _tail[i - 1]
			var l := d.length()
			if l > seg:
				_tail[i] = _tail[i - 1] + d / l * seg
	for i in TAIL:
		_tail[i].y = minf(_tail[i].y, world.end.y - 1.0)


func _bottom() -> Vector2:
	return position + Vector2(0.0, 26.0 * ui).rotated(_ang)


## Where the string is tied on (the middle of the crossbar).
func _bridle() -> Vector2:
	return position + Vector2(0.0, -2.0 * ui).rotated(_ang)


func shifted(offset: Vector2) -> void:
	for i in _tail.size():
		_tail[i] += offset
		_tail_prev[i] += offset


func grab(at: Vector2) -> void:
	_rest = false
	vel = Vector2.ZERO
	super(at)


func release(mouse_vel: Vector2) -> void:
	vel = mouse_vel.limit_length(1200.0)
	super(mouse_vel)


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if _fade > 0.0:
		out.append(Shapes.ellipse((position / 2.0).round() * 2.0, 30.0 * ui, 36.0 * ui, 0.0, 14))


# ---------------------------------------------------------------- Drawing


func _draw() -> void:
	var a := alpha()
	var ink := Color(0.25, 0.22, 0.32, 0.85 * a)
	# The string: from the hand to the kite, sagging when it's slack.
	var bridle := _bridle() - position
	if anchor.is_valid():
		var hand: Vector2 = anchor.call() - position
		var dist := hand.distance_to(bridle)
		var slack := clampf(1.0 - dist / line_length(), 0.0, 1.0)
		var sag := (0.06 + slack * 0.5) * line_length() * (1.0 - clampf(pull.length() / (600.0 * ui), 0.0, 0.9))
		var mid := (hand + bridle) * 0.5 + Vector2(0.0, sag)
		var pts := PackedVector2Array()
		for i in 17:
			var k := i / 16.0
			pts.append(hand.lerp(mid, k).lerp(mid.lerp(bridle, k), k))
		draw_polyline(pts, Color(0.95, 0.95, 0.95, 0.9 * a), maxf(1.0, 2.2 * ui), true)
		draw_polyline(pts, Color(0.35, 0.3, 0.38, 0.9 * a), maxf(1.0, 1.1 * ui), true)
	else:
		# A loose end, dangling.
		var pts := PackedVector2Array()
		for i in 9:
			var k := i / 8.0
			pts.append(bridle + Vector2(sin(_t * 3.0 + k * 4.0) * 6.0 * ui * k, k * 50.0 * ui))
		draw_polyline(pts, Color(0.35, 0.3, 0.38, 0.9 * a), maxf(1.0, 1.1 * ui), true)
	# The tail, with bows.
	if _tail.size() == TAIL:
		var tail := PackedVector2Array()
		for p in _tail:
			tail.append(p - position)
		draw_polyline(tail, ink, maxf(1.0, 1.6 * ui), true)
		for i in [2, 5, 8]:
			var p := tail[i]
			var d := (tail[i] - tail[i - 1]).normalized()
			var side := Vector2(-d.y, d.x) * 5.0 * ui
			var col := Color(COLORS[(i / 3) % COLORS.size()], a)
			draw_colored_polygon(PackedVector2Array([p, p + side + d * 3.0 * ui, p + side - d * 3.0 * ui]), col)
			draw_colored_polygon(PackedVector2Array([p, p - side + d * 3.0 * ui, p - side - d * 3.0 * ui]), col)
	# The kite: a diamond in four colours, with its crossed spars.
	var pop := minf(_age * 5.0, 1.0)
	var k := ui * (0.3 + 0.7 * pop + sin(pop * PI) * 0.2)
	draw_set_transform(Vector2.ZERO, _ang, Vector2.ONE)
	var top := Vector2(0.0, -26.0) * k
	var bottom := Vector2(0.0, 26.0) * k
	var left := Vector2(-19.0, -8.0) * k
	var right := Vector2(19.0, -8.0) * k
	var c := Vector2(0.0, -8.0) * k
	var outline := PackedVector2Array([top, right, bottom, left, top])
	draw_polyline(outline, ink, maxf(1.0, 3.0 * k), true)
	draw_colored_polygon(PackedVector2Array([top, right, c]), Color(COLORS[0], a))
	draw_colored_polygon(PackedVector2Array([right, bottom, c]), Color(COLORS[1], a))
	draw_colored_polygon(PackedVector2Array([bottom, left, c]), Color(COLORS[2], a))
	draw_colored_polygon(PackedVector2Array([left, top, c]), Color(COLORS[3], a))
	draw_line(top, bottom, Color(ink, 0.7 * a), maxf(1.0, 1.4 * k), true)
	draw_line(left, right, Color(ink, 0.7 * a), maxf(1.0, 1.4 * k), true)
	draw_circle(Vector2(-6.0, -16.0) * k, 2.5 * k, Color(1, 1, 1, 0.6 * a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
