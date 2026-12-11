class_name FishingActivity
extends SlimeActivity
## Fishing: a calm one. It puts a little pond beside itself (pond.gd), takes
## a rod in its jelly arm and casts its float out onto the water. Then it
## waits, very still, eyes on the float. Nibbles bob it; a bite pulls it
## under, and it strikes (or you do, by clicking the float). Too slow and the
## fish gets away. Reeled in, the catch flies out (catch.gd): a fish, which it
## holds up proudly and tells you how big it is (its biggest is a record),
## then throws back; an old boot or a tin can, which it's less pleased about;
## now and then a coin or a gem for you to click. With practice it strikes
## faster and lands bigger fish.

enum Step { SETUP, CAST, WAIT, REEL, SHOW, BACK }

const ROD := 62.0  # The rod's length (pixels at ui 1).
const BITE_TIME := 1.1  # How long a bite lasts before the fish lets go.
const STAND_IN := 14.0  # How far onto the foot of the pond's bank it stands (pixels at ui 1).

var _pond: Pond
var _catch: Catch
var _step := Step.SETUP
var _step_t := 0.0
var _side_to := 1.0  # Which way the pond is from it.
var _casts := 0
var _max_casts := 0
var _bite_at := 0.0  # When the bite comes (seconds since the cast).
var _nibbles: Array[float] = []  # When nibbles come before it (in order).
var _nibbled := 0  # How many of them have come.
var _react := 0.0  # How long it takes to strike this time.
var _wind := 0.0  # 0-1: the rod drawn back over its head (casting).
var _pull := 0.0  # 0-1: the rod bent by a fish.


func _init(slime: Slime) -> void:
	super(slime)
	name = "fishing"
	toy = "fishing"


func weight() -> float:
	if s.toys == null or s.needs.energy < 10.0:
		return 0.0
	if s.toys.first("fishing") != null:
		return 1.4
	return 0.5 if s.needs.happiness > 25.0 else 0.0


func _begin() -> void:
	_pond = s.toys.first("fishing") as Pond
	_catch = null
	_casts = 0
	_max_casts = randi_range(3, 4)
	_wind = 0.0
	_pull = 0.0
	if _pond != null:
		_side_to = signf(_pond.position.x - s.body.feet.x) if _pond.position.x != s.body.feet.x else 1.0
	_go(Step.SETUP)


func update(delta: float) -> bool:
	var body := s.body
	var since := t - _step_t
	if _step == Step.SETUP:
		return _setup(since)
	if not is_instance_valid(_pond) or _pond.gone:
		return true
	_pond.touched()
	_pull = move_toward(_pull, 1.0 if _pond.state == Pond.Float.BITE or _step == Step.REEL else 0.0, delta * 5.0)
	match _step:
		Step.CAST:
			# Rod back over its head... and flick it out.
			brain.face_hint = "focused"
			brain.look_override = Vector2(_side_to, 0.1)
			_wind = minf(since / 0.5, 1.0) if since < 0.5 else maxf(0.0, 1.0 - (since - 0.5) / 0.12)
			body.lean_goal = -_side_to * 0.15 * _wind
			if since >= 0.5 and _pond.state == Pond.Float.NONE:
				var x := _pond.position.x + _side_to * randf_range(-0.1, 0.45) * _pond.half_width()
				_pond.cast(_tip(), x)
				body.lean_goal = _side_to * 0.2
				body.soft.wobble(_side_to * 3.0)
			if since > 0.9:
				_plan_bite()
				_go(Step.WAIT)
		Step.WAIT:
			_wait(since)
		Step.REEL:
			brain.face_hint = "wheee"
			brain.look_override = Vector2(_side_to, 0.2)
			body.lean_goal = -_side_to * 0.25
			body.squash_goal = 0.9 + sin(t * 20.0) * 0.03
			if _pond.is_reeled():
				_land()
		Step.SHOW:
			_show(since)
		Step.BACK:
			brain.face_hint = "happy"
			if since > 1.2:
				if _casts >= _max_casts or t > 75.0:
					return true
				_go(Step.CAST)
	return false


