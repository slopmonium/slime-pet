class_name SeesawActivity
extends SlimeActivity
## Seesaw: it brings out a little seesaw (seesaw.gd in world/) and its ball,
## carries the ball on its head to the low end and sets it on the seat, then
## leaps onto the high end: the plank slams down and the ball flies. If a
## block tower is out, it aims at it: it loads the end facing the tower
## (stomping the seesaw over first if it has to) and sends the ball at it,
## and is delighted when blocks come down. With practice its aim gets
## better. Put a ball on the low end yourself and it jumps on to launch it;
## drop the slime onto the high end and it launches by itself.

enum Step { SETUP, FETCH, CARRY, FLIP, CLIMB, WATCH }

var _saw: Seesaw
var _ball: Ball
var _step := Step.SETUP
var _step_t := 0.0
var _next := 0.0
var _rounds := 0
var _max_rounds := 0
var _blocks_before := -1  # Blocks standing in the tower when it launched.
var _launched := false


func _init(slime: Slime) -> void:
	super(slime)
	name = "seesaw"
	toy = "seesaw"
	hyped = true


func weight() -> float:
	if s.toys == null or s.needs.energy < 20.0:
		return 0.0
	if s.toys.first("seesaw") != null:
		return 1.5
	return 0.5 if s.needs.energy > 30.0 and s.needs.happiness > 30.0 else 0.0


func _begin() -> void:
	_saw = s.toys.first("seesaw") as Seesaw
	_ball = s.toys.ball()
	_rounds = 0
	_max_rounds = randi_range(3, 5)
	_next = 0.0
	_launched = false
	_go(Step.SETUP if _saw == null else Step.FETCH)


func update(_delta: float) -> bool:
	var body := s.body
	var since := t - _step_t
	if _step == Step.SETUP:
		return _setup(since)
	if not is_instance_valid(_saw) or _saw.gone:
		return _drop_ball()
	_saw.touched()
	if t > 75.0 and _step != Step.WATCH:
		return _drop_ball()
	if _step != Step.WATCH and (not is_instance_valid(_ball) or _ball.gone):
		_ball = s.toys.spawn_ball(s.head() + Vector2(0.0, 4.0 * body.px), Vector2(0.0, -500.0 * sqrt(body.px)))
		_go(Step.FETCH)
	if is_instance_valid(_ball):
		_ball.touched()
	match _step:
		Step.FETCH:
			brain.face_hint = "happy"
			if not body.grounded or t < _next:
				return false
			if _rounds >= _max_rounds:
				return true
			if _saw.load != null:
				_go(Step.CLIMB)  # Loaded already (you put it there): up it goes.
				return false
			if _ball.held:
				_look_at(_ball.position)
				return false
			var want := _wanted_side()
			if want != 0.0 and want != _saw.down:
				_go(Step.FLIP)
				return false
			_look_at(_ball.position)
			var dx := _ball.position.x - body.feet.x
			var reach := body.rect.size.x * 0.5 + _ball.radius + 10.0 * body.px
			if absf(dx) < reach and _ball.vel.length() < 260.0 and _ball.position.y > body.rect.position.y:
				_ball.carrier = func() -> Vector2: return s.hold_point() + Vector2(0.0, -_ball.radius + 3.0 * s.body.px)
				body.soft.squeeze(2.0)
				_go(Step.CARRY)
			else:
				_hop_toward(_ball.position.x - signf(dx) * reach * 0.5)
				_next = t + randf_range(0.12, 0.25)
		Step.CARRY:
			brain.face_hint = "happy"
			_look_at(_saw.end_at(_saw.down))
			if not body.grounded or t < _next:
				return false
			if not _ball.carrier.is_valid():
				_go(Step.FETCH)  # Dropped it.
				return false
			var spot := _loading_spot()
			if absf(body.feet.x - spot) < 16.0 * body.px:
				if not _saw.seat(_ball, _aim()):
					_go(Step.CLIMB)  # A slimeling's sitting there: fling it first!
					return false
				body.lean_goal = _saw.down * -0.2
				body.soft.squeeze(1.5)
				_go(Step.CLIMB)
				_next = t + 0.5
			else:
				_hop_toward(spot)
				_next = t + randf_range(0.12, 0.25)
		Step.FLIP:
			# The wrong end is down for where it wants to aim: stomp it over.
			brain.face_hint = "focused"
			if not body.grounded or t < _next:
				return false
			if _saw.down == _wanted_side() or since > 6.0:
				_go(Step.FETCH)
				_next = t + 0.3
				return false
			_leap_onto(_saw.high_x())
		Step.CLIMB:
			brain.face_hint = "focused"
			_look_at(_saw.end_at(-_saw.down))
			if not body.grounded or t < _next:
				return false
			if _saw.load == null:
				# Launched (or you took the ball).
				_go(Step.WATCH if _launched else Step.FETCH)
				return false
			if since > 8.0:
				_go(Step.FETCH)
				return false
			body.squash_goal = 0.78
			if since > 0.35:
				_blocks_before = _tower_blocks()
				_launched = false
				_leap_onto(_saw.high_x())
		Step.WATCH:
			if since < 0.1:
				return false
			brain.face_hint = "wheee" if since < 1.2 else "happy"
			if is_instance_valid(_ball):
				_look_at(_ball.position)
			var still := not is_instance_valid(_ball) or (_ball.vel.length() < 80.0 and _ball.position.y > s.world.end.y - _ball.radius * 2.0)
			if since > 4.5 or (since > 1.0 and still):
				_react()
				_rounds += 1
				_go(Step.FETCH)
				_next = t + 0.6
	return false


