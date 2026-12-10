class_name BalloonActivity
extends SlimeActivity
## Balloon keepy-uppy: it puffs up and lets out a balloon, then keeps it off
## the floor, shuffling about underneath it and bouncing it back up off its
## head, counting each bat out loud (slime.gd). Click the balloon to help.
## When it touches the floor the rally's over: a short one and it's a bit
## put out, a long one and it's very proud. Then it fetches the balloon and
## starts again. With practice it gets under the balloon more exactly, so the
## rallies get longer.

enum Step { BLOW, RALLY, FETCH }

var _balloon: Balloon
var _step := Step.BLOW
var _step_t := 0.0
var _next := 0.0  # When it may hop next.
var _rallies := 0  # Rallies played this time.
var _max_rallies := 0
var _seen := 0  # The balloon's rallies counted so far.
var _miss := 0.0  # How far off it stands under the balloon this time (pixels).
var _miss_for := -1  # The bat count `_miss` was picked for.
var _mood := ""  # A face for a moment after a rally.
var _mood_until := 0.0


func _init(slime: Slime) -> void:
	super(slime)
	name = "balloon"
	toy = "balloon"
	hyped = true


func weight() -> float:
	if s.toys == null or s.needs.energy < 20.0:
		return 0.0
	if s.toys.first("balloon") != null:
		return 1.6
	return 0.6 if s.needs.energy > 30.0 and s.needs.happiness > 30.0 else 0.0


func _begin() -> void:
	_balloon = s.toys.first("balloon") as Balloon
	_rallies = 0
	_max_rallies = randi_range(2, 3)
	_next = 0.0
	_miss_for = -1
	_mood_until = 0.0
	if _balloon == null:
		_go(Step.BLOW)
	else:
		_seen = _balloon.rallies
		_go(Step.RALLY if _balloon.is_flying() else Step.FETCH)


func update(_delta: float) -> bool:
	var body := s.body
	var px := body.px
	var since := t - _step_t
	if _step == Step.BLOW:
		# Puff... puff... and out pops a balloon.
		brain.face_hint = "puff"
		body.squash_goal = 1.0 + minf(since, 0.9) * 0.18
		brain.look_override = Vector2(0.0, -0.8)
		if since < 0.9:
			return false
		_balloon = Balloon.new()
		_balloon.position = s.top() + Vector2(0.0, -Balloon.RADIUS * s.toys.ui)
		s.toys.add(_balloon)
		_balloon.toss(Vector2(_side * 40.0, -Balloon.BAT * 0.9) * _balloon.ui)
		_seen = _balloon.rallies
		body.soft.squeeze(-4.0)
		s.feelings.happy = 1.0
		_go(Step.RALLY)
		return false
	if not is_instance_valid(_balloon) or _balloon.gone:
		return body.grounded
	_balloon.touched()
	_look_at(_balloon.position)
	if _balloon.rallies != _seen:
		# It touched the floor: that rally's over.
		_seen = _balloon.rallies
		_rallies += 1
		_mood = "sad" if _balloon.last_rally < 3 else "happy"
		_mood_until = t + 1.4
		_next = t + 1.2
		_go(Step.FETCH)
	brain.face_hint = _mood if t < _mood_until else ("focused" if _step == Step.RALLY else "happy")
	if t > 90.0:
		return body.grounded  # That's enough for now.
	match _step:
		Step.RALLY:
			if not _balloon.is_flying():
				_go(Step.FETCH)
				return false
			_follow()
		Step.FETCH:
			if t < _next:
				return false
			if _rallies >= _max_rallies or t > 70.0:
				return body.grounded
			var dx := _balloon.position.x - body.feet.x
			var reach := body.rect.size.x * 0.5 + Balloon.RADIUS * _balloon.ui + 14.0 * px
			if _balloon.is_flying():
				_go(Step.RALLY)
			elif absf(dx) < reach and body.grounded:
				# Up you go!
				_balloon.toss(Vector2(-signf(dx) * 30.0, -Balloon.BAT * 1.05) * _balloon.ui)
				body.soft.squeeze(-3.0)
				body.soft.wobble(signf(dx) * 2.0)
				_go(Step.RALLY)
			elif body.grounded:
				_hop_toward(_balloon.position.x - signf(dx) * reach * 0.6)
				_next = t + randf_range(0.1, 0.25)
	return false


## Keeps under the balloon, and gives it a little jump up when it's coming
## down on its head.
func _follow() -> void:
	var body := s.body
	var px := body.px
	if not body.grounded or t < _next:
		return
	if _miss_for != _balloon.hits:
		# Where it'll stand this time: about right, or now and then quite
		# wrong. Practice makes perfect (and a long rally makes it giddy).
		_miss_for = _balloon.hits
		var skill := _skill()
		var fumble := lerpf(0.16, 0.04, skill) + maxf(0.0, _balloon.hits - 8.0) * 0.01
		if _balloon.hits > 0 and randf() < fumble:
			_miss = (-1.0 if randf() < 0.5 else 1.0) * (body.rect.size.x * 0.5 + Balloon.RADIUS * _balloon.ui + 12.0 * px)
		else:
			_miss = randf_range(-1.0, 1.0) * lerpf(30.0, 5.0, skill) * px
	var top := s.top().y
	var under := _predict(top) + _miss
	var dx := under - body.feet.x
	var above := top - (_balloon.position.y + Balloon.RADIUS * _balloon.ui)
	var over := absf(_balloon.position.x - body.feet.x) < body.rect.size.x * 0.55
	if _balloon.vel.y > 0.0 and above > 0.0 and above < 60.0 * px and over:
		# Here it comes: boing!
		_jump(Vector2(dx * 2.0, -sqrt(2.0 * SlimeBrain.GRAVITY * (above * 0.5 + 18.0 * px))))
		_next = t + 0.3
	elif absf(dx) > 8.0 * px:
		# Shuffle along underneath with little hops.
		_jump(Vector2(clampf(dx * 2.6, -420.0, 420.0) * sqrt(px), -250.0 * sqrt(px)))
		_next = t + 0.04


## Where the balloon will be (x) when it comes down to height `y`.
func _predict(y: float) -> float:
	var p := _balloon.position
	var v := _balloon.vel
	var dt := 1.0 / 30.0
	var k := _balloon.ui
	for i in 120:
		v.y += Balloon.GRAVITY * k * dt
		v *= exp(-Balloon.DRAG * dt)
		p += v * dt
		if v.y > 0.0 and p.y + Balloon.RADIUS * k >= y:
			break
	return clampf(p.x, s.world.position.x, s.world.end.x)


func _go(step: Step) -> void:
	_step = step
	_step_t = t
