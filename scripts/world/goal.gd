class_name Goal
extends Toy
## A football goal for the slime's football game (football.gd in
## activities/), against one side of the screen: two white posts, a
## crossbar and a net, with the screen's edge for its back. The ball (ball.gd)
## goes in under the bar and the net catches it: a goal (Toy.happened
## "goal"). It bounces off the crossbar and the roof of the net.
##
## While the slime is shooting (`guarding`), you're the goalkeeper: near the
## goal, your cursor wears a big glove, and the ball bounces off it in the
## toys' shared physics (a solid that can't be pushed). Knock a shot away and
## it's a save (Toy.happened "save").

const WIDTH := 64.0  # How deep the net is (pixels at ui 1).
const HEIGHT := 96.0  # Up to the crossbar (pixels at ui 1).
const GLOVE := 17.0  # The glove's radius (pixels at ui 1).
const GLOVE_REACH := 300.0  # How far out from the goal you can keep goal (pixels at ui 1).
const POST := Color(0.97, 0.97, 0.98)
const NET := Color(0.92, 0.94, 0.98)

## Which wall it's against: -1 left, 1 right.
var side := 1.0
## Who kicked the ball last: "slime" or "you" (the football game says).
var shooter := ""
## You're in goal (the slime is shooting): your cursor wears the glove.
var guarding := false
var goals := 0  # Goals so far.
var saves := 0  # Your saves so far.

var _ball_in := false  # The ball was in the net last frame.
var _cursor_prev := Vector2.INF
var _cursor_vel := Vector2.ZERO
var _save_cd := 0.0
var _net_shake := 0.0


func _init() -> void:
	kind = "football"
	grabbable = false
	lifetime = 60.0
	play_limit = 150.0


## Puts it against the wall on `s` (-1 left, 1 right).
func place_at(s: float) -> void:
	side = s
	_snap()


func _snap() -> void:
	var w := WIDTH * ui
	position = Vector2((world.end.x - w * 0.5) if side > 0.0 else (world.position.x + w * 0.5), world.end.y - HEIGHT * ui * 0.5)


## The goal line: the front of the goal (window x).
func mouth_x() -> float:
	return position.x - side * WIDTH * ui * 0.5


func crossbar_y() -> float:
	return world.end.y - HEIGHT * ui


## Whether `p` (a ball's middle, radius `r`) is inside the net.
func is_in(p: Vector2, r: float) -> bool:
	return (p.x - mouth_x()) * side > r * 0.6 and p.y > crossbar_y() + r * 0.3


func tick(delta: float) -> void:
	_snap()
	_save_cd = maxf(0.0, _save_cd - delta)
	_net_shake = maxf(0.0, _net_shake - delta * 2.5)
	var c := cursor_at()
	if _cursor_prev != Vector2.INF and delta > 0.0:
		_cursor_vel = _cursor_vel.lerp((c - _cursor_prev) / delta, 0.5)
	_cursor_prev = c
	var box := get_parent() as Toybox
	var ball := box.ball() if box != null else null
	if ball == null or ball.held or ball.carrier.is_valid():
		_ball_in = false
		return
	var r := ball.radius
	var inside := is_in(ball.position, r)
	if inside:
		# The net catches it: it slows right down, and can't fly out the top.
		ball.vel *= exp(-5.0 * delta)
		var top := crossbar_y() + r
		if ball.position.y < top:
			ball.position.y = top
			ball.vel.y = absf(ball.vel.y) * 0.3
		if not _ball_in:
			goals += 1
			_net_shake = 1.0
			touched()
			happened.emit(&"goal", ball.position, 1.0 if shooter == "you" else 0.0)
	_ball_in = inside


## Whether your glove is out: you're in goal and your cursor's near it.
func glove_on() -> bool:
	if not guarding or gone:
		return false
	var c := cursor_at()
	var out := (mouth_x() - c.x) * side
	return out > -WIDTH * ui * 0.5 and out < GLOVE_REACH * ui and c.y > world.position.y and c.y < world.end.y


func solids() -> Array[ToyPhysics.Solid]:
	var out: Array[ToyPhysics.Solid] = []
	var bar := Vector2(mouth_x(), crossbar_y())
	# The crossbar, and the roof of the net behind it.
	out.append(ToyPhysics.Solid.new(bar, 3.5 * ui, Vector2.ZERO, INF, 0.5))
	for i in range(1, 4):
		out.append(ToyPhysics.Solid.new(bar + Vector2(side * WIDTH * ui * i / 3.5, -1.0 * ui), 4.0 * ui, Vector2.ZERO, INF, 0.15))
	if glove_on():
		out.append(ToyPhysics.Solid.new(cursor_at(), GLOVE * ui, _cursor_vel.limit_length(1500.0), INF, 0.55))
	return out


func bumped(s: ToyPhysics.Solid, _dv: Vector2, _push: Vector2, speed: float) -> void:
	if s.r >= GLOVE * ui * 0.9 and speed > 120.0 * ui and _save_cd <= 0.0 and shooter == "slime":
		# Your glove got it.
		_save_cd = 0.8
		saves += 1
		touched(true)
		happened.emit(&"save", s.p, 0.0)
	elif s.r < GLOVE * ui * 0.5 and speed > 200.0 * ui:
		_net_shake = maxf(_net_shake, 0.4)  # Off the bar!


