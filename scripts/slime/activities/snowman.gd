class_name SnowmanActivity
extends SlimeActivity
## Snowman: snow starts to fall round a spot beside it, and it builds a
## snowman there (snowman.gd in world/). It pats a little snowball together,
## pushes it along the ground (it grows as it rolls) to the spot: the
## bottom, then a middle and a head, each one tossed up onto the others.
## Then the coal eyes, a carrot nose, a smile, buttons and twig arms, and,
## if it's knitted any, a scarf like its newest. "Hello, snowman!"
##
## The snowman stands a while, then melts; it comes back for that and
## sulks, watching it go.

enum Step { SETUP, FETCH, PAT, PUSH, TOSS, DECORATE, ADMIRE, SULK }

const ROLL := [170.0, 120.0, 85.0]  # How far each ball is rolled (pixels at ui 1).
const MELT_WAIT := 15.0  # The longest it stands there sulking.

var _man: Snowman
var _step := Step.SETUP
var _step_t := 0.0
var _next := 0.0
var _dir := 1.0  # Which way it pushes (toward the snowman).
var _from := 0.0  # Where the ball it's rolling started.
var _goal := 0.0  # Where it's rolling the ball to.


func _init(slime: Slime) -> void:
	super(slime)
	name = "snowman"
	toy = "snowman"
	hyped = false


func weight() -> float:
	if s.toys == null or s.needs.energy < 15.0:
		return 0.0
	var man := s.toys.first("snowman") as Snowman
	if man != null:
		return 2.0 if man.melting or not man.built() else 0.0
	return 0.35 if s.needs.happiness > 20.0 else 0.0


func _begin() -> void:
	_man = s.toys.first("snowman") as Snowman
	if _man == null:
		_go(Step.SETUP)
	elif _man.melting:
		_go(Step.SULK)
		s.say(["Oh no...", "Nooo!", "It's melting!"].pick_random(), 1.6)
	else:
		# Carry on where it got to (a ball it was rolling is dropped).
		if not _man.balls.is_empty() and not _man.balls.back()[2]:
			_man.balls.pop_back()
			_man.spin.resize(_man.balls.size())
		_go(Step.FETCH if _man.stacked() < 3 else Step.DECORATE)


func update(delta: float) -> bool:
	var since := t - _step_t
	if _step == Step.SETUP:
		return _setup(since)
	if not is_instance_valid(_man) or _man.gone:
		return true
	var body := s.body
	var ui := s.toys.ui
	var half := body.rect.size.x * 0.5
	match _step:
		Step.FETCH:
			# Off to where the next ball starts, behind it from the snowman.
			var i := _man.stacked()
			var margin := half * 2.0 + 10.0
			_from = _man.position.x - _dir * (Snowman.SIZES[0] * ui + Snowman.SIZES[i] * ui + 8.0 * ui + ROLL[i] * ui)
			_from = clampf(_from, s.world.position.x + margin, s.world.end.x - margin)
			var stand := _from - _dir * (half + Snowman.SMALL * ui)
			_look_at(Vector2(_from, body.feet.y))
			brain.face_hint = "happy"
			if absf(stand - body.feet.x) < 14.0 * body.px and body.grounded:
				_man.new_ball(Vector2(_from, s.world.end.y - Snowman.SMALL * ui))
				_go(Step.PAT)
			elif body.grounded and t >= _next:
				_hop_toward(stand)
				_next = t + 0.35
			elif since > 12.0:
				return true
		Step.PAT:
			# It pats the snowball together.
			brain.face_hint = "focused" if since < 0.4 else "happy"
			body.squash_goal = 0.82 + 0.1 * absf(sin(since * 12.0))
			_look_at(_man.balls.back()[0])
			if since > 0.9:
				var i := _man.balls.size() - 1
				_goal = _man.position.x if i == 0 else _man.position.x - _dir * (Snowman.SIZES[0] * ui + Snowman.SIZES[i] * ui + 6.0 * ui)
				_go(Step.PUSH)
		Step.PUSH:
			_push(delta, since)
		Step.TOSS:
			brain.face_hint = "wheee" if since < 0.6 else "happy"
			if since < 0.05:
				body.squash_goal = 0.7
			elif not _man.tossing() and since > 0.8:
				_go(Step.FETCH if _man.stacked() < 3 else Step.DECORATE)
		Step.DECORATE:
			brain.face_hint = "focused" if fmod(since, 0.7) < 0.3 else "happy"
			_look_at(_man.stack_spot(2))
			var near := _man.position.x - _dir * (Snowman.SIZES[0] * ui + half + 4.0 * ui)
			if absf(near - body.feet.x) > 30.0 * body.px:
				if body.grounded and t >= _next:
					_hop_toward(near)
					_next = t + 0.35
			elif body.grounded and t >= _next:
				# A little hop up to reach, and on goes the next thing.
				_jump(Vector2(0.0, -260.0 * sqrt(body.px)))
				_man.add_decor()
				_next = t + 0.65
				if _man.decor_done():
					s.feelings.happy = 2.0
					s.say(["Hello, snowman!", "Ta-da!", "He's perfect!", "Brrr! Lovely!"].pick_random(), 2.0)
					_go(Step.ADMIRE)
		Step.ADMIRE:
			brain.face_hint = "happy"
			_look_at(_man.stack_spot(2))
			body.squash_goal = 0.95 + sin(since * 6.0) * 0.04
			if since > 2.6:
				return true
		Step.SULK:
			brain.face_hint = "sad"
			_look_at(_man.position + Vector2(0.0, -20.0 * ui))
			body.squash_goal = 0.85 + sin(since * 1.5) * 0.02
			s.feelings.happy = 0.0
			if _man.melt >= 1.0 or _man.gone:
				if since > 1.0:
					s.say(["Bye, snowman...", "*sniff*", "Next winter..."].pick_random(), 1.8)
				return true
			if since > MELT_WAIT:
				return true
	return false


