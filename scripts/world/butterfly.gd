class_name Butterfly
extends Toy
## A butterfly. It flutters about on a wandering path, bobbing as it flaps,
## and veers away when the slime comes too close. Click it to catch it: it
## settles on your cursor for a moment, slowly opening and closing its wings,
## then flutters off (sooner if you whisk it about). The slime can catch one
## too, and it rests on its head.

enum Mode { FLY, ON_CURSOR, ON_SLIME }

const SPAN := 26.0  # Wingspan, pixels at ui 1.
const SPEED := 120.0
const WINGS := [
	[Color(1.0, 0.6, 0.2), Color(0.2, 0.12, 0.1)],  # Monarch: orange, black edges.
	[Color(0.4, 0.65, 1.0), Color(0.12, 0.2, 0.45)],
	[Color(1.0, 0.86, 0.32), Color(0.45, 0.32, 0.08)],
	[Color(1.0, 0.58, 0.76), Color(0.5, 0.18, 0.35)],
	[Color(0.74, 0.6, 1.0), Color(0.3, 0.2, 0.5)],
]

var vel := Vector2.ZERO
var mode := Mode.FLY
## While it rests on the slime: returns the point it sits on.
var perch := Callable()

var _wing := 0  # Which colours.
var _flap := 0.0  # Wing beat phase.
var _goal := Vector2.ZERO  # Where it's wandering to.
var _goal_t := 0.0  # Seconds until it picks a new goal.
var _rest_t := 0.0  # Seconds left resting.
var _last_cursor := Vector2.ZERO
var _tilt := 0.0


func _init() -> void:
	kind = "butterfly"
	grabbable = false
	lifetime = 40.0
	play_limit = 90.0
	_wing = randi() % WINGS.size()
	_flap = randf() * TAU


func reach() -> float:
	return SPAN * 0.5 * ui


## Whether it's flying free (not resting anywhere).
func is_flying() -> bool:
	return mode == Mode.FLY


## Lands on the slime: sits on the point `on` returns for `seconds`.
func land_on(on: Callable, seconds: float) -> void:
	mode = Mode.ON_SLIME
	perch = on
	_rest_t = seconds
	touched()


func click(_at: Vector2) -> void:
	if mode == Mode.ON_CURSOR:
		return
	mode = Mode.ON_CURSOR
	_rest_t = randf_range(2.5, 4.0)
	_last_cursor = cursor_at()


func tick(delta: float) -> void:
	var a := 1.0 if mode == Mode.FLY else 0.18
	_flap += delta * TAU * (7.0 if mode == Mode.FLY else 0.7) * (1.0 + 0.3 * a * sin(_age * 3.0))
	match mode:
		Mode.ON_CURSOR:
			var c := cursor_at()
			var jerk := c.distance_to(_last_cursor) / maxf(delta, 0.001)
			_last_cursor = c
			position = position.lerp(c + Vector2(0.0, -6.0 * ui), 1.0 - exp(-25.0 * delta))
			_rest_t -= delta
			if _rest_t <= 0.0 or jerk > 1600.0 * ui or not world.grow(-2.0).has_point(c):
				_take_off()
			return
		Mode.ON_SLIME:
			if not perch.is_valid():
				_take_off()
				return
			position = position.lerp(perch.call(), 1.0 - exp(-20.0 * delta))
			_rest_t -= delta
			if _rest_t <= 0.0:
				_take_off()
			return
	_fly(delta)


func catches_rain() -> bool:
	return mode == Mode.FLY and not gone


## Caught in the rain: knocked down a little, it flutters out from under the
## cloud.
func rained_on(_at: Vector2, cloud: Toy) -> void:
	var away := signf(position.x - cloud.position.x)
	if away == 0.0:
		away = 1.0 if randf() < 0.5 else -1.0
	vel += Vector2(away * 30.0, 25.0) * ui
	_goal = Vector2(clampf(cloud.position.x + away * 160.0 * ui, world.position.x + 30.0 * ui, world.end.x - 30.0 * ui), position.y)
	_goal_t = 2.0