func is_busy() -> bool:
	return guarding or _net_shake > 0.0


func hit(_p: Vector2, _slop: float) -> bool:
	return false  # It doesn't get in your way: you need your cursor for the glove.


func collect_regions(_out: Array[PackedVector2Array]) -> void:
	pass


func _draw() -> void:
	var a := alpha()
	var pop := minf(_age * 4.0, 1.0)
	var k := ui
	var w := WIDTH * k
	var h := HEIGHT * k * (0.2 + 0.8 * ease(pop, -2.0))
	var front := -side * w * 0.5  # Local x of the goal line.
	var back := side * w * 0.5
	var floor_y := HEIGHT * k * 0.5
	var top := floor_y - h
	var ink := Color(0.25, 0.2, 0.3, 0.85 * a)
	var shake := sin(_age * 40.0) * _net_shake * 2.5 * k
	# The net: a grid of lines, sagging a little, shaking when the ball's in.
	var net := Color(NET, 0.55 * a)
	for i in 7:
		var fx := lerpf(front, back, i / 6.0)
		var sag := sin(i / 6.0 * PI) * 3.0 * k
		draw_line(Vector2(fx + shake * 0.5, top + sag), Vector2(fx, floor_y), net, maxf(1.0, 1.1 * k))
	var rows := 7
	for j in range(1, rows):
		var y := lerpf(top, floor_y, j / float(rows))
		draw_line(Vector2(front, y), Vector2(back, y + shake * (1.0 - j / float(rows))), net, maxf(1.0, 1.1 * k))
	# The roof of the net.
	draw_line(Vector2(front, top), Vector2(back, top + 3.0 * k + shake), net, maxf(1.0, 1.4 * k))
	# Posts and crossbar: white with a dark edge.
	var post := 5.0 * k
	var front_post := PackedVector2Array([Vector2(front - post * 0.5, top), Vector2(front + post * 0.5, top), Vector2(front + post * 0.5, floor_y), Vector2(front - post * 0.5, floor_y)])
	var bar := PackedVector2Array([Vector2(front - post * 0.5, top - post * 0.5), Vector2(back, top - post * 0.5), Vector2(back, top + post * 0.5), Vector2(front - post * 0.5, top + post * 0.5)])
	for poly in [bar, front_post]:
		draw_colored_polygon(_grow(poly, 1.3 * k), ink)
	draw_colored_polygon(bar, Color(POST, a))
	draw_colored_polygon(front_post, Color(POST, a))
	# The back post, half hidden by the net.
	draw_line(Vector2(back, top), Vector2(back, floor_y), Color(POST.darkened(0.25), 0.8 * a), post * 0.6)
	if glove_on():
		_draw_glove(cursor_at() - position, a)


## A box's corners, pushed out by `d`.
static func _grow(poly: PackedVector2Array, d: float) -> PackedVector2Array:
	var c := Vector2.ZERO
	for p in poly:
		c += p
	c /= poly.size()
	var out := PackedVector2Array()
	for p in poly:
		out.append(p + Vector2(signf(p.x - c.x), signf(p.y - c.y)) * d)
	return out


## Your goalkeeper's glove, at `at`: a big padded mitt.
func _draw_glove(at: Vector2, a: float) -> void:
	var k := ui
	var r := GLOVE * k
	var ink := Color(0.25, 0.2, 0.3, 0.9 * a)
	var palm := Color(1.0, 0.55, 0.2, a)
	var cuff := Color(0.2, 0.45, 0.9, a)
	# Cuff.
	draw_colored_polygon(Shapes.ellipse(at + Vector2(0.0, r * 0.85), r * 0.62, r * 0.42), ink)
	draw_colored_polygon(Shapes.ellipse(at + Vector2(0.0, r * 0.85), r * 0.55, r * 0.34), cuff)
	# Palm and fingers.
	draw_colored_polygon(Shapes.ellipse(at, r * 0.82, r, 0.0, 20), ink)
	draw_colored_polygon(Shapes.ellipse(at, r * 0.74, r * 0.92, 0.0, 20), palm)
	for i in 3:
		var fx := (i - 1) * r * 0.42
		draw_line(at + Vector2(fx, -r * 0.85), at + Vector2(fx, -r * 0.2), Color(0.85, 0.4, 0.12, a), 1.5 * k)
	# Thumb.
	draw_colored_polygon(Shapes.ellipse(at + Vector2(-r * 0.75, r * 0.1), r * 0.3, r * 0.45, -0.5), ink)
	draw_colored_polygon(Shapes.ellipse(at + Vector2(-r * 0.75, r * 0.1), r * 0.24, r * 0.38, -0.5), palm)
	draw_circle(at + Vector2(-r * 0.25, -r * 0.4), r * 0.16, Color(1, 1, 1, 0.5 * a))