## Brings out the pond, and a rod.
func _setup(since: float) -> bool:
	var body := s.body
	brain.face_hint = "focused"
	body.squash_goal = 0.8
	if since < 0.5:
		return false
	if _pond == null:
		var ui := s.toys.ui
		var hw := (Pond.WIDTH * 0.5 + Pond.GRASS.x + Pond.SHOULDER) * ui  # The whole bank.
		var room_r := s.world.end.x - body.feet.x
		var room_l := body.feet.x - s.world.position.x
		var need := body.rect.size.x * 0.5 + hw * 2.0 + 10.0 * ui
		_side_to = _side if (room_r if _side > 0.0 else room_l) > need else (1.0 if room_r > room_l else -1.0)
		var x := body.feet.x + _side_to * (body.rect.size.x * 0.5 + hw - STAND_IN * ui)
		_pond = Pond.new()
		s.toys.add(_pond)
		_pond.position = Vector2(clampf(x, s.world.position.x + hw + 12.0 * ui, s.world.end.x - hw - 12.0 * ui), s.world.end.y)
		_pond.reeds_side = _side_to
		body.soft.squeeze(-3.0)
		s.toys.happened.emit(&"splash", _pond.water(), 4.0)
	# Stand at the water's edge.
	var edge := _pond.position.x - _side_to * (_pond.bank_half_width() + body.rect.size.x * 0.5 - STAND_IN * s.toys.ui)
	if absf(body.feet.x - edge) > 20.0 * body.px:
		if body.grounded:
			_hop_toward(edge)
		return since > 8.0
	_pond.rod = _rod
	s.arm = _arm
	s.feelings.happy = 0.8
	_go(Step.CAST)
	return false


## When the nibbles and the bite come, and how quick it is this time.
func _plan_bite() -> void:
	var skill := _skill()
	_bite_at = randf_range(2.5, 6.5) * lerpf(1.0, 0.75, skill)
	_nibbles.clear()
	_nibbled = 0
	for i in randi_range(0, 3):
		_nibbles.append(_bite_at - 0.6 * (i + 1) - randf_range(0.0, 0.3))
	_nibbles.sort()
	_react = lerpf(0.75, 0.3, skill) + randf_range(0.0, 0.45)


## Watching the float: nibbles, a bite, the strike.
func _wait(since: float) -> void:
	var body := s.body
	brain.face_hint = "focused" if _pond.state == Pond.Float.BITE else "content"
	_look_at(_pond.bob)
	body.squash_goal = 0.97 + sin(t * 1.6) * 0.015  # Breathing, very still.
	if _pond.spooked:
		_pond.spooked = false
		s.say(["Shh! You'll scare them!", "Shhh..."].pick_random(), 1.4)
		_step_t = t - 0.5
		_plan_bite()
		return
	if _nibbled < _nibbles.size() and since >= _nibbles[_nibbled]:
		_nibbled += 1
		_pond.nibble()
		s.feelings.surprise = maxf(s.feelings.surprise, 0.15)
	if since >= _bite_at and _pond.state != Pond.Float.BITE and since < _bite_at + BITE_TIME:
		_pond.bite()
	if _pond.state != Pond.Float.BITE:
		if since > _bite_at + BITE_TIME + 0.2:
			_plan_bite()
			_step_t = t
		return
	if _pond.struck:
		_strike(true)
	elif since >= _bite_at + _react:
		if _react < BITE_TIME:
			_strike(false)
		else:
			_pond.let_go()
			s.say(["It got away!", "Missed it!", "Too slow!"].pick_random(), 1.4)
			s.feelings.surprise = maxf(s.feelings.surprise, 0.4)
	elif since >= _bite_at + BITE_TIME:
		_pond.let_go()


## Strike! It reels in.
func _strike(by_you: bool) -> void:
	_pond.struck = false
	_pond.reel(-_side_to)
	s.say("You got it!" if by_you else ["Got one!", "A bite!", "Here it comes!"].pick_random(), 1.2)
	s.feelings.surprise = maxf(s.feelings.surprise, 0.5)
	s.body.soft.squeeze(3.0)
	_casts += 1
	_go(Step.REEL)


