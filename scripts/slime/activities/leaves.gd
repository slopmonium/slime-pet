class_name LeavesActivity
extends SlimeActivity
## Leaf pile: autumn leaves flutter down all around it. It flattens out and
## slides along the floor, bulldozing them into one big pile (a pass from
## each side), backs off, takes a run at it and dives in. Crunch! Leaves
## everywhere, and some land on its head. Then it rakes them up again.
## Click the pile or swish your cursor through it to kick them about
## (leaves.gd).

enum Step { SHOWER, GO, RAKE, BACK, CROUCH, FLY, ENJOY }

const SPAN := 560.0  # How wide the shower of leaves falls (pixels at ui 1).
const COUNT := 80  # Leaves in a shower.
const MAX_LEAVES := 160  # No more showers once there are this many.
const RUN_UP := 230.0  # How far back it goes for its dive.
const PULSE := 0.3  # Seconds between pushes while it rakes.
const STRAY := 75.0  # A leaf further than this from the pile wants raking.

var _leaves: Leaves
var _step := Step.SHOWER
var _step_t := 0.0
var _pile_x := 0.0
var _dir := 1.0  # The way it's raking (toward the pile), or diving.
var _goal := 0.0  # Where it's heading.
var _passes := 0
var _dives := 0
var _max_dives := 2
var _next := 0.0
var _flight := 0.0
var _flipped := false


func _init(slime: Slime) -> void:
	super(slime)
	name = "leaves"
	toy = "leaves"  # Clicking the pile is joining in.


func weight() -> float:
	if s.toys == null or s.needs.energy < 30.0:
		return 0.0
	return 0.8


func _begin() -> void:
	var px := s.body.px
	var ui := s.toys.ui
	_dives = 0
	_passes = 0
	_max_dives = randi_range(2, 3)
	_leaves = s.toys.first("leaves") as Leaves
	if _leaves != null and _leaves.leaves.size() >= COUNT * 0.5:
		_pile_x = _leaves.position.x  # There's a heap out already.
		_leaves.touched()
		s.say(["Leaves!", "Crunchy leaves!"].pick_random(), 1.2)
		_plan_rake()
		return
	var margin := SPAN * 0.3 * ui
	_pile_x = clampf(s.body.feet.x + _side * randf_range(110.0, 190.0) * px, s.world.position.x + margin, s.world.end.x - margin)
	if _leaves == null:
		_leaves = Leaves.new()
		s.toys.add(_leaves, _toy_set("leaves"))
	if _leaves.leaves.size() < MAX_LEAVES:
		_leaves.shower(_pile_x, SPAN * ui, COUNT, 300.0 * ui, 1.5)
	s.say(["Ooh, leaves!", "It's autumn!", "Leaves!"].pick_random(), 1.4)
	_go(Step.SHOWER)


func update(delta: float) -> bool:
	if not is_instance_valid(_leaves) or _leaves.gone:
		return true
	_leaves.touched()
	var body := s.body
	var px := body.px
	_step_t += delta
	match _step:
		Step.SHOWER:
			# Watches them come down.
			brain.face_hint = "wheee" if _step_t < 1.5 else "happy"
			_watch_leaves()
			body.squash_goal = 1.0 + 0.05 * sin(t * 5.0)
			if _step_t > 2.0 and (_leaves.falling() < 6 or _step_t > 9.0):
				_plan_rake()
		Step.GO, Step.BACK:
			brain.face_hint = "happy"
			_look_at(Vector2(_pile_x, s.world.end.y))
			if absf(_goal - body.feet.x) < 14.0 * px and body.grounded:
				if _step == Step.GO:
					_go(Step.RAKE)
				else:
					_go(Step.CROUCH)
					s.say(["Here I go!", "Ready...", "One, two..."].pick_random(), 1.0)
			elif body.grounded and t >= _next:
				_move_to(_goal)
			if _step_t > 6.0:
				_go(Step.RAKE if _step == Step.GO else Step.CROUCH)
		Step.RAKE:
			_rake()
		Step.CROUCH:
			brain.face_hint = "focused"
			_look_at(Vector2(_pile_x, s.world.end.y - 20.0 * px))
			body.squash_goal = 0.68
			body.squash_rate = 14.0
			body.lean_goal = _dir * 0.15
			yaw = _dir * 0.3
			if _step_t > 0.6 and body.grounded:
				_dive()
		Step.FLY:
			brain.face_hint = "wheee"
			body.squash_goal = 1.12
			if not _flipped and _step_t > 0.12:
				_flipped = true  # A somersault on the way, now and then.
				if randf() < 0.25 + 0.4 * _skill():
					body.flip(_dir)
			if _step_t > _flight * 0.5 and body.grounded:
				_landed()
			elif _step_t > _flight + 2.0:
				_go(Step.ENJOY)
		Step.ENJOY:
			brain.face_hint = "happy" if _step_t < 1.4 else "content"
			_watch_leaves()
			body.squash_goal = 0.85 + 0.05 * sin(t * 4.0)
			if _step_t > 2.8 and body.grounded:
				_dives += 1
				if _dives >= _max_dives:
					s.needs.cheer(2.0)
					return true
				s.say(["Again!", "One more time!", "Rake 'em up!"].pick_random(), 1.2)
				_passes = 0
				_plan_rake()
	return false