## Brings out the seesaw beside it (and the ball).
func _setup(since: float) -> bool:
	var body := s.body
	brain.face_hint = "focused"
	body.squash_goal = 0.75
	if since < 0.55:
		return false
	var ui := s.toys.ui
	var hw := Seesaw.LENGTH * 0.5 * ui
	var room_r := s.world.end.x - body.feet.x
	var room_l := body.feet.x - s.world.position.x
	var dir := _side if minf(room_r, room_l) > hw * 2.6 + body.rect.size.x else (1.0 if room_r > room_l else -1.0)
	_saw = Seesaw.new()
	var x := body.feet.x + dir * (body.rect.size.x * 0.5 + hw + 24.0 * ui)
	_saw.position = Vector2(clampf(x, s.world.position.x + hw + 10.0, s.world.end.x - hw - 10.0), s.world.end.y - 30.0 * ui)
	_saw.down = -dir  # The near end down, to load.
	s.toys.add(_saw)
	if not is_instance_valid(_ball) or _ball.gone:
		_ball = s.toys.spawn_ball(s.head() + Vector2(0.0, 4.0 * body.px), Vector2(dir * 80.0, -520.0 * sqrt(body.px)))
	body.soft.squeeze(-4.0)
	s.feelings.happy = 1.0
	s.say("Seesaw!", 1.0)
	_go(Step.FETCH)
	_next = t + 0.6
	return false


## The side of the seesaw it wants the ball to fly to (toward a block tower),
## or 0 for either.
func _wanted_side() -> float:
	var x := _tower_x()
	if is_nan(x) or absf(x - _saw.position.x) < Seesaw.LENGTH * 0.6 * s.toys.ui:
		return 0.0
	return signf(x - _saw.position.x)


## Where it stands to load the low end: just past the end of the plank.
func _loading_spot() -> float:
	var body := s.body
	var x := _saw.position.x + _saw.down * (Seesaw.LENGTH * 0.5 * s.toys.ui + body.rect.size.x * 0.5 - 6.0 * body.px)
	var near := body.rect.size.x * 0.5
	return clampf(x, s.world.position.x + near, s.world.end.x - near)


## Where it aims the ball: at the tower if there is one (well or badly, by
## its practice), else anywhere it goes.
func _aim() -> float:
	var x := _tower_x()
	if is_nan(x):
		return NAN
	var miss := lerpf(110.0, 20.0, _skill()) * s.toys.ui
	# A little past its middle, so the ball comes down into the tower, not
	# short of it.
	return x + signf(x - _saw.position.x) * 25.0 * s.toys.ui + randf_range(-miss, miss)


## A leap that comes down on `x` from well above the seesaw's high end.
func _leap_onto(x: float) -> void:
	var body := s.body
	var from := body.feet.x
	var vy := sqrt(2.0 * SlimeBrain.GRAVITY * ((Seesaw.STAND * 2.0 + 30.0) * s.toys.ui + body.rect.size.y * 0.8))
	var flight := 2.0 * vy / SlimeBrain.GRAVITY * 0.92
	_jump(Vector2(clampf((x - from) / flight, -900.0, 900.0), -vy))
	body.soft.squeeze(-3.0)
	_launched = true
	_next = t + flight * 0.7


## Where the block tower stands (x), or NAN if none is out.
func _tower_x() -> float:
	var tower := s.toys.first("blocks") as BlockTower
	if tower == null or tower.count() == 0:
		return NAN
	var sum := 0.0
	for i in tower.count():
		sum += tower.block_pos(i).x
	return sum / tower.count()


func _tower_blocks() -> int:
	var tower := s.toys.first("blocks") as BlockTower
	return -1 if tower == null else tower.tower().size()


## How did that go?
func _react() -> void:
	var now := _tower_blocks()
	if _blocks_before > 0 and now >= 0 and now < _blocks_before:
		var down := _blocks_before - now
		s.say("Bullseye!" if down >= 3 else "Got one!" if down == 1 else "Got %d!" % down, 1.5)
		s.feelings.happy = 1.8
		s.needs.cheer(3.0)
		s.felt_love.emit(s.head(), 2)
	elif _blocks_before > 0:
		s.say(["So close!", "Missed!", "Hmm..."].pick_random(), 1.2)
	else:
		s.say(["Wheee!", "Look at it go!", "Sproing!"].pick_random(), 1.2)
		s.feelings.happy = 1.2
		s.needs.cheer(1.5)


func _drop_ball() -> bool:
	if is_instance_valid(_ball) and (not is_instance_valid(_saw) or _saw.load != _ball):
		_ball.carrier = Callable()
	return s.body.grounded


func finish() -> void:
	if is_instance_valid(_ball) and (not is_instance_valid(_saw) or _saw.load != _ball):
		_ball.carrier = Callable()


func _go(step: Step) -> void:
	_step = step
	_step_t = t