func _take_off() -> void:
	mode = Mode.FLY
	perch = Callable()
	vel = Vector2(randf_range(-1.0, 1.0) * SPEED, -SPEED) * ui
	_goal_t = 0.0


func _fly(delta: float) -> void:
	var margin := 30.0 * ui
	_goal_t -= delta
	if gone:
		_goal = Vector2(position.x + vel.x, world.position.y - 200.0 * ui)  # Off it goes.
	elif _goal_t <= 0.0 or position.distance_to(_goal) < 20.0 * ui:
		_goal_t = randf_range(1.5, 3.0)
		_goal = Vector2(randf_range(world.position.x + margin, world.end.x - margin),
				randf_range(world.end.y - world.size.y * 0.55, world.end.y - 70.0 * ui))
		_goal = _goal.lerp(position, 0.45)  # Not too far at a time.
	var want := (_goal - position).normalized() * SPEED * ui
	# Keep away from the slime.
	var box: Rect2 = slime_body()[0]
	if box.has_area():
		var away := position - box.get_center()
		var near := away.length() - box.size.x * 0.5
		if near < 90.0 * ui:
			want += away.normalized() * SPEED * ui * 1.6 * (1.0 - maxf(near, 0.0) / (90.0 * ui))
	vel = vel.lerp(want, 1.0 - exp(-2.2 * delta))
	var bob := Vector2(0.0, -cos(_flap) * 70.0 * ui)  # Each beat lifts it a little.
	position += (vel + bob) * delta
	if not gone:
		position = position.clamp(world.position + Vector2(margin, margin), world.end - Vector2(margin, 40.0 * ui))
	_tilt = lerpf(_tilt, clampf(vel.x / (SPEED * ui), -1.0, 1.0) * 0.35, 1.0 - exp(-5.0 * delta))


func _draw() -> void:
	var a := alpha()
	var k := ui
	var open := absf(cos(_flap)) * 0.85 + 0.15  # The wings, seen edge-on as they beat.
	draw_set_transform(Vector2.ZERO, _tilt, Vector2.ONE)
	var fill: Color = WINGS[_wing][0]
	var edge: Color = WINGS[_wing][1]
	fill.a = a
	edge.a = a
	for side: float in [-1.0, 1.0]:
		var sx := side * open
		# Forewing, bigger and higher; hindwing, rounder and lower.
		var fore := Shapes.ellipse(Vector2(sx * 7.0 * k, -3.0 * k), 7.5 * k * open, 6.0 * k, side * -0.5, 12)
		var hind := Shapes.ellipse(Vector2(sx * 5.0 * k, 4.5 * k), 5.0 * k * open, 4.5 * k, side * 0.4, 10)
		for w in [fore, hind]:
			draw_colored_polygon(w, edge)
		draw_colored_polygon(Shapes.ellipse(Vector2(sx * 6.6 * k, -3.2 * k), 6.0 * k * open, 4.6 * k, side * -0.5, 12), fill)
		draw_colored_polygon(Shapes.ellipse(Vector2(sx * 4.8 * k, 4.3 * k), 3.8 * k * open, 3.4 * k, side * 0.4, 10), fill)
		if open > 0.45:
			draw_circle(Vector2(sx * 9.5 * k, -4.5 * k), 1.3 * k, Color(1, 1, 1, 0.85 * a))
	var body := Color(0.2, 0.14, 0.12, a)
	draw_colored_polygon(Shapes.ellipse(Vector2(0.0, 0.5 * k), 1.6 * k, 6.5 * k, 0.0, 10), body)
	for side: float in [-1.0, 1.0]:
		var tip := Vector2(side * 4.0 * k, -11.0 * k)
		draw_line(Vector2(0.0, -5.0 * k), tip, body, maxf(1.0, 0.8 * k), true)
		draw_circle(tip, 1.1 * k, body)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
