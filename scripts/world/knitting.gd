class_name Knitting
extends Toy
## The slime's knitting: two needles it holds in front of itself (at
## `position`, which the activity keeps there), the scarf growing under them
## row by row in its colours (a Scarf `pattern`), and a ball of yarn on the
## floor, joined to the needles by a strand. The ball gets smaller as the
## scarf gets longer. Click the ball and you bat it away: it rolls off,
## unwinding, and the slime has to go and get it (knitting.gd in
## activities/). Done (`progress` 1), the scarf is the slime's to wear.

const PIECE_WIDTH := 22.0  # The scarf on the needles, across (pixels at ui 1).
const PIECE_LENGTH := 34.0  # How long it is when it's done.
const NEEDLE := 30.0
const BALL := 11.0  # The yarn ball's radius when it's full.
const NEEDLE_COLOR := Color(0.78, 0.66, 0.5)
const KNOB_COLOR := Color(0.9, 0.42, 0.45)
const GRAVITY := 1700.0

var pattern := 0
var progress := 0.0  # 0-1.
var clack := 0.0  # The needles' stroke, 0-1 (the activity drives it).
var ball_at := Vector2.ZERO
var ball_vel := Vector2.ZERO
var ball_spin := 0.0
var carried := false  # The slime has it (the activity moves it).

var _scarf: Scarf


func _init(pattern_ := 0) -> void:
	kind = "knitting"
	grabbable = false
	z_index = 1  # In front of the slime holding it.
	lifetime = 60.0
	play_limit = 200.0
	pattern = pattern_
	_scarf = Scarf.new(pattern_)


## The yarn ball's radius (it shrinks as the scarf grows).
func ball_radius() -> float:
	return BALL * ui * lerpf(1.0, 0.62, progress)


## Whether the ball is resting on the floor (not flying or carried).
func ball_settled() -> bool:
	return not carried and ball_at.y >= world.end.y - ball_radius() - 0.5 and absf(ball_vel.x) < 30.0 * ui


func tick(delta: float) -> void:
	if carried:
		ball_vel = Vector2.ZERO
		queue_redraw()
		return
	var r := ball_radius()
	ball_vel.y += GRAVITY * ui * delta
	ball_at += ball_vel * delta
	var floor_y := world.end.y - r
	if ball_at.y > floor_y:
		ball_at.y = floor_y
		if ball_vel.y > 120.0 * ui:
			ball_vel.y *= -0.35
		else:
			ball_vel.y = 0.0
		ball_vel.x *= exp(-2.2 * delta)  # Rolling, it slows (the yarn drags).
	for side in [world.position.x + r, world.end.x - r]:
		if (ball_at.x < side and side < world.get_center().x) or (ball_at.x > side and side > world.get_center().x):
			ball_at.x = side
			ball_vel.x *= -0.5
	ball_spin += ball_vel.x / maxf(r, 1.0) * delta
	queue_redraw()


## You batted the ball: it rolls away from the slime.
func click(at: Vector2) -> void:
	if not _on_ball(at):
		return
	var away := signf(ball_at.x - position.x)
	if away == 0.0:
		away = 1.0 if randf() < 0.5 else -1.0
	carried = false
	ball_vel = Vector2(away * randf_range(380.0, 520.0), -randf_range(260.0, 380.0)) * ui
	happened.emit(&"batted", ball_at, 0)


## Bats the ball by itself (the slime's paw): `v` (pixels/second).
func bat(v: Vector2) -> void:
	carried = false
	ball_vel = v
	touched()


func _on_ball(p: Vector2) -> bool:
	return p.distance_to(ball_at) <= ball_radius() + 10.0 * ui


func hit(p: Vector2, slop: float) -> bool:
	return p.distance_to(ball_at) <= ball_radius() + 6.0 * ui + slop


func reach() -> float:
	return BALL * ui


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if _fade <= 0.0:
		return
	var r := ball_radius() + 12.0 * ui
	out.append(Shapes.ellipse((ball_at / 2.0).round() * 2.0, r, r, 0.0, 14))


# ---------------------------------------------------------------- Drawing


