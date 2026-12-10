class_name MagicActivity
extends SlimeActivity
## A magic show. It pulls a top hat out of itself (magic_hat.gd), sets it
## upside down beside it and takes out its wand. Wave, wave... ta-da! Out
## comes a dove that flies away, a bunny that hops about, or a bunch of
## flowers you can give it. Now and then a trick fizzles into smoke, and it
## looks embarrassed and tries again. It bows after each trick. Click the hat
## for an encore.

enum Step { SETUP, GOTO, WAVE, FIZZLE, TADA, BOW }

const TRICKS := ["dove", "bunny", "flowers"]

var _step := Step.SETUP
var _hat: MagicHat
var _tricks := 0  # Tricks still to do.
var _last := ""
var _fizzled := false  # Only once a show.
var _dir := 1.0  # Which side of it the hat is on.
var _next := 0.0
var _step_t := 0.0


func _init(slime: Slime) -> void:
	super(slime)
	name = "magic"
	toy = "magic"


func weight() -> float:
	if s.toys == null or s.needs.energy < 15.0:
		return 0.0
	var hat := s.toys.first("magic") as MagicHat
	if hat != null:
		return 2.0 if hat.encore else 0.4
	return 0.5 if s.needs.happiness > 40.0 else 0.0


func _begin() -> void:
	_hat = s.toys.first("magic") as MagicHat
	_fizzled = false
	_next = 0.0
	if _hat == null:
		_tricks = randi_range(2, 3)
		_go(Step.SETUP)
	else:
		_tricks = 1 if _hat.encore else randi_range(1, 2)
		_hat.encore = false
		_go(Step.GOTO)


func update(_delta: float) -> bool:
	var body := s.body
	var px := body.px
	var since := t - _step_t
	if _step != Step.SETUP and (not is_instance_valid(_hat) or _hat.gone):
		return body.grounded
	match _step:
		Step.SETUP:
			# Rummages about... and out pops a top hat.
			brain.face_hint = "focused"
			body.squash_goal = 0.8 + sin(t * 18.0) * 0.04
			if since > 0.6 and _hat == null:
				_dir = _roomy_side()
				_hat = MagicHat.new()
				_hat.position = s.top()
				_hat.toss(Vector2(_dir * 170.0, -480.0) * sqrt(px))
				s.toys.add(_hat)
				body.soft.squeeze(-3.0)
			if _hat != null:
				_look_at(_hat.position)
				if _hat.has_landed():
					_go(Step.GOTO)
		Step.GOTO:
			_dir = signf(_hat.position.x - body.feet.x)
			if _dir == 0.0:
				_dir = _side
			var stand := _hat.position.x - _dir * (body.rect.size.x * 0.5 + 30.0 * px)
			_look_at(_hat.mouth())
			brain.face_hint = "happy"
			if absf(stand - body.feet.x) < 14.0 * px and body.grounded:
				_hat.wand = _wand
				_go(Step.WAVE)
			elif body.grounded and t >= _next:
				_hop_toward(stand)
				_next = t + randf_range(0.1, 0.25)
			if since > 8.0:
				return body.grounded
		Step.WAVE:
			# Abracadabra...
			brain.face_hint = "focused"
			body.squash_goal = 0.92 + sin(since * 12.0) * 0.04
			body.lean_goal = _dir * 0.06
			_look_at(_hat.mouth())
			_hat.touched()
			if since > 1.4:
				if not _fizzled and randf() < 0.15 * (1.0 - 0.8 * _skill()):  # Fewer flops with practice.
					_fizzled = true
					_hat.poof(false)
					s.feelings.surprise = 0.5
					_go(Step.FIZZLE)
				else:
					_hat.poof(true)
					_conjure()
					_go(Step.TADA)
		Step.FIZZLE:
			# ...cough. Oops.
			brain.face_hint = "sad" if since > 0.5 else ""
			body.squash_goal = 0.86
			body.lean_goal = -_dir * 0.05
			brain.look_override = Vector2(-_dir * 0.4, 0.6)
			if since > 1.6:
				_go(Step.WAVE)  # Ahem. Again!
		Step.TADA:
			# Ta-da!
			brain.face_hint = "happy"
			body.squash_goal = 1.15
			if _n == 0 and since > 0.25:
				_n = 1
				s.feelings.happy = 1.6
				s.needs.cheer(2.0)
				_jump(Vector2(0.0, -320.0 * sqrt(px)))
			if since > 1.1 and body.grounded:
				_go(Step.BOW)
		Step.BOW:
			# Thank you, thank you.
			brain.face_hint = "content"
			body.lean_goal = -_dir * 0.28 if since < 0.8 else 0.0
			body.squash_goal = 0.84 if since < 0.8 else 1.0
			brain.look_override = Vector2(0.0, 0.7)
			if since > 1.2:
				_tricks -= 1
				if _hat.encore:
					_hat.encore = false
					_tricks = maxi(_tricks, 1)
				if _tricks <= 0:
					return true
				_go(Step.WAVE)
	return t > 60.0 and body.grounded


func finish() -> void:
	if is_instance_valid(_hat):
		_hat.wand = Callable()


func _go(step: Step) -> void:
	_step = step
	_step_t = t
	_n = 0


## The side with more room for the hat (and what comes out of it).
func _roomy_side() -> float:
	var x := s.body.feet.x
	return 1.0 if s.world.end.x - x > x - s.world.position.x else -1.0


## Where its wand is: held at its side, waving circles over the hat, or held
## up high for the ta-da. Returns [base, tip].
func _wand() -> Array:
	var px := s.body.px
	var base := s.body.body_point(_dir * 0.92, 0.42)
	var aim := base + Vector2(_dir * 30.0, -12.0) * px
	var since := t - _step_t
	match _step:
		Step.WAVE:
			var m := _hat.mouth()
			aim = m + Vector2(cos(since * 9.0) * 12.0 - _dir * 6.0, -26.0 + sin(since * 9.0) * 6.0) * px
		Step.TADA:
			aim = base + Vector2(_dir * 12.0, -34.0) * px
		Step.FIZZLE:
			aim = base + Vector2(_dir * 26.0, 14.0) * px  # Droops.
	return [base, base + (aim - base).normalized() * MagicHat.WAND * px]


## Out of the hat comes...
func _conjure() -> void:
	var px := s.body.px
	var choices: Array[String] = []
	for option: String in TRICKS:
		if option == _last:
			continue
		if option == "bunny" and s.toys.count("bunny") >= 2:
			continue
		if option == "flowers" and s.toys.count("flowers") >= 2:
			continue
		choices.append(option)
	var trick := "dove"
	if not choices.is_empty():
		trick = choices.pick_random()
	_last = trick
	var at := _hat.mouth() + Vector2(0.0, -6.0 * px)
	var item: Toy
	match trick:
		"dove":
			var dove := Dove.new()
			dove.facing = _dir
			dove.vel = Vector2(_dir * 40.0, -320.0) * px
			item = dove
		"bunny":
			var bunny := Bunny.new()
			bunny.hat = _hat
			bunny.home_in = randf_range(20.0, 30.0)
			bunny.vel = Vector2(_dir * 110.0, -520.0) * sqrt(px)
			item = bunny
		_:
			var flowers := Bouquet.new()
			flowers.vel = Vector2(_dir * 90.0, -460.0) * sqrt(px)
			item = flowers
	item.position = at
	s.toys.add(item, _hat.set_id)
