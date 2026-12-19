class_name Ball
extends Toy
## A bouncy ball the slime plays with. It falls, bounces, rolls and bounces
## off the slime; you can grab it, carry it and throw it. The slime can carry
## it on its head (`carrier`), to bowl it.

const BASE_RADIUS := 15.0
const GRAVITY := 1700.0
const BOUNCE := 0.72  # Share of speed kept bouncing off the floor or walls.

const COLORS := [Color(1.0, 0.42, 0.42), Color(1.0, 0.82, 0.3), Color(0.38, 0.7, 1.0)]

var vel := Vector2.ZERO
var spin := 0.0
var ang := 0.0

var _squash := 0.0  # Visual squash after a bounce (0-1).
var _squash_dir := Vector2.DOWN
var _prev_hits := {}  # The slimes (keys) it was touching last frame.

var radius: float:
	get:
		return BASE_RADIUS * ui


func _init() -> void:
	kind = "ball"


func tick(delta: float) -> void:
	_squash = move_toward(_squash, 0.0, delta * 5.0)
	if held:
		return
	if carrier.is_valid():
		position = position.lerp(carrier.call(), 1.0 - exp(-25.0 * delta))
		vel = Vector2.ZERO
		spin = lerpf(spin, 0.0, 1.0 - exp(-4.0 * delta))
		ang += spin * delta
		touched()
		return
	_move(delta)


func reach() -> float:
	return radius


## A kick (screen pixels/second, added to its velocity).
func kick(v: Vector2) -> void:
	vel += v
	spin += v.x / maxf(radius, 1.0) * 0.5
	_bounce_squash(-v)
	touched()


## Thrown off a seesaw's seat (Toy.fling()).
func fling(v: Vector2) -> void:
	vel = Vector2.ZERO
	kick(v)
	spin = signf(v.x) * 8.0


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
			if vel.y > 250.0:
				_splash_down(position + Vector2(0.0, r), vel.y * 0.5)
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


## Bounces off whichever slime it runs into, treating its body as an ellipse.
func _bounce_off_body() -> void:
	var r := radius
	var hits := {}
	for info: Array in slime_bodies():
		var body_vel: Vector2 = info[1]
		var moved := [position]
		var n := push_out_of(info[0], position, r, moved)
		if n == Vector2.ZERO:
			continue
		hits[info[2]] = true
		if _boxed_in(info[0], moved[0]):
			_squirt_out(info[0], body_vel, not _prev_hits.has(info[2]))
			continue
		position = moved[0]
		var rel := vel - body_vel
		var into := rel.dot(n)
		if into < 0.0:
			rel -= n * into * 1.75  # Bouncy jelly.
			vel = rel + body_vel
			vel.y = minf(vel.y, -80.0) if n.y < -0.5 else vel.y
			spin += rel.x / r * 0.3
			if not _prev_hits.has(info[2]):
				_bounce_squash(-n, -into)
				hit_body.emit(position - n * r, -into)
	_prev_hits = hits


## Whether pushing it out of the slime's body (`box`) to `p` goes through a
## wall or the floor so far that, kept inside them (as _move() keeps it), it'd
## still be deep inside the body. A little way in is fine: it slides out.
func _boxed_in(box: Rect2, p: Vector2) -> bool:
	var r := radius
	var kept := p.clamp(world.position + Vector2(r, r), world.end - Vector2(r, r))
	if kept == p:
		return false
	var d := (kept - box.get_center()) / (box.size * 0.5 + Vector2(r, r))
	return d.length() < 0.9


## Pinned between a slime and a wall or the floor: the jelly squeezes it out
## the nearest way that's open (over the top, or out to the side), quickly
## but not all at once, so it pops out instead of staying stuck inside.
func _squirt_out(box: Rect2, body_vel: Vector2, first: bool) -> void:
	var r := radius
	var lo := world.position + Vector2(r, r)
	var hi := world.end - Vector2(r, r)
	var c := box.get_center()
	var rx := box.size.x * 0.5 + r
	var ry := box.size.y * 0.5 + r
	var p := position.clamp(lo, hi)
	# Where it could come out: straight up, or level out either side.
	var u := clampf((p.x - c.x) / rx, -1.0, 1.0)
	var w := clampf((p.y - c.y) / ry, -1.0, 1.0)
	var exits := [Vector2(p.x, c.y - ry * sqrt(1.0 - u * u))]
	for side in [-1.0, 1.0]:
		var e := Vector2(c.x + side * rx * sqrt(1.0 - w * w), p.y)
		if e.x >= lo.x and e.x <= hi.x:
			exits.append(e)
	var best: Vector2 = exits[0]
	for e: Vector2 in exits:
		if e.distance_squared_to(p) < best.distance_squared_to(p):
			best = e
	var dir := (best - p).normalized() if best != p else Vector2.UP
	var speed := maxf(vel.dot(dir), 560.0 * sqrt(ui))
	vel = dir * speed + Vector2(body_vel.x * 0.5, minf(body_vel.y, 0.0))
	position = p  # Its new speed carries it out over the next few frames.
	if first:
		_bounce_squash(-dir, speed)


func _bounce_squash(dir: Vector2, speed := 600.0) -> void:
	_squash = clampf(speed / 1400.0, _squash, 0.35)
	_squash_dir = dir.normalized() if dir != Vector2.ZERO else Vector2.DOWN


# ---------------------------------------------------------------- Other toys


func solids() -> Array[ToyPhysics.Solid]:
	if carrier.is_valid():
		return []
	return [_solid(position, radius, vel, 0.7, BOUNCE)]  # Rubber: a bit lighter than a block.


func bumped(_s: ToyPhysics.Solid, dv: Vector2, push: Vector2, speed: float) -> void:
	vel += dv
	position += push
	if dv != Vector2.ZERO:
		spin += dv.x / maxf(radius, 1.0) * 0.3
	if speed > 150.0 * ui:
		_bounce_squash(-dv, speed)


func catches_rain() -> bool:
	return not held and not carrier.is_valid()


# ---------------------------------------------------------------- The hand


func grab(at: Vector2) -> void:
	vel = Vector2.ZERO
	carrier = Callable()
	super(at)


func drag_to(mouse: Vector2, mouse_vel: Vector2, delta: float) -> void:
	var r := Vector2.ONE * radius
	position = position.lerp(mouse + _grab_off, 1.0 - exp(-30.0 * delta)).clamp(world.position + r, world.end - r)
	spin = lerpf(spin, mouse_vel.x * 0.01, 1.0 - exp(-6.0 * delta))
	ang += spin * delta
	touched(true)


func release(mouse_vel: Vector2) -> void:
	vel = mouse_vel.limit_length(2600.0)
	super(mouse_vel)


# ---------------------------------------------------------------- Drawing


## Round it, stretched as it is after a bounce (on Windows the region also
## clips what's drawn).
func collect_regions(out: Array[PackedVector2Array]) -> void:
	if _fade <= 0.0:
		return
	var r := (reach() * 1.25 + 6.0 * ui) / (1.0 - _squash)
	out.append(Shapes.ellipse((position / 2.0).round() * 2.0, r, r, 0.0, 14))


func _draw() -> void:
	var pop := minf(_age * 6.0, 1.0)
	var size := radius * (0.3 + 0.7 * pop + sin(pop * PI) * 0.25)
	var a := alpha()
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