func _draw() -> void:
	var a := alpha()
	var u := ui
	var ball := ball_at - position
	var r := ball_radius()
	var main := _scarf.main_color
	var stripe := _scarf.stripe_color
	var ink := Color(0.2, 0.15, 0.2, 0.55 * a)
	# The strand, from the needles' tips sagging down to the ball.
	var from := Vector2(0.0, 2.0 * u)
	var to := ball + Vector2(0.0, -r * 0.6)
	var sag := Vector2(0.0, minf(from.distance_to(to) * 0.35, 40.0 * u))
	var pts := PackedVector2Array()
	for k in 13:
		var f := k / 12.0
		pts.append(from.lerp(to, f) + sag * 4.0 * f * (1.0 - f))
	draw_polyline(pts, Color(main.darkened(0.1), a), 1.6 * u, true)
	# The piece: rows of Vs, the stripe every few rows, hanging from the needles.
	# (It can't hang through the floor: it bunches up there.)
	var length := minf(maxf(PIECE_LENGTH * progress, 2.0) * u, world.end.y - position.y - 2.0 * u)
	var half := PIECE_WIDTH * 0.5 * u
	var top := 1.0 * u
	var sway := sin(_age * 1.3) * 1.5 * u
	var piece := PackedVector2Array([Vector2(-half, top), Vector2(half, top), Vector2(half + sway, top + length), Vector2(-half + sway, top + length)])
	draw_colored_polygon(piece, Color(main, a))
	var row := 4.0 * u
	var rows := int(length / row)
	for i in rows:
		var y := top + i * row
		var f := y / maxf(length, 1.0)
		var off := sway * (y - top) / maxf(length, 1.0)
		var striped := (i / 2) % 3 == 1
		var c := stripe if striped else main.darkened(0.12)
		if striped:
			draw_rect(Rect2(Vector2(-half + off, y), Vector2(half * 2.0, row)), Color(stripe, a))
		var cols := 5
		for k in cols:
			var x := lerpf(-half, half, (k + 0.5) / cols) + off
			var w := half / cols * 0.75
			draw_polyline(PackedVector2Array([Vector2(x - w, y + 0.6 * u), Vector2(x, y + row - 0.6 * u), Vector2(x + w, y + 0.6 * u)]), Color(c.darkened(0.15), a * (0.8 - f * 0.1)), 1.0 * u, true)
	draw_polyline(PackedVector2Array([piece[0], piece[3], piece[2], piece[1]]), ink, 1.0 * u, true)
	# The needles, crossed above the piece, working.
	var s := sin(clack * TAU)
	for side in [-1.0, 1.0]:
		# Each from its knob out at the side, in and up past the other one.
		var base := Vector2(side * (half + 4.0 * u), top + 6.0 * u)
		var tip := base + Vector2(-side * NEEDLE * 0.86, -NEEDLE * 0.2).rotated(0.18 * s * side) * u
		draw_line(base, tip, Color(NEEDLE_COLOR.darkened(0.25), a), 3.2 * u, true)
		draw_line(base, tip, Color(NEEDLE_COLOR, a), 2.0 * u, true)
		draw_circle(base, 2.8 * u, Color(KNOB_COLOR, a))
		draw_arc(base, 2.8 * u, 0.0, TAU, 12, ink, 0.8 * u, true)
	# The ball of yarn: wound round and round.
	draw_circle(ball, r, Color(main, a))
	for k in 4:
		var ang := ball_spin + k * PI / 4.0
		var t := Transform2D(ang, ball)
		var arc := PackedVector2Array()
		for j in 11:
			var q := lerpf(-1.2, 1.2, j / 10.0)
			arc.append(t * Vector2(cos(q) * r * 0.35, sin(q) * r * 0.92))
		draw_polyline(arc, Color(main.darkened(0.22), a), 1.0 * u, true)
	draw_arc(ball, r * 0.7, ball_spin, ball_spin + 2.0, 8, Color(main.lightened(0.3), a * 0.8), 1.2 * u, true)
	draw_arc(ball, r, 0.0, TAU, 24, ink, 1.0 * u, true)
