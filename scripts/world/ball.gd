class_name Ball
extends Node2D
## A bouncy ball the slime plays with. It falls, bounces, rolls and bounces
## off the slime; you can grab it, carry it and throw it.
##
## It doesn't stay forever: once nobody (you or the slime) has touched it for
## LIFETIME seconds it fades away, and so it does once you haven't touched it
## for PLAY_LIMIT seconds, however much the slime plays with it.

signal hit_body(at: Vector2, speed: float)  # Bounced off the slime.
signal grabbed  # You picked it up.
signal thrown  # You let go of it.

const BASE_RADIUS := 15.0
const GRAVITY := 1700.0
const BOUNCE := 0.72  # Share of speed kept bouncing off the floor or walls.
const LIFETIME := 25.0  # Seconds untouched before it fades away.
const PLAY_LIMIT := 90.0  # Seconds without you touching it before it fades away.
const FADE_TIME := 1.2

const COLORS := [Color(1.0, 0.42, 0.42), Color(1.0, 0.82, 0.3), Color(0.38, 0.7, 1.0)]

var ui := 1.0
var world := Rect2(0, 0, 1280, 720)
var vel := Vector2.ZERO
var spin := 0.0
var ang := 0.0
var held := false
var gone := false  # Faded away (or fading): no longer playable.
## Returns the slime's body as [Rect2 bounds, Vector2 velocity], so the ball
## can bounce off it without knowing what a slime is. Set by the toybox.
var obstacle := Callable()

var _idle := 0.0  # Seconds since anyone touched it.
var _since_user := 0.0  # Seconds since you touched it.
var _age := 0.0
var _fade := 1.0
var _squash := 0.0  # Visual squash after a bounce (0-1).
var _squash_dir := Vector2.DOWN
var _grab_off := Vector2.ZERO
var _prev_hit := false

var radius: float:
	get:
		return BASE_RADIUS * ui


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_age += delta
	_squash = move_toward(_squash, 0.0, delta * 5.0)
	if not held:
		_idle += delta
		_since_user += delta
		_move(delta)
	if _idle > LIFETIME or _since_user > PLAY_LIMIT:
		gone = true
		_fade -= delta / FADE_TIME
		if _fade <= 0.0:
			queue_free()
	queue_redraw()


## Someone touched it (`by_user`: you): it stays around longer.
func touched(by_user := false) -> void:
	if by_user:
		_since_user = 0.0
	elif _since_user > PLAY_LIMIT:
		return  # Time to go, slime.
	if _fade > 0.0:
		_fade = 1.0
	gone = false
	_idle = 0.0


## A kick (screen pixels/second, added to its velocity).
func kick(v: Vector2) -> void:
	vel += v
	spin += v.x / maxf(radius, 1.0) * 0.5
	_bounce_squash(-v)
	touched()


func _move(delta: float) -> void:
	var r := radius
	vel.y += GRAVITY * delta
	vel *= exp(-0.15 * delta)  # A little air drag.
	position += vel * delta
	ang += spin * delta
	if position.y + r >= world.end.y:
		position.y = world.end.y - r
		if vel.y > 120.0:
			_bounce_squash(Vector2.DOWN, vel.y)
			vel.y = -vel.y * BOUNCE
		else:
			vel.y = 0.0
			vel.x = move_toward(vel.x, 0.0, 260.0 * delta)
		spin = lerpf(spin, vel.x / r, 0.5)  # Rolls along the floor.
	if position.x - r < world.position.x:
		position.x = world.position.x + r
		_bounce_squash(Vector2.LEFT, -vel.x)
		vel.x = absf(vel.x) * BOUNCE
	elif position.x + r > world.end.x:
		position.x = world.end.x - r
		_bounce_squash(Vector2.RIGHT, vel.x)
		vel.x = -absf(vel.x) * BOUNCE
	if position.y - r < world.position.y:
		position.y = world.position.y + r
		vel.y = absf(vel.y) * BOUNCE
	_bounce_off_body()
	# The slime can't push it through a wall.
	position = position.clamp(world.position + Vector2(r, r), world.end - Vector2(r, r))


