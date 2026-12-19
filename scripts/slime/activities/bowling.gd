class_name BowlingActivity
extends SlimeActivity
## Bowling: it sets up six pins in a row toward the far side of the screen
## (bowling_pins.gd), brings out its ball, carries it on its head to the
## start of its lane, takes aim and rolls it. The pins tumble with real
## physics; it counts them: a strike is a big deal, a gutter ball (none) a
## sad one. Then it stands them up again and goes for another roll. If the
## ball (or a pin) is on the far side of the pins, it leaps right over them.
## Grab the ball and roll it yourself: it watches, counts your pins and
## cheers. With practice its rolls go straighter and at a better speed.

enum Step { SETUP, FETCH, CARRY, AIM, WATCH, SCORE, YOURS }

const LANE := 420.0  # How far it rolls from (pixels at ui 1), at most.

var _pins: BowlingPins
var _ball: Ball
var _step := Step.SETUP
var _step_t := 0.0
var _next := 0.0
var _start_x := 0.0  # Where it rolls from.
var _rolls := 0
var _max_rolls := 0
var _yours := false  # The roll being watched is yours.
var _strikes := 0


func _init(slime: Slime) -> void:
	super(slime)
	name = "bowling"
	toy = "bowling"


func weight() -> float:
	if s.toys == null or s.needs.energy < 18.0:
		return 0.0
	if s.toys.first("bowling") != null:
		return 1.5
	return 0.5 if s.needs.energy > 30.0 and s.needs.happiness > 30.0 else 0.0


func _begin() -> void:
	_pins = s.toys.first("bowling") as BowlingPins
	_ball = s.toys.ball()
	_rolls = 0
	_strikes = 0
	_max_rolls = randi_range(3, 5)
	_next = 0.0
	if _pins != null:
		_lane_from_pins()
	_go(Step.SETUP if _pins == null else Step.FETCH)


func update(_delta: float) -> bool:
	var body := s.body
	var since := t - _step_t
	if _step == Step.SETUP:
		return _setup(since)
	if not is_instance_valid(_pins) or _pins.gone:
		return _drop_ball()
	_pins.touched()
	if not is_instance_valid(_ball) or _ball.gone:
		# The ball's gone: out pops another.
		_ball = s.toys.spawn_ball(s.head() + Vector2(0.0, 4.0 * body.px), Vector2(0.0, -500.0 * sqrt(body.px)))
		_go(Step.FETCH)
	_ball.touched()
	if _ball.held and _step != Step.YOURS:
		# You've got the ball: your go.
		_ball.carrier = Callable()
		_go(Step.YOURS)
	if t > 80.0 and _step != Step.WATCH and _step != Step.SCORE:
		return _drop_ball()
	match _step:
		Step.FETCH:
			brain.face_hint = "happy"
			_look_at(_ball.position)
			if not body.grounded or t < _next:
				return false
			if _rolls >= _max_rolls:
				return true
			var dx := _ball.position.x - body.feet.x
			var reach := body.rect.size.x * 0.5 + _ball.radius + 10.0 * body.px
			var r := _ball.radius
			var walled := minf(_ball.position.x - s.world.position.x, s.world.end.x - _ball.position.x) < r * 2.0
			var settled := _ball.vel.length() < 260.0 or walled  # Against a wall, it's not going anywhere.
			if absf(dx) < reach and settled and _ball.position.y > body.rect.position.y:
				# Up it goes, onto its head.
				_ball.carrier = func() -> Vector2: return s.hold_point() + Vector2(0.0, -_ball.radius + 3.0 * s.body.px)
				body.soft.squeeze(2.0)
				_go(Step.CARRY)
			else:
				_move_to(_clear_of_wall(_ball.position.x - signf(dx) * reach * 0.5, _ball.position.x, r))
		Step.CARRY:
			brain.face_hint = "happy"
			_look_at(_pins.position)
			if not body.grounded or t < _next:
				return false
			if absf(body.feet.x - _start_x) < 18.0 * body.px:
				if _pins.standing() < BowlingPins.COUNT:
					# Stands them all up again.
					_pins.set_up(_pins.front_x, _pins.dir)
					s.toys.happened.emit(&"poof", Vector2(_pins.position.x, s.world.end.y - 20.0 * s.toys.ui), 0.0)
				_go(Step.AIM)
			else:
				_move_to(_start_x)
		Step.AIM:
			# Eyes on the pins, a little crouch...
			brain.face_hint = "focused"
			brain.look_override = Vector2(_pins.dir, 0.1)
			body.squash_goal = 0.82
			body.lean_goal = -_pins.dir * 0.12
			if since > 0.7:
				_roll()
		Step.YOURS:
			brain.face_hint = "focused"
			_look_at(_ball.position)
			body.squash_goal = 0.9 + sin(t * 8.0) * 0.04
			if not _ball.held and since > 0.1:
				_yours = true
				_go(Step.WATCH)
		Step.WATCH:
			brain.face_hint = "focused"
			_look_at(_pins.position.lerp(_ball.position, 0.4))
			var still := _ball.vel.length() < 60.0 or not _ball.is_inside_tree()
			if since > 7.0 or (since > 1.2 and _pins.settled() and (still or _past_pins())):
				_score()
		Step.SCORE:
			brain.face_hint = "happy" if _pins.standing() <= BowlingPins.COUNT - 3 else "sad"
			if since > 1.6:
				_go(Step.FETCH)
				_next = t + 0.3
	return false


