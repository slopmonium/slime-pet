class_name FootballActivity
extends SlimeActivity
## Football: it puts a goal against the far side of the screen (goal.gd) and
## takes shots at it with its ball. You're the goalkeeper: move your cursor
## near the goal and it wears a big glove that knocks the ball away. It
## cheers its goals, grumbles at your saves and groans when it misses. Grab
## the ball and it's your turn: it dashes into goal and dives (well, jumps)
## to save your shot. With practice it shoots more accurately and saves more.

enum Step { SETUP, SHOOT, CARRY, AIM, WATCH, KEEP, REACT }

const FAR := 520.0  # Further out than this (pixels at ui 1) it dribbles closer first.
const NEAR := 150.0  # Closer than this to the goal it carries the ball back out.
const SPOT := 300.0  # Where it puts the ball down to shoot (pixels at ui 1 from the goal).

var _goal: Goal
var _ball: Ball
var _step := Step.SETUP
var _step_t := 0.0
var _next := 0.0
var _shots := 0
var _max_shots := 0
var _goals := 0  # The goal's count when the shot was taken.
var _saves := 0
var _face := ""  # Its face while it reacts.
var _yours := false  # Your shot is on its way.
var _jumped := false  # It's jumped for your shot.
var _toward := false  # Your shot was heading for goal.
var _saved_t := -1.0  # When your glove got its shot (it waits to see if it still goes in).


func _init(slime: Slime) -> void:
	super(slime)
	name = "football"
	toy = "football"
	hyped = true


func weight() -> float:
	if s.toys == null or s.needs.energy < 22.0:
		return 0.0
	if s.toys.first("football") != null:
		return 1.5
	return 0.55 if s.needs.energy > 35.0 and s.needs.happiness > 35.0 else 0.0


func _begin() -> void:
	_goal = s.toys.first("football") as Goal
	_ball = s.toys.ball()
	_shots = 0
	_max_shots = randi_range(4, 6)
	_next = 0.0
	_go(Step.SETUP if _goal == null else Step.SHOOT)


func update(_delta: float) -> bool:
	var body := s.body
	var since := t - _step_t
	if _step == Step.SETUP:
		return _setup(since)
	if not is_instance_valid(_goal) or _goal.gone:
		return body.grounded
	if not is_instance_valid(_ball) or _ball.gone:
		_ball = s.toys.spawn_ball(s.head() + Vector2(0.0, 4.0 * body.px), Vector2(0.0, -560.0 * sqrt(body.px)))
		_go(Step.SHOOT)
	_goal.touched()
	_ball.touched()
	_goal.guarding = _step in [Step.SHOOT, Step.AIM, Step.WATCH] or (_step == Step.REACT and not _yours)
	if _ball.held and _step != Step.KEEP:
		_ball.carrier = Callable()
		_go(Step.KEEP)  # Your go: into goal!
		_yours = false
		_jumped = false
		_toward = false
	if t > 90.0 and _step != Step.WATCH:
		return body.grounded
	match _step:
		Step.SHOOT:
			return _line_up()
		Step.CARRY:
			_carry()
		Step.AIM:
			brain.face_hint = "focused"
			brain.look_override = Vector2(_goal.side, -0.2)
			body.squash_goal = 0.8
			body.lean_goal = -_goal.side * 0.15
			if since > 0.6:
				_shoot()
		Step.WATCH:
			brain.face_hint = "focused"
			_look_at(_ball.position)
			if _goal.goals != _goals:
				_react("goal")
			elif _goal.saves != _saves:
				if _saved_t < 0.0:
					_saved_t = t
				elif t - _saved_t > 0.6:
					_react("saved")
			elif since > 4.0 or (since > 0.9 and _ball.vel.length() < 80.0):
				_react("miss")
		Step.KEEP:
			_keep(since)
		Step.REACT:
			brain.face_hint = _face
			if since > 1.5 and body.grounded:
				_go(Step.SHOOT)
	return false


## Brings out the goal (and the ball).
func _setup(since: float) -> bool:
	var body := s.body
	brain.face_hint = "focused"
	body.squash_goal = 0.75
	if since < 0.55:
		return false
	var room_r := s.world.end.x - body.feet.x
	var room_l := body.feet.x - s.world.position.x
	_goal = Goal.new()
	s.toys.add(_goal)
	_goal.place_at(1.0 if room_r > room_l else -1.0)
	if _ball == null or not is_instance_valid(_ball):
		_ball = s.toys.spawn_ball(s.head() + Vector2(0.0, 4.0 * body.px), Vector2(_goal.side * 80.0, -600.0) * sqrt(body.px))
	s.toys.happened.emit(&"poof", Vector2(_goal.mouth_x() + _goal.side * Goal.WIDTH * s.toys.ui * 0.5, s.world.end.y - 40.0 * s.toys.ui), 0.0)
	body.soft.squeeze(-4.0)
	s.feelings.happy = 1.0
	s.say("Football!", 1.2)
	_go(Step.SHOOT)
	_next = t + 0.5
	return false