## Out it comes: the catch flies over to it.
func _land() -> void:
	var body := s.body
	var from := _pond.bob
	_pond.wind_in()
	var luck := _skill()
	if randf() < 0.08:
		# A coin or a gem!
		var g := Treasure.new()
		g.type = Treasure.random_kind()
		g.position = from
		g.vel = Vector2(-_side_to * randf_range(150.0, 260.0), -randf_range(650.0, 800.0)) * sqrt(body.px)
		s.toys.add(g, _pond.set_id)
		s.say("Treasure!", 1.6)
		s.feelings.happy = 2.0
		s.toys.happened.emit(&"splash", from, 4.0)
		_go(Step.BACK)
		return
	_catch = Catch.new()
	_catch.set_what(Catch.random_what(luck), luck)
	_catch.position = from
	s.toys.add(_catch, _pond.set_id)
	var to := Vector2(body.feet.x + _side_to * body.rect.size.x * 0.3, body.rect.position.y)
	var time := 0.55
	_catch.toss(Vector2((to.x - from.x) / time, (to.y - from.y - 0.5 * Catch.GRAVITY * time * time) / time))
	s.toys.happened.emit(&"splash", from, 4.0)
	_go(Step.SHOW)


## It shows you what it caught, then throws a fish back.
func _show(since: float) -> void:
	var body := s.body
	if not is_instance_valid(_catch) or _catch.gone or _catch.held:
		_go(Step.BACK)  # You took it.
		return
	_look_at(_catch.position)
	if since > 0.45 and since < 0.5 and _catch.is_fish():
		_catch.carrier = func() -> Vector2: return s.hold_point() + Vector2(0.0, -_catch.size() * 0.3 * s.toys.ui)
	if since < 0.5:
		brain.face_hint = "surprised"
		return
	if _catch.is_fish():
		brain.face_hint = "wheee" if since < 2.0 else "happy"
		if since < 0.55:
			_brag()
		if since > 2.6:
			_catch.throw_home(_pond)
			s.say(["Bye, little fish!", "Back you go!", "Off you swim!"].pick_random(), 1.3)
			body.soft.squeeze(-3.0)
			_go(Step.BACK)
	else:
		brain.face_hint = "sad" if since < 1.6 else "normal"
		if since < 0.55:
			s.say("An old boot..." if _catch.what == Catch.What.BOOT else "Just a tin can.", 1.6)
			s.feelings.surprise = maxf(s.feelings.surprise, 0.2)
		if since > 1.8:
			_go(Step.BACK)


## Tells you how big it is (a record, if it's its biggest).
func _brag() -> void:
	var what: String = Catch.NAMES[_catch.what]
	if s.skills.record("fish", _catch.cm):
		s.say("A %d cm %s! My biggest!" % [_catch.cm, what], 2.2)
		s.needs.cheer(4.0)
		s.felt_love.emit(s.head(), 3)
	elif _catch.what == Catch.What.GOLDEN:
		s.say("A golden fish! %d cm!" % _catch.cm, 2.0)
		s.felt_love.emit(s.head(), 2)
	else:
		s.say("A %d cm %s!" % [_catch.cm, what], 1.8)
	s.feelings.happy = 1.8
	s.needs.cheer(2.0)


## Its jelly arm, from its side out to the rod's handle.
func _arm() -> Array:
	var body := s.body
	var r := body.rect
	var px := body.px
	var shoulder := Vector2(r.get_center().x + _side_to * r.size.x * 0.3, r.get_center().y + r.size.y * 0.2)
	var hand := _hand()
	var pts := PackedVector2Array()
	var radii := PackedFloat32Array()
	var bend := Vector2(0.0, 6.0 * px)
	for i in 8:
		var u := i / 7.0
		pts.append(shoulder.lerp(hand, u) + bend * sin(u * PI))
		radii.append(lerpf(6.5, 4.0, u) * px)
	return [pts, radii]


## Where it holds the rod.
func _hand() -> Vector2:
	var r := s.body.rect
	return Vector2(r.get_center().x + _side_to * (r.size.x * 0.5 + 10.0 * s.body.px), r.get_center().y + r.size.y * 0.12 - _wind * 14.0 * s.body.px)


## The rod's tip: up and out over the water; back over its head while it
## winds up a cast; bent down by a fish.
func _tip() -> Vector2:
	var ang := lerpf(-0.75, -1.9, _wind) + _pull * 0.35 + sin(t * 1.3) * 0.02
	return _hand() + Vector2(cos(ang) * _side_to, sin(ang)) * ROD * s.toys.ui


func _rod() -> Array:
	return [_hand(), _tip()]


func finish() -> void:
	s.arm = Callable()
	if is_instance_valid(_pond):
		_pond.rod = Callable()
		_pond.wind_in()
	if is_instance_valid(_catch) and _catch.carrier.is_valid():
		_catch.toss(Vector2(_side_to * 120.0, -200.0))


func _go(step: Step) -> void:
	_step = step
	_step_t = t