## Brings out the pins (and the ball).
func _setup(since: float) -> bool:
	var body := s.body
	brain.face_hint = "focused"
	body.squash_goal = 0.75
	if since < 0.55:
		return false
	var ui := s.toys.ui
	var row := (BowlingPins.COUNT - 1) * BowlingPins.GAP * ui
	var room_r := s.world.end.x - body.feet.x
	var room_l := body.feet.x - s.world.position.x
	var d := 1.0 if room_r > room_l else -1.0
	var wall := s.world.end.x if d > 0.0 else s.world.position.x
	var front := wall - d * (row + randf_range(40.0, 110.0) * ui)
	_pins = BowlingPins.new()
	s.toys.add(_pins)
	_pins.position = Vector2(front, s.world.end.y)
	_pins.set_up(front, d)
	_lane_from_pins()
	if _ball == null or not is_instance_valid(_ball):
		_ball = s.toys.spawn_ball(s.head() + Vector2(0.0, 4.0 * body.px), Vector2(-d * 120.0, -600.0) * sqrt(body.px))
	s.toys.happened.emit(&"poof", Vector2(front + d * row * 0.5, s.world.end.y - 20.0 * ui), 0.0)
	body.soft.squeeze(-4.0)
	s.feelings.happy = 1.0
	s.say("Bowling!", 1.2)
	_go(Step.FETCH)
	_next = t + 0.5
	return false


## Where it rolls from: a lane's length back from the front pin.
func _lane_from_pins() -> void:
	var ui := s.toys.ui
	var half := s.body.rect.size.x * 0.5 + 10.0 * ui
	var lo := s.world.position.x + half
	var hi := s.world.end.x - half
	var lane := clampf(absf(_pins.front_x - (s.world.position.x if _pins.dir > 0.0 else s.world.end.x)) - half, 160.0 * ui, LANE * ui)
	_start_x = clampf(_pins.front_x - _pins.dir * lane, lo, hi)