## Picks the side with the most stray leaves, and heads past the furthest
## of them to rake them in; or, when the pile's tidy, goes back for a dive.
func _plan_rake() -> void:
	var ui := s.toys.ui
	var left := _leaves.stray(_pile_x, -1.0, STRAY * ui)
	var right := _leaves.stray(_pile_x, 1.0, STRAY * ui)
	if _passes >= 3 or maxi(left, right) < 6:
		_plan_dive()
		return
	var side := -1.0 if left > right else 1.0
	if left == right:
		side = signf(s.body.feet.x - _pile_x) if s.body.feet.x != _pile_x else _side
	_dir = -side
	var hw := s.body.rect.size.x * 0.5
	_goal = _clamp_x(_leaves.furthest(_pile_x, side) + side * (hw + 12.0 * s.body.px))
	_go(Step.GO)
	if _passes == 0 and randf() < 0.5:
		s.say(["Rake, rake, rake!", "Into a pile!", "Gather 'round!"].pick_random(), 1.2)


## Goes back from the pile (on the roomier side) for a run at it.
func _plan_dive() -> void:
	var px := s.body.px
	var room_left := _pile_x - s.world.position.x
	var room_right := s.world.end.x - _pile_x
	var side := signf(s.body.feet.x - _pile_x)
	if side == 0.0 or (side < 0.0 and room_left < RUN_UP * px + 60.0 * px) or (side > 0.0 and room_right < RUN_UP * px + 60.0 * px):
		side = -1.0 if room_left > room_right else 1.0
	_dir = -side
	_goal = _clamp_x(_pile_x + side * RUN_UP * px)
	_go(Step.BACK)


## Slides along the floor toward the pile, flat as a rake, pushing the
## leaves in front of it.
func _rake() -> void:
	var body := s.body
	var px := body.px
	brain.face_hint = "focused"
	body.squash_goal = 0.62 + 0.05 * sin(t * TAU * 2.5)
	body.squash_rate = 10.0
	body.lean_goal = _dir * 0.18
	yaw = _dir * 0.4
	brain.look_override = Vector2(_dir, 0.5)
	var front := body.feet.x + _dir * body.rect.size.x * 0.5
	if (front - _pile_x) * _dir >= 0.0 or _step_t > 9.0:
		body.soft.add_velocity(Vector3(-body.soft.com_vel.x * 0.6, 0.0, 0.0))  # Whoa.
		_passes += 1
		_plan_rake()
		return
	if body.grounded and t >= _next:
		_next = t + PULSE * lerpf(1.0, 0.8, _skill())
		body.soft.add_velocity(Vector3(_dir * 300.0 * sqrt(px), 0.0, 0.0))
	var edge := body.rect.size.x * 0.5 + 6.0 * px
	if (_dir > 0.0 and body.feet.x > s.world.end.x - edge) or (_dir < 0.0 and body.feet.x < s.world.position.x + edge):
		_passes += 1
		_plan_rake()  # The wall: done this way.


## Takes a flying leap into the pile.
func _dive() -> void:
	var body := s.body
	var px := body.px
	var top := (250.0 + 70.0 * _skill()) * px + _leaves.peak_near(_pile_x, 40.0 * px)
	var vy := sqrt(2.0 * SlimeBrain.GRAVITY * top)
	_flight = 2.0 * vy / SlimeBrain.GRAVITY
	var land := _pile_x + randf_range(-10.0, 10.0) * px * (1.0 - _skill())
	_jump(Vector2(clampf((land - body.feet.x) / _flight, -900.0, 900.0), -vy))
	s.say(["Wheee!", "Cannonball!", "Here I come!"].pick_random(), 1.0)
	_flipped = false
	_go(Step.FLY)


## Landed in it (the toybox told the leaves already: they're flying).
func _landed() -> void:
	var n := _leaves.last_burst
	s.feelings.happy = 2.0
	s.needs.cheer(2.0)
	if n >= 10 and s.skills.record("leaves", n):
		s.say("CRUNCH! %d leaves! My best yet!" % n, 2.0)
	elif n >= 10:
		s.say(["CRUNCH!", "Crunch!", "Hee hee!", "%d leaves flew!" % n].pick_random(), 1.4)
	else:
		s.say(["Oops, missed!", "Not much of a pile..."].pick_random(), 1.4)
	_go(Step.ENJOY)


## Moves along the floor toward `x`: hops, or a leap for a long way.
func _move_to(x: float) -> void:
	var body := s.body
	var px := body.px
	var dx := x - body.feet.x
	if absf(dx) > 220.0 * px:
		var vy := sqrt(2.0 * SlimeBrain.GRAVITY * (body.rect.size.y * 0.8 + _leaves.peak_near((x + body.feet.x) * 0.5, absf(dx) * 0.5)))
		var flight := 2.0 * vy / SlimeBrain.GRAVITY
		_jump(Vector2(clampf(dx / flight, -900.0, 900.0), -vy))
		_next = t + flight * 0.6
		return
	_hop_toward(x)
	_next = t + randf_range(0.12, 0.25)


## Follows the leaf nearest its eyes that's still in the air.
func _watch_leaves() -> void:
	var eyes := s.body.eyes()
	var best := Vector2.INF
	for l in _leaves.leaves:
		if l.state == Leaves.State.AIR and not l.waiting and l.p.distance_squared_to(eyes) < best.distance_squared_to(eyes):
			best = l.p
	if best != Vector2.INF:
		_look_at(best)


func _clamp_x(x: float) -> float:
	var hw := s.body.rect.size.x * 0.5 + 8.0 * s.body.px
	return clampf(x, s.world.position.x + hw, s.world.end.x - hw)


func _go(step: Step) -> void:
	_step = step
	_step_t = 0.0
	_next = t
