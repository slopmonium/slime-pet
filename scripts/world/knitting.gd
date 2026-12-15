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
## The yarn ball's bands of wound strands: each a turn round y, then round x.
const YARN_BANDS: Array[Vector2] = [Vector2(0.0, 1.57), Vector2(1.05, 0.5), Vector2(2.1, -0.6), Vector2(0.5, 2.6)]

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
	built_from_parts = true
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
	# The strand, from the needles sagging down to the ball (under the rest).
	var a := alpha()
	var u := ui
	var ball := ball_at - position
	var from := Vector2(0.0, 2.0 * u)
	var to := ball + Vector2(0.0, -ball_radius() * 0.6)
	var sag := Vector2(0.0, minf(from.distance_to(to) * 0.35, 40.0 * u))
	var pts := PackedVector2Array()
	for k in 13:
		var f := k / 12.0
		pts.append(from.lerp(to, f) + sag * 4.0 * f * (1.0 - f))
	draw_polyline(pts, Color(Flat3D.INK, 0.8 * a), 2.6 * u, true)
	draw_polyline(pts, Color(_scarf.main_color.darkened(0.05), a), 1.4 * u, true)
	_draw_parts()


## Its shapes (Flat3D): the scarf so far hanging from the needles in rows
## (ribbed, with a stripe every few rows), the two needles crossed over its
## top, working, and the yarn ball on the floor, wound round and round.
func parts() -> Array[Flat3D.Part]:
	var u := ui
	var out: Array[Flat3D.Part] = []
	var main := _scarf.main_color
	var stripe := _scarf.stripe_color
	# The piece, row by row from the needles down (it bunches on the floor).
	var length := minf(maxf(PIECE_LENGTH * progress, 2.0) * u, world.end.y - position.y - 2.0 * u)
	var row := 4.0 * u
	var rows := maxi(ceili(length / row), 1)
	var sway := sin(_age * 1.3) * 1.5 * u
	var half := PIECE_WIDTH * 0.5 * u
	for i in rows:
		var h := minf(row, length - i * row)
		if h <= 0.2:
			break
		var y := -1.0 * u - i * row - h * 0.5
		var x := sway * (i * row) / maxf(length, 1.0)
		var striped := (i / 2) % 3 == 1
		var c := stripe if striped else (main if i % 2 == 0 else main.darkened(0.08))
		var r := Flat3D.box(Vector3(x, y, 4.0 * u), Vector3(half * 2.0, h + 0.2 * u, 3.0 * u), c)
		r.outline = false
		out.append(r)
	# Its outline, once, round the whole piece (rows don't get one each).
	var back := Flat3D.box(Vector3(sway * 0.5, -1.0 * u - length * 0.5, 3.6 * u), Vector3(half * 2.0, length, 2.4 * u), main.darkened(0.1))
	back.bias = -50.0
	out.append(back)
	# The needles: from a knob out at each side, in and up past each other.
	var s := sin(clack * TAU)
	for side in [-1.0, 1.0]:
		var base := Vector3(side * (half + 4.0 * u), -6.0 * u, (8.0 + side * 1.5) * u)
		var tip := base + Vector3(-side * NEEDLE * 0.86, NEEDLE * 0.2, 0.0).rotated(Vector3.BACK, -0.18 * s * side) * u
		out.append(Flat3D.rod(base, tip.lerp(base, 0.1), 1.1 * u, NEEDLE_COLOR, Flat3D.Kind.CYLINDER, 0.3))
		out.append(Flat3D.rod(tip.lerp(base, 0.1), tip, 1.1 * u, NEEDLE_COLOR, Flat3D.Kind.CONE))
		out.append(Flat3D.ball(base, 2.6 * u, KNOB_COLOR, 0.6))
	# The ball of yarn, turning as it rolls, its wound strands round it.
	var b := ball_at - position
	var at := Vector3(b.x, -b.y, 0.0)
	var r := ball_radius()
	out.append(Flat3D.ball(at, r, main.darkened(0.22), 0.0))
	# Wound yarn: bands of strands going round it, each band a few strands
	# side by side at slightly different angles, the bands crossing each
	# other; the outer two lighter and the middle one darker, so they read
	# as strands.
	var spin := Basis(Vector3.BACK, -ball_spin)
	for band in YARN_BANDS:
		var axis := Basis(Vector3.UP, band.x) * Basis(Vector3.RIGHT, band.y)
		for j in 3:
			var turn := spin * axis * Basis(Vector3.FORWARD, (j - 1.0) * 0.36)
			var c := main.lightened(0.2) if j != 1 else main.darkened(0.06)
			var strand := Flat3D.ring(at, r * 0.98, 0.9 * u, c, turn)
			strand.outline = false
			out.append(strand)
	return out