## Heads for `x`: hops, or a big leap over the pins if they're in the way.
func _move_to(x: float) -> void:
	var body := s.body
	var px := body.px
	var from := body.feet.x
	var near := body.rect.size.x * 0.5 + 6.0 * px
	var lo := minf(_pins.front_x, _pins.back_x()) - near
	var hi := maxf(_pins.front_x, _pins.back_x()) + near
	if _pins.standing() > 0 and maxf(from, x) > lo and minf(from, x) < hi and absf(x - from) > near:
		# The pins are in the way: over them in one go.
		var dir := signf(x - from)
		var land := hi + 12.0 * px if dir > 0.0 else lo - 12.0 * px
		if x > lo and x < hi:
			land = x  # What it's after is in among them.
		land = clampf(land, s.world.position.x + near, s.world.end.x - near)
		var vy := sqrt(2.0 * SlimeBrain.GRAVITY * (BowlingPins.PIN.y * s.toys.ui + body.rect.size.y * 0.75))
		var flight := 2.0 * vy / SlimeBrain.GRAVITY
		_jump(Vector2(clampf((land - from) / flight, -900.0, 900.0), -vy))
		_next = t + flight * 0.6
		return
	_hop_toward(x)
	_next = t + randf_range(0.12, 0.25)


## Rolls the ball at the pins.
func _roll() -> void:
	var body := s.body
	var px := body.px
	var d := _pins.dir
	var skill := _skill()
	_ball.carrier = Callable()
	_ball.position = Vector2(body.feet.x + d * (body.rect.size.x * 0.5 + _ball.radius + 2.0 * px), s.world.end.y - _ball.radius)
	_ball.vel = Vector2.ZERO
	var dist := absf(_pins.position.x - _ball.position.x)
	# Fast enough to get there with plenty to spare, give or take.
	var speed := sqrt(maxf(2.0 * 340.0 * dist, 0.0) + pow(lerpf(450.0, 650.0, skill), 2.0))
	speed *= 1.0 + randf_range(-1.0, 1.0) * lerpf(0.35, 0.1, skill)
	var lift := 30.0
	if randf() < lerpf(0.3, 0.06, skill):
		lift = randf_range(350.0, 600.0)  # Oops: a bouncy one, that may go right over.
	_ball.kick(Vector2(d * speed, -lift))
	_ball.spin = d * speed / _ball.radius
	body.lean_goal = d * 0.3
	body.soft.wobble(-d * 5.0)
	body.soft.squeeze(2.0)
	_rolls += 1
	_yours = false
	_go(Step.WATCH)


## Whether the ball has gone right past the pins.
func _past_pins() -> bool:
	return signf(_ball.position.x - _pins.back_x()) == _pins.dir and absf(_ball.position.x - _pins.back_x()) > 30.0 * s.toys.ui


## Counts the pins down, and says how it went.
func _score() -> void:
	var down := BowlingPins.COUNT - _pins.standing()
	var mine := not _yours
	_go(Step.SCORE)
	if down == BowlingPins.COUNT:
		_strikes += 1
		s.say("STRIKE!" if mine else "Strike! Wow!", 1.8)
		s.feelings.happy = 2.0
		s.needs.cheer(4.0)
		s.body.soft.squeeze(4.0)
		s.felt_love.emit(s.head(), 3)
		brain.face_hint = "wheee"
	elif down >= 3:
		s.say("%d pins!" % down if mine else "Nice roll! %d!" % down, 1.4)
		s.feelings.happy = 1.2
		s.needs.cheer(1.5)
	elif down > 0:
		s.say("Only %d..." % down if mine else "%d! Good try!" % down, 1.4)
	else:
		s.say("Gutter ball!" if mine else "Aww, missed!", 1.4)
		s.feelings.surprise = maxf(s.feelings.surprise, 0.3)
	if not mine:
		_max_rolls += 1  # You're playing: it plays on.


## Puts the ball down (it isn't carrying it any more) and stops.
func _drop_ball() -> bool:
	if is_instance_valid(_ball):
		_ball.carrier = Callable()
	return s.body.grounded


func finish() -> void:
	if is_instance_valid(_ball):
		_ball.carrier = Callable()


func _go(step: Step) -> void:
	_step = step
	_step_t = t