## Bounces off the slime, treating its body as an ellipse.
func _bounce_off_body() -> void:
	if not obstacle.is_valid():
		return
	var info: Array = obstacle.call()
	var box: Rect2 = info[0]
	var body_vel: Vector2 = info[1]
	if not box.has_area():
		return
	var half := box.size * 0.5
	var c := box.get_center()
	var r := radius
	var d := position - c
	# Distance in the ellipse's units, grown by the ball's radius.
	var rx := half.x + r
	var ry := half.y + r
	var k := Vector2(d.x / rx, d.y / ry)
	var hit := k.length() < 1.0
	if hit:
		var n := Vector2(d.x / (rx * rx), d.y / (ry * ry)).normalized()
		if n == Vector2.ZERO:
			n = Vector2.UP
		position = c + k.normalized() * Vector2(rx, ry)
		var rel := vel - body_vel
		var into := rel.dot(n)
		if into < 0.0:
			rel -= n * into * 1.75  # Bouncy jelly.
			vel = rel + body_vel
			vel.y = minf(vel.y, -80.0) if n.y < -0.5 else vel.y
			spin += rel.x / r * 0.3
			if not _prev_hit:
				_bounce_squash(-n, -into)
				hit_body.emit(position - n * r, -into)
	_prev_hit = hit


func _bounce_squash(dir: Vector2, speed := 600.0) -> void:
	_squash = clampf(speed / 1400.0, _squash, 0.35)
	_squash_dir = dir.normalized() if dir != Vector2.ZERO else Vector2.DOWN


# ---------------------------------------------------------------- The hand


func grab(at: Vector2) -> void:
	_grab_off = position - at
	held = true
	vel = Vector2.ZERO
	touched(true)
	grabbed.emit()


func drag_to(mouse: Vector2, mouse_vel: Vector2, delta: float) -> void:
	var r := Vector2.ONE * radius
	position = position.lerp(mouse + _grab_off, 1.0 - exp(-30.0 * delta)).clamp(world.position + r, world.end - r)
	spin = lerpf(spin, mouse_vel.x * 0.01, 1.0 - exp(-6.0 * delta))
	ang += spin * delta
	touched(true)


func release(mouse_vel: Vector2) -> void:
	held = false
	vel = mouse_vel.limit_length(2600.0)
	touched(true)
	thrown.emit()


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if _fade <= 0.0:
		return
	var r := radius * 1.25 + 6.0 * ui
	out.append(Shapes.ellipse((position / 2.0).round() * 2.0, r, r, 0.0, 14))


# ---------------------------------------------------------------- Drawing


func _draw() -> void:
	var pop := minf(_age * 6.0, 1.0)
	var size := radius * (0.3 + 0.7 * pop + sin(pop * PI) * 0.25)
	var a := clampf(_fade, 0.0, 1.0)
	# Squash along the last bounce, stretch across it.
	var sq := 1.0 - _squash
	var axis := _squash_dir.angle()
	draw_set_transform(Vector2.ZERO, axis, Vector2(sq, 1.0 / sq))
	var outline := Color(0.25, 0.2, 0.3, 0.85 * a)
	draw_circle(Vector2.ZERO, size + maxf(1.0, 1.5 * ui), outline)
	draw_circle(Vector2.ZERO, size, Color(1.0, 0.97, 0.93, a))
	# Three coloured wedges that turn with the ball, like a beach ball.
	var squash := Transform2D(axis, Vector2(sq, 1.0 / sq), 0.0, Vector2.ZERO)
	draw_set_transform_matrix(squash * Transform2D(ang - axis, Vector2.ZERO))
	for i in 3:
		var a0 := float(i) * TAU / 3.0
		var pts := PackedVector2Array([Vector2.ZERO])
		for j in 9:
			pts.append(Vector2.from_angle(a0 + j * (TAU / 6.0) / 8.0) * size)
		draw_colored_polygon(pts, Color(COLORS[i], a))
	draw_circle(Vector2.ZERO, size * 0.22, Color(1.0, 0.97, 0.93, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Shine.
	draw_circle(Vector2(-0.35, -0.4) * size, size * 0.2, Color(1, 1, 1, 0.75 * a))