## Gets behind the ball, facing the goal: hopping round it, dribbling it
## closer from far out, or taking it back out of the goalmouth.
func _line_up() -> bool:
	var body := s.body
	var px := body.px
	var ui := s.toys.ui
	brain.face_hint = "happy"
	_look_at(_ball.position)
	if not body.grounded or t < _next:
		return false
	if _shots >= _max_shots:
		return true
	var side := _goal.side
	var reach := body.rect.size.x * 0.5 + _ball.radius + 6.0 * px
	var to_goal := (_goal.mouth_x() - _ball.position.x) * side  # > 0: the ball's in front of the goal.
	var rolling := _ball.vel.length() > 90.0 or _ball.position.y < body.rect.position.y
	var dx := _ball.position.x - body.feet.x
	if to_goal < NEAR * ui:
		# Too close (or in the net): it picks it up and carries it back out.
		if absf(dx) < reach * 1.2 and _ball.vel.length() < 260.0:
			_ball.carrier = func() -> Vector2: return s.hold_point() + Vector2(0.0, -_ball.radius + 3.0 * s.body.px)
			body.soft.squeeze(2.0)
			_go(Step.CARRY)
		else:
			_hop_toward(_ball.position.x)
			_next = t + randf_range(0.12, 0.25)
		return false
	var behind := _ball.position.x - side * reach
	if rolling:
		_hop_toward(behind)
		_next = t + randf_range(0.15, 0.3)
		return false
	var wall := s.world.position.x if side > 0.0 else s.world.end.x
	var cornered := absf(_ball.position.x - wall) < reach * 1.1
	if (body.feet.x - _ball.position.x) * side > 0.0:
		if cornered:
			# It's stuck against the wall behind: it scoops it back up over its head.
			if absf(dx) < reach * 1.2:
				_ball.kick(Vector2(side * randf_range(220.0, 320.0), -randf_range(650.0, 780.0)) * sqrt(px))
				body.soft.squeeze(3.0)
				_next = t + 0.6
			else:
				_hop_toward(_ball.position.x + side * reach * 0.8)
				_next = t + randf_range(0.12, 0.25)
			return false
		# It's on the wrong side of the ball: over it.
		_leap_to(behind)
		return false
	if absf(body.feet.x - behind) > 14.0 * px:
		_hop_toward(behind)
		_next = t + randf_range(0.12, 0.25)
		return false
	if to_goal > FAR * ui:
		# Dribble it closer.
		_ball.kick(Vector2(side * randf_range(260.0, 380.0), -randf_range(60.0, 140.0)) * sqrt(px))
		body.soft.wobble(-side * 3.0)
		_next = t + 0.45
		return false
	_go(Step.AIM)
	return false


## Carries the ball out to the spot and puts it down in front of it.
func _carry() -> void:
	var body := s.body
	var px := body.px
	brain.face_hint = "happy"
	_look_at(_goal.position)
	if not body.grounded or t < _next:
		return
	var spot := _goal.mouth_x() - _goal.side * (SPOT * s.toys.ui + body.rect.size.x * 0.5)
	if absf(body.feet.x - spot) > 16.0 * px:
		_hop_toward(spot)
		_next = t + randf_range(0.12, 0.25)
		return
	_ball.carrier = Callable()
	_ball.position = Vector2(body.feet.x + _goal.side * (body.rect.size.x * 0.5 + _ball.radius + 3.0 * px), s.world.end.y - _ball.radius - 30.0 * px)
	_ball.vel = Vector2(_goal.side * 20.0, 0.0)
	_next = t + 0.5
	_go(Step.SHOOT)


## A big leap to `x`, high enough to clear the ball.
func _leap_to(x: float) -> void:
	var body := s.body
	var vy := sqrt(2.0 * SlimeBrain.GRAVITY * (_ball.radius * 2.0 + body.rect.size.y * 0.7))
	var flight := 2.0 * vy / SlimeBrain.GRAVITY
	_jump(Vector2(clampf((x - body.feet.x) / flight, -800.0, 800.0), -vy))
	_next = t + flight * 0.6