## Picks the spot, beside it where there's room, and starts the snow.
func _setup(since: float) -> bool:
	var body := s.body
	brain.face_hint = "surprised" if since < 0.5 else "happy"
	if since < 0.7:
		return false
	var ui := s.toys.ui
	# The snowman goes a way off on the side with more room; the balls are
	# rolled to it from its side, so it pushes toward it (`_dir`).
	var left := body.feet.x - s.world.position.x
	var right := s.world.end.x - body.feet.x
	_dir = 1.0 if right > left else -1.0
	var x := body.feet.x + _dir * minf(maxf(left, right) - Snowman.PATCH * ui, 190.0 * ui)
	_man = Snowman.new()
	_man.position = Vector2(x, s.world.end.y)
	if not s.scarves.is_empty():
		var sc := Scarf.new(s.scarves.back())
		_man.scarf_colors = [sc.main_color, sc.stripe_color]
	s.toys.add(_man)
	s.feelings.happy = 1.0
	s.say(["Snow!", "It's snowing!", "Let's make a snowman!"].pick_random(), 1.6)
	_go(Step.FETCH)
	return false


## Pushes the ball along: a nudge forward each hop; the ball keeps just
## ahead of it, growing as it goes.
func _push(_delta: float, since: float) -> void:
	var body := s.body
	var ui := s.toys.ui
	var half := body.rect.size.x * 0.5
	var i := _man.balls.size() - 1
	var b: Array = _man.balls[i]
	var front := body.feet.x + _dir * half
	var x: float = b[0].x
	var r: float = b[1]
	# The ball is pushed by its front.
	if (front - (x - _dir * r)) * _dir > 0.0:
		x = front + _dir * r
	if (x - _goal) * _dir > 0.0:
		x = _goal
	var f := clampf(absf(x - _from) / maxf(absf(_goal - _from), 1.0), 0.0, 1.0)
	r = lerpf(Snowman.SMALL, Snowman.SIZES[i], f) * ui
	_man.roll(x, r)
	brain.face_hint = "focused" if fmod(since, 2.0) < 1.2 else "happy"
	body.squash_goal = 0.85
	_look_at(b[0])
	if absf(x - _goal) < 2.0:
		if i == 0:
			_man.stack(false)
			_go(Step.FETCH)
		else:
			_man.stack(true)
			_jump(Vector2(0.0, -380.0 * sqrt(body.px)))
			_go(Step.TOSS)
		return
	if body.grounded and t >= _next:
		# Small shoves: it leans in and hops a little way on.
		_jump(Vector2(_dir * 240.0 * sqrt(body.px), -200.0 * sqrt(body.px)))
		_next = t + 0.32
	elif since > 20.0:
		_goal = x  # Good enough.


func _go(step: Step) -> void:
	_step = step
	_step_t = t
	_next = t + 0.2
