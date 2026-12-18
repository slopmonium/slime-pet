class_name Bunny
extends Toy
## A white bunny from the magic hat. It hops about on its own, ears flopping,
## and bounces off the slime; pick it up and toss it. After a while it hops
## back to the hat and dives in (or, with no hat, just fades away).

const SIZE := 13.0  # Body radius, pixels at ui 1.
const GRAVITY := 1800.0

var vel := Vector2.ZERO
## The hat it came out of (it goes home to it), if any.
var hat: Toy
## Seconds until it heads home.
var home_in := 25.0

var _grounded := false
var _hop_t := 0.6
var _face := 1.0
var _ear := 0.0  # Ears swing (radians), on a spring.
var _ear_v := 0.0
var _sq := 0.0
var _home := false
var _diving := false
var _twitch := 0.0


func _init() -> void:
	kind = "bunny"
	game = "magic"
	lifetime = 60.0
	play_limit = 120.0
	_face = -1.0 if randf() < 0.5 else 1.0


func reach() -> float:
	return SIZE * ui


func tick(delta: float) -> void:
	_twitch += delta
	_ear_v += (-160.0 * _ear - 7.0 * _ear_v - vel.y * 0.004) * delta
	_ear = clampf(_ear + _ear_v * delta, -0.7, 0.9)
	_sq = move_toward(_sq, 0.0, delta * 3.0)
	if held:
		return
	home_in -= delta
	if home_in <= 0.0 or gone:
		_home = true
	var r := reach()
	vel.y += GRAVITY * delta
	position += vel * delta
	var has_hat := is_instance_valid(hat) and not hat.gone and not hat.is_queued_for_deletion()
	if _diving and has_hat and vel.y > 0.0 and position.y > hat.position.y - 10.0 * ui:
		happened.emit(&"poof", position, 0.0)  # Back into the hat!
		queue_free()
		return
	_grounded = false
	if position.y + r >= world.end.y:
		position.y = world.end.y - r
		if vel.y > 200.0 * ui:
			_sq = clampf(vel.y / (1500.0 * ui), 0.1, 0.35)
		vel = Vector2.ZERO
		_grounded = true
		_diving = false
	if position.x - r < world.position.x or position.x + r > world.end.x:
		position.x = clampf(position.x, world.position.x + r, world.end.x - r)
		vel.x = -vel.x * 0.4
		_face = signf(vel.x) if vel.x != 0.0 else -_face
	_bounce_off_slime()
	if _grounded:
		_hop_t -= delta
		if _hop_t <= 0.0:
			_hop(has_hat)


func _hop(has_hat: bool) -> void:
	_hop_t = randf_range(0.5, 1.4)
	if _home and has_hat:
		var dx := hat.position.x - position.x
		if absf(dx) < 24.0 * ui:
			# Dive into the hat.
			_diving = true
			vel = Vector2(dx * 3.0, -470.0) * ui
			return
		_face = signf(dx)
		vel = Vector2(_face * minf(absf(dx) * 1.8, 260.0), -randf_range(300.0, 380.0)) * ui
		return
	if _home:
		lifetime = 0.0  # No hat to go home to: off it goes.
		return
	if randf() < 0.3:
		_face = -_face
	vel = Vector2(_face * randf_range(60.0, 200.0), -randf_range(240.0, 360.0)) * ui
	_ear_v -= 4.0


func _bounce_off_slime() -> void:
	for info: Array in slime_bodies():
		var moved := [position]
		var n := push_out_of(info[0], position, reach(), moved)
		if n == Vector2.ZERO:
			continue
		position = moved[0]
		var rel := vel - (info[1] as Vector2)
		var into := rel.dot(n)
		if into < 0.0:
			vel -= n * into * 1.5
			_face = signf(n.x) if n.x != 0.0 else _face


func grab(at: Vector2) -> void:
	vel = Vector2.ZERO
	_diving = false
	super(at)


func release(mouse_vel: Vector2) -> void:
	vel = mouse_vel.limit_length(1800.0)
	_hop_t = 0.8
	super(mouse_vel)


func _draw() -> void:
	var a := alpha()
	var k := ui
	var sq := 1.0 - _sq
	draw_set_transform(Vector2(0.0, SIZE * k * _sq), 0.0, Vector2(_face / sq, sq))
	var ink := Color(0.5, 0.48, 0.58, a)
	var fur := Color(1, 1, 1, a)
	var pink := Color(1.0, 0.68, 0.76, a)
	# Ears behind the head, swinging back as it hops.
	for i in 2:
		var base := Vector2(3.0 + i * 4.0, -12.0) * k
		var ang := -0.25 + i * 0.3 + _ear
		var c := base + Vector2(0.0, -8.0 * k).rotated(ang)
		draw_colored_polygon(Shapes.ellipse(c, 3.6 * k, 9.0 * k, ang, 12), ink)
		draw_colored_polygon(Shapes.ellipse(c, 2.6 * k, 7.8 * k, ang, 12), fur)
		draw_colored_polygon(Shapes.ellipse(c + Vector2(0.0, 0.5 * k).rotated(ang), 1.2 * k, 5.5 * k, ang, 10), pink)
	# Tail, body, head.
	draw_circle(Vector2(-12.0, 3.0) * k, 4.2 * k, ink)
	draw_circle(Vector2(-12.0, 3.0) * k, 3.4 * k, fur)
	draw_colored_polygon(Shapes.ellipse(Vector2(-1.0, 3.0) * k, 12.5 * k, 10.5 * k, 0.0, 20), ink)
	draw_colored_polygon(Shapes.ellipse(Vector2(-1.0, 3.0) * k, 11.4 * k, 9.4 * k, 0.0, 20), fur)
	draw_circle(Vector2(7.0, -5.0) * k, 7.6 * k, ink)
	draw_circle(Vector2(7.0, -5.0) * k, 6.6 * k, fur)
	draw_circle(Vector2(9.5, -6.5) * k, 1.4 * k, Color(0.15, 0.1, 0.2, a))
	draw_circle(Vector2(9.9, -7.0) * k, 0.5 * k, Color(1, 1, 1, a))
	var nose := Vector2(13.4, -4.2 + sin(_twitch * 18.0) * 0.4) * k
	draw_circle(nose, 1.4 * k, pink)
	draw_circle(Vector2(8.0, -2.5) * k, 1.8 * k, Color(1.0, 0.7, 0.78, 0.6 * a))
	draw_circle(Vector2(5.0, 12.0) * k, 3.0 * k, ink)
	draw_circle(Vector2(5.0, 12.0) * k, 2.3 * k, fur)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