## Shoots: aims for a spot in the goal, under the bar, and kicks.
func _shoot() -> void:
	var body := s.body
	var ui := s.toys.ui
	var skill := _skill()
	var h := Goal.HEIGHT * ui
	var aim_y := s.world.end.y - randf_range(0.15, 0.85) * h
	aim_y += randf_range(-1.0, 1.0) * lerpf(0.55, 0.15, skill) * h  # Off target, sometimes over the bar.
	var to := Vector2(_goal.mouth_x() + _goal.side * 18.0 * ui, minf(aim_y, s.world.end.y - _ball.radius))
	var vx := _goal.side * randf_range(780.0, 1050.0)
	var time := (to.x - _ball.position.x) / vx
	var vy := (to.y - _ball.position.y - 0.5 * Ball.GRAVITY * time * time) / time
	_ball.vel = Vector2.ZERO
	_ball.kick(Vector2(vx, vy))
	_goal.shooter = "slime"
	_goals = _goal.goals
	_saves = _goal.saves
	_saved_t = -1.0
	_shots += 1
	_yours = false
	body.lean_goal = _goal.side * 0.3
	body.soft.wobble(-_goal.side * 6.0)
	body.soft.squeeze(3.0)
	_go(Step.WATCH)


## Your turn: it stands in goal, and jumps for your shot.
func _keep(since: float) -> void:
	var body := s.body
	var px := body.px
	var side := _goal.side
	var spot := _goal.mouth_x() - side * (body.rect.size.x * 0.5 + 4.0 * px)
	brain.face_hint = "focused"
	_look_at(_ball.position)
	if _ball.held:
		_yours = false
		_goals = _goal.goals
		if body.grounded and t > _next and absf(body.feet.x - spot) > 12.0 * px:
			_hop_toward(spot)
			_next = t + randf_range(0.1, 0.2)
		else:
			body.squash_goal = 0.88 + sin(t * 9.0) * 0.04  # Ready...
		return
	if not _yours:
		_yours = true
		_goal.shooter = "you"
		_step_t = t
		since = 0.0
	# Your shot's on its way.
	var toward := _ball.vel.x * side > 60.0
	if toward:
		_toward = true
	if _goal.goals != _goals:
		_react("conceded")
		return
	if _toward and not toward and _ball.vel.x * side < -60.0 and _ball.position.distance_to(body.rect.get_center()) < body.rect.size.x * 1.2:
		_react("kept")
		return
	if since > 3.5 or (since > 0.6 and _ball.vel.length() < 60.0):
		_react("wide")
		return
	if toward and body.grounded and not _jumped:
		# When will it get here, and how high will it be?
		var skill := _skill()
		var p := _ball.position
		var v := _ball.vel
		var dt := 1.0 / 60.0
		var arrive := -1.0
		for i in 90:
			v.y += Ball.GRAVITY * dt
			p += v * dt
			if (p.x - body.feet.x) * side >= -body.rect.size.x * 0.5:
				arrive = i * dt
				break
		if arrive >= 0.0 and arrive < lerpf(0.3, 0.45, skill):
			_jumped = true
			if randf() < lerpf(0.4, 0.12, skill):
				return  # Wrong-footed: it doesn't get off the ground in time.
			var rise := body.feet.y - p.y - body.rect.size.y * 0.55
			if rise > 10.0 * px:
				_jump(Vector2(-side * 60.0, -sqrt(2.0 * SlimeBrain.GRAVITY * minf(rise, 260.0 * px))))
				body.soft.squeeze(-3.0)


## How the shot went: says so and pulls a face.
func _react(how: String) -> void:
	match how:
		"goal":
			s.say(["GOAL!", "Goooal!", "Back of the net!"].pick_random(), 1.6)
			_face = "wheee"
			s.feelings.happy = 2.0
			s.needs.cheer(3.0)
			s.felt_love.emit(s.head(), 2)
			s.body.soft.squeeze(4.0)
		"saved":
			s.say(["What a save!", "Saved?!", "Great save!"].pick_random(), 1.6)
			_face = "surprised"
			s.feelings.surprise = maxf(s.feelings.surprise, 0.5)
			s.needs.cheer(1.5)
		"miss":
			s.say(["Aww, wide!", "Over the bar!", "So close!"].pick_random(), 1.4)
			_face = "sad"
		"conceded":
			s.say(["Nooo! Good shot!", "You scored!", "Wow, what a shot!"].pick_random(), 1.6)
			_face = "sad"
			s.needs.cheer(2.0)
			_max_shots += 1  # You're playing: it plays on.
		"kept":
			s.say(["Saved it!", "Not today!", "Got it!"].pick_random(), 1.6)
			_face = "happy"
			s.feelings.happy = 1.8
			s.needs.cheer(2.0)
			s.felt_love.emit(s.head(), 1)
			_max_shots += 1
		"wide":
			s.say(["Phew!", "Missed!"].pick_random(), 1.2)
			_face = "happy"
			_max_shots += 1
	_yours = how in ["conceded", "kept", "wide"]
	_go(Step.REACT)


func finish() -> void:
	if is_instance_valid(_goal):
		_goal.guarding = false
	if is_instance_valid(_ball):
		_ball.carrier = Callable()


func _go(step: Step) -> void:
	_step = step
	_step_t = t
