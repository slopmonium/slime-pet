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
const DRAW_SIZE := 1.2  # How much bigger the glove looks than what the ball bounces off.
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
var _glove_show := 0.0  # The glove popping in and out (0-1).
var _glove_tilt := 0.0  # It leans the way you swing it.
var _glove_at := Vector2.ZERO  # Where it was last (window pixels): it shrinks away there.
var _punch := 0.0  # It just punched the ball away (1, fading).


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
	var on := glove_on()
	_glove_show = move_toward(_glove_show, 1.0 if on else 0.0, delta * 6.0)
	if on:
		_glove_at = c
	_glove_tilt = lerpf(_glove_tilt, clampf(_cursor_vel.x / 2200.0, -0.4, 0.4), 1.0 - exp(-10.0 * delta))
	_punch = maxf(0.0, _punch - delta * 3.0)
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
		_punch = 1.0
		saves += 1
		touched(true)
		happened.emit(&"save", s.p, 0.0)
	elif s.r < GLOVE * ui * 0.5 and speed > 200.0 * ui:
		_net_shake = maxf(_net_shake, 0.4)  # Off the bar!


func is_busy() -> bool:
	return guarding or _net_shake > 0.0 or _glove_show > 0.0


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
	if _glove_show > 0.0:
		_draw_glove(_glove_at - position, a * minf(_glove_show * 2.0, 1.0))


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


## Your goalkeeper's glove, at `at`: a padded mitt, palm out, with four
## fingers, a thumb toward the pitch, grippy latex pads and a wrist strap.
## It pops in and out, leans the way you swing it, and punches out on a save.
func _draw_glove(at: Vector2, a: float) -> void:
	var r := GLOVE * ui
	var pop := ease(_glove_show, -2.0)
	var size := DRAW_SIZE * (0.55 + 0.45 * pop + sin(_glove_show * PI) * 0.12) * (1.0 + 0.22 * sin(_punch * PI))
	draw_set_transform(at, _glove_tilt - _punch * 0.25 * side, Vector2(side, 1.0) * size)
	var ink := Color(0.25, 0.2, 0.3, 0.92 * a)
	var line := 1.3 * ui / size
	var shell := Color(1.0, 0.55, 0.2, a)
	var shell_dark := Color(0.88, 0.4, 0.12, a)
	var latex := Color(0.97, 0.94, 0.87, a)
	var grip := Color(0.82, 0.78, 0.72, a)
	var navy := Color(0.2, 0.25, 0.48, a)
	# Fingers (index to little), each outlined so they stay apart; the thumb.
	var fingers := [
		[Vector2(-0.4, -0.1), Vector2(-0.5, -0.86), 0.18],
		[Vector2(-0.13, -0.15), Vector2(-0.16, -1.02), 0.19],
		[Vector2(0.15, -0.15), Vector2(0.19, -0.96), 0.18],
		[Vector2(0.42, -0.08), Vector2(0.53, -0.7), 0.16],
	]
	var thumb := [Vector2(-0.45, 0.32), Vector2(-0.98, -0.14), 0.2]
	for f: Array in [thumb] + fingers:
		var fa: Vector2 = f[0] * r
		var fb: Vector2 = f[1] * r
		var fr: float = f[2] * r
		draw_colored_polygon(_capsule(fa, fb, fr + line), ink)
		draw_colored_polygon(_capsule(fa, fb, fr), shell)
		# The latex pad on its palm side, and a crease across it.
		draw_colored_polygon(_capsule(fa.lerp(fb, 0.62), fb, fr * 0.6), latex)
	# The palm, over the fingers' roots: orange edge, latex middle.
	var palm := _rounded(Vector2(0.0, 0.18) * r, Vector2(0.64, 0.5) * r)
	draw_colored_polygon(_rounded(Vector2(0.0, 0.18) * r, Vector2(0.64, 0.5) * r + Vector2.ONE * line), ink)
	draw_colored_polygon(palm, shell)
	var pad := Shapes.ellipse(Vector2(0.03, 0.16) * r, 0.44 * r, 0.33 * r, 0.0, 20)
	draw_colored_polygon(pad, latex)
	var fold := PackedVector2Array()  # The palm's crease.
	for i in 7:
		var u := i / 6.0
		fold.append(Vector2(lerpf(-0.28, 0.3, u), 0.12 - sin(u * PI) * 0.1) * r)
	draw_polyline(fold, grip, line, true)
	# Stitching round the palm.
	var stitch := Color(shell_dark, 0.9 * a)
	var seam := _rounded(Vector2(0.0, 0.18) * r, Vector2(0.56, 0.43) * r)
	for i in range(0, seam.size(), 2):
		draw_line(seam[i], seam[(i + 1) % seam.size()], stitch, line * 0.8)
	# The wrist: a navy cuff with a white strap and a star on it.
	var cuff := Vector2(0.0, 0.92) * r
	draw_colored_polygon(_rounded(cuff, Vector2(0.56, 0.3) * r + Vector2.ONE * line), ink)
	draw_colored_polygon(_rounded(cuff, Vector2(0.56, 0.3) * r), navy)
	var strap := _rounded(cuff + Vector2(0.06, -0.04) * r, Vector2(0.6, 0.13) * r)
	draw_colored_polygon(_rounded(cuff + Vector2(0.06, -0.04) * r, Vector2(0.6, 0.13) * r + Vector2.ONE * line), ink)
	draw_colored_polygon(strap, Color(0.96, 0.96, 0.98, a))
	draw_colored_polygon(Shapes.star(cuff + Vector2(0.06, -0.04) * r, 0.11 * r, 0.05 * r, 5), shell)
	# A shine on the middle finger.
	draw_colored_polygon(Shapes.ellipse(Vector2(-0.2, -0.82) * r, 0.05 * r, 0.12 * r, 0.1, 8), Color(1, 1, 1, 0.75 * a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A stadium from `a` to `b`, `r` thick: a finger.
static func _capsule(a: Vector2, b: Vector2, r: float) -> PackedVector2Array:
	var d := (b - a).normalized()
	var ang := d.angle()
	var pts := PackedVector2Array()
	for i in 9:
		var t := ang - PI * 0.5 + PI * i / 8.0
		pts.append(b + Vector2(cos(t), sin(t)) * r)
	for i in 9:
		var t := ang + PI * 0.5 + PI * i / 8.0
		pts.append(a + Vector2(cos(t), sin(t)) * r)
	return pts


## A rounded box (a superellipse) round `c`, `half` across.
static func _rounded(c: Vector2, half: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 28:
		var t := TAU * i / 28.0
		var cx := cos(t)
		var cy := sin(t)
		pts.append(c + Vector2(signf(cx) * pow(absf(cx), 0.5), signf(cy) * pow(absf(cy), 0.5)) * half)
	return pts
