class_name KnittingActivity
extends SlimeActivity
## Knitting: it gets out its needles and a ball of yarn (knitting.gd in
## world/) and knits a scarf, clack clack, row by row, humming. Bat the
## yarn ball away (click it) and it gives chase, pounces on it, and rolls it
## back; now and then it can't resist batting the ball itself. When the
## scarf's done it holds it up, puts it on (round its middle, with any hat)
## and keeps it: every scarf has new colours, and they all go in the Style
## page's Scarves row.

enum Step { SETUP, KNIT, CHASE, BRING, DONE }

const KNIT_TIME := 16.0  # Seconds for a scarf, with no practice (less with).
const CLACKS := 2.4  # Needle strokes a second.
const HOLD := 0.15  # How high it holds the needles, up its body (under its mouth).

var _kit: Knitting
var _step := Step.SETUP
var _step_t := 0.0
var _next := 0.0
var _swipes := 0  # Times it has batted the ball itself.


func _init(slime: Slime) -> void:
	super(slime)
	name = "knitting"
	toy = "knitting"


func weight() -> float:
	if s.toys == null:
		return 0.0
	if s.toys.first("knitting") != null:
		return 1.5
	# A quiet one: likelier when it's a bit tired.
	return 0.5 if s.needs.energy < 60.0 else 0.3


func _begin() -> void:
	_kit = s.toys.first("knitting") as Knitting
	_swipes = 0
	_go(Step.SETUP if _kit == null else Step.KNIT)


func finish() -> void:
	if is_instance_valid(_kit) and _kit.progress < 1.0:
		_kit.carried = false
	super()


func update(delta: float) -> bool:
	var since := t - _step_t
	if _step == Step.SETUP:
		return _setup(since)
	if not is_instance_valid(_kit) or _kit.gone:
		return true
	_kit.touched()
	var body := s.body
	var px := body.px
	# The needles stay in its hands, in front of its tummy.
	_kit.position = Vector2(body.feet.x, body.feet.y - body.rect.size.y * HOLD)
	match _step:
		Step.KNIT:
			return _knit(delta, since)
		Step.CHASE:
			_look_at(_kit.ball_at)
			brain.face_hint = "surprised" if since < 0.5 else "wheee"
			var dx := _kit.ball_at.x - body.feet.x
			if absf(dx) < body.rect.size.x * 0.45 + _kit.ball_radius() and _kit.ball_at.y > body.rect.position.y and body.grounded:
				# Got it! It squashes on it, then carries it back.
				body.squash_goal = 0.7
				body.soft.squeeze(-4.0)
				_kit.carried = true
				s.feelings.happy = 1.0
				s.say(["Got it!", "Gotcha!", "Mine!"].pick_random(), 1.4)
				_go(Step.BRING)
			elif body.grounded and t >= _next and since > 0.35:
				_hop_toward(_kit.ball_at.x + signf(dx) * 6.0 * px)
				_next = t + 0.45
			elif since > 14.0:
				return true  # It got away.
		Step.BRING:
			brain.face_hint = "happy"
			# The ball rides on its head on the way back.
			_kit.ball_at = s.head() + Vector2(0.0, -_kit.ball_radius() * 0.8)
			if since > 0.6:
				_drop_ball()
				_go(Step.KNIT)
		Step.DONE:
			brain.face_hint = "happy"
			body.squash_goal = 1.1 if since < 0.6 else 1.0
			if since > 1.0:
				_kit.visible = false  # It's the scarf it's wearing now.
				_kit.send_away()
				s.knitted(_kit.pattern)
				return true
	return false


## Gets its knitting out: needles in front of it, the ball at its side.
func _setup(since: float) -> bool:
	var body := s.body
	brain.face_hint = "content"
	body.squash_goal = 0.85
	if since < 0.5:
		return false
	_kit = Knitting.new(_new_pattern())
	_kit.position = Vector2(body.feet.x, body.feet.y - body.rect.size.y * HOLD)
	s.toys.add(_kit)
	_drop_ball()
	body.soft.squeeze(-2.0)
	_go(Step.KNIT)
	return false


func _knit(delta: float, since: float) -> bool:
	var body := s.body
	var px := body.px
	brain.face_hint = "sing" if fmod(t, 6.0) < 2.5 else "content"
	body.squash_goal = 0.9 + sin(t * CLACKS * TAU) * 0.015
	_look_at(_kit.position + Vector2(0.0, 18.0 * px))
	_kit.clack = fmod(t * CLACKS, 1.0)
	_kit.progress = minf(_kit.progress + delta / (KNIT_TIME * lerpf(1.0, 0.65, _skill())), 1.0)
	if _kit.progress >= 1.0:
		s.feelings.happy = 2.0
		s.say(["Finished!", "Ta-da!", "All done!"].pick_random(), 1.6)
		body.soft.squeeze(-5.0)
		_go(Step.DONE)
		return false
	# The ball's got away (you batted it): after it!
	if not _kit.carried and absf(_kit.ball_at.x - body.feet.x) > body.rect.size.x * 0.5 + 70.0 * px:
		s.feelings.happy = maxf(s.feelings.happy, 0.6)
		_next = t + 0.3
		_go(Step.CHASE)
		return false
	# It can't resist batting it itself, once or twice.
	if since > 4.0 and _swipes < 2 and _kit.ball_settled() and randf() < delta * 0.06:
		_swipes += 1
		var away := signf(_kit.ball_at.x - body.feet.x)
		_kit.bat(Vector2(away * randf_range(300.0, 420.0), -randf_range(200.0, 300.0)) * px)
		body.soft.squeeze(-2.0)
		s.say(["Boop!", "Hehe", "Oops!"].pick_random(), 1.0)
	return false


## Puts the ball down beside it.
func _drop_ball() -> void:
	var body := s.body
	_kit.carried = false
	var side := _side if body.feet.x + _side * body.rect.size.x < s.world.end.x - 30.0 and body.feet.x + _side * body.rect.size.x > s.world.position.x + 30.0 else -_side
	_kit.ball_at = Vector2(body.feet.x + side * (body.rect.size.x * 0.5 + _kit.ball_radius() + 4.0), body.feet.y - _kit.ball_radius() - 10.0)
	_kit.ball_vel = Vector2(side * 30.0, 0.0)


## A scarf it hasn't knitted before.
func _new_pattern() -> int:
	for i in 50:
		var p := randi_range(0, 99)
		if p not in s.scarves:
			return p
	return randi_range(100, 9999)


func _go(step: Step) -> void:
	_step = step
	_step_t = t
