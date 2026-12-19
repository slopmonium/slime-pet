class_name PlayBallActivity
extends SlimeActivity
## Plays with its ball: pops one out of its head if there isn't one out yet,
## then hops after it, bounces it off its head and kicks it about. While you
## hold the ball it watches it, waiting for the throw. Playing with its pal
## (a visit, friends.gd), it passes the ball to it instead.

var _dur := 0.0
var _ball: Ball = null
var _next := 0.0  # When it may hop or kick next (seconds since start).


func _init(slime: Slime) -> void:
	super(slime)
	name = "ball"
	toy = "ball"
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
	if _ball == null and s.host != null:
		return true  # A visitor doesn't get its host's toys out.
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
	_look_at(_ball.position)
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
	var pal := _pal()
	if pal != null and not _my_side(pal):
		_wait_for_pass(pal)
		return false
	var dx := _ball.position.x - body.feet.x
	var reach := body.rect.size.x * 0.5 + _ball.radius + 14.0 * px
	var low := _ball.position.y > body.rect.position.y
	if absf(dx) < reach and low:
		_kick(signf(dx) if dx != 0.0 else _side)
	else:
		_hop_toward(_clear_of_wall(_ball.position.x, _ball.position.x, _ball.radius))  # Hop after it.
		_next = t + randf_range(0.15, 0.35)
	return false


## Boots the ball away from itself (back over its head if it's against a wall),
## or to its pal if it's playing too.
func _kick(dir: float) -> void:
	var px := s.body.px
	var pal := _pal()
	if pal != null and absf(pal.position.x - _ball.position.x) > 140.0 * px:
		_pass(pal)
		return
	var room := (s.world.end.x - _ball.position.x) if dir > 0.0 else (_ball.position.x - s.world.position.x)
	var vx := randf_range(260.0, 560.0)
	var vy := randf_range(380.0, 760.0)
	if room < 120.0 * px:
		# Pinned against the wall: scoops it back up high over its head
		# (lower, and it'd only bounce off its own body back into the corner).
		dir = -dir
		vx *= 0.5
		vy = randf_range(800.0, 950.0)
	_ball.kick(Vector2(dir * vx, -vy) * sqrt(px))
	s.body.lean_goal = dir * 0.3
	s.body.soft.wobble(dir * -6.0)
	s.body.soft.squeeze(3.0)
	s.feelings.happy = 1.0
	_n += 1
	if _n % 3 == 0:
		s.felt_love.emit(s.head(), 1)
	_next = t + randf_range(0.35, 0.6)


## Its pal, if it's playing ball too (a visit, friends.gd): then they pass.
func _pal() -> Slime:
	var pal := s.pal
	return pal if pal != null and pal.brain.activity_name() == "ball" else null


## Whether the ball's on its half (nearer it than its pal).
func _my_side(pal: Slime) -> bool:
	var mid := (s.position.x + pal.position.x) * 0.5
	return signf(_ball.position.x - mid) == signf(s.position.x - mid)


## The ball's on its pal's side: it waits for the pass, bouncing on the
## spot, a good passing distance from its pal (not too close, not too far).
func _wait_for_pass(pal: Slime) -> void:
	var body := s.body
	brain.face_hint = "focused"
	body.squash_goal = 0.9 + sin(t * 8.0) * 0.04
	var w := body.rect.size.x
	var gap := absf(pal.position.x - s.position.x)
	var away := 1.0 if s.position.x >= pal.position.x else -1.0
	var room := (s.world.end.x - body.rect.end.x) if away > 0.0 else (body.rect.position.x - s.world.position.x)
	if gap < 2.8 * w and room > w:
		_hop_toward(s.position.x + away * w)  # Back up a little.
		_next = t + randf_range(0.5, 0.8)
	elif gap > 6.0 * w:
		_hop_toward(s.position.x - away * w)  # Closer.
		_next = t + randf_range(0.5, 0.8)
	else:
		_next = t + 0.1


## A lob that lands just in front of its pal, for it to kick back.
func _pass(pal: Slime) -> void:
	var px := s.body.px
	var toward := signf(pal.position.x - _ball.position.x)
	var land := pal.position.x - toward * (pal.body.rect.size.x * 0.5 + _ball.radius + 40.0 * px)
	var vy := randf_range(560.0, 720.0) * sqrt(px)
	var flight := 2.0 * vy / Ball.GRAVITY
	var vx := clampf((land - _ball.position.x) / flight, -950.0 * sqrt(px), 950.0 * sqrt(px))
	_ball.kick(Vector2(vx, -vy) - _ball.vel)  # Exactly this lob, whatever it was doing.
	s.body.lean_goal = toward * 0.3
	s.body.soft.wobble(toward * -6.0)
	s.body.soft.squeeze(3.0)
	s.feelings.happy = 1.0
	_n += 1
	if _n % 3 == 0:
		s.felt_love.emit(s.head(), 1)
	if _n % 4 == 1 and not s.speech.is_saying() and randf() < 0.6:
		s.say(["To you!", "Catch!", "Your turn!", "Pass!"].pick_random(), 1.2)
	_next = t + randf_range(0.35, 0.6)
