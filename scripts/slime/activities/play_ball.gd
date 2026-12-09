class_name PlayBallActivity
extends SlimeActivity
## Plays with its ball: pops one out of its head if there isn't one out yet,
## then hops after it, bounces it off its head and kicks it about. While you
## hold the ball it watches it, waiting for the throw.

var _dur := 0.0
var _ball: Ball = null
var _next := 0.0  # When it may hop or kick next (seconds since start).


func _init(slime: Slime) -> void:
	super(slime)
	name = "ball"
	hyped = true


func weight() -> float:
	if s.toys == null or s.needs.energy < 20.0:
		return 0.0
	if s.toys.ball() != null:
		return 5.0  # There's a ball lying around: of course it wants to play.
	return 1.5 if s.needs.energy > 35.0 and s.needs.happiness > 40.0 else 0.0


func _begin() -> void:
	_dur = randf_range(10.0, 16.0)
	_ball = s.toys.ball()
	_next = 0.7 if _ball == null else 0.2


func update(_delta: float) -> bool:
	var body := s.body
	var px := body.px
	if _ball == null:
		# Brings a ball out: a squeeze... and pop! out of the top of its head.
		brain.face_hint = "focused"
		body.squash_goal = 0.72
		if t < 0.6:
			return false
		var up := Vector2(_side * randf_range(90.0, 180.0), -randf_range(620.0, 760.0)) * sqrt(px)
		_ball = s.toys.spawn_ball(s.head() + Vector2(0.0, 4.0 * px), up)
		body.soft.squeeze(-5.0)
		s.feelings.happy = 1.0
		_next = t + 0.6
		return false
	if not is_instance_valid(_ball) or _ball.gone:
		return true  # The ball's gone.
	var to_ball := _ball.position - body.eyes()
	brain.look_override = to_ball / maxf(to_ball.length(), 1.0) * clampf(to_ball.length() / (120.0 * px), 0.0, 1.0)
	if _ball.held:
		# Waiting for you to throw it: bouncing on the spot, eyes on the ball.
		brain.face_hint = "focused"
		body.squash_goal = 0.88 + sin(t * 9.0) * 0.05
		body.lean_goal = clampf(to_ball.x / (400.0 * px), -1.0, 1.0) * 0.12
		_dur = maxf(_dur, t + 6.0)
		_next = maxf(_next, t + 0.25)
		return false
	brain.face_hint = "happy"
	if t >= _dur or s.needs.energy < 12.0:
		return body.grounded
	if not body.grounded or t < _next:
		return false
	var dx := _ball.position.x - body.feet.x
	var reach := body.rect.size.x * 0.5 + _ball.radius + 14.0 * px
	var low := _ball.position.y > body.rect.position.y
	if absf(dx) < reach and low:
		_kick(signf(dx) if dx != 0.0 else _side)
	else:
		# Hop after it (a small hop when it's close).
		var vx := clampf(dx * 1.4, -420.0, 420.0) * sqrt(px)
		var vy := lerpf(330.0, 460.0, clampf(absf(dx) / (500.0 * px), 0.0, 1.0)) * sqrt(px)
		s.launch(Vector2(vx, -vy))
		_next = t + randf_range(0.15, 0.35)
	return false


## Boots the ball away from itself (back over its head if it's against a wall).
func _kick(dir: float) -> void:
	var px := s.body.px
	var room := (s.world.end.x - _ball.position.x) if dir > 0.0 else (_ball.position.x - s.world.position.x)
	var vx := randf_range(260.0, 560.0)
	if room < 120.0 * px:
		dir = -dir  # Pinned against the wall: scoops it back over its head.
		vx *= 0.5
	_ball.kick(Vector2(dir * vx, -randf_range(380.0, 760.0)) * sqrt(px))
	s.body.lean_goal = dir * 0.3
	s.body.soft.wobble(dir * -6.0)
	s.body.soft.squeeze(3.0)
	s.feelings.happy = 1.0
	_n += 1
	if _n % 3 == 0:
		s.felt_love.emit(s.head(), 1)
	_next = t + randf_range(0.35, 0.6)
