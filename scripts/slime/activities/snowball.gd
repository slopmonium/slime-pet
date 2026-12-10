class_name SnowballActivity
extends SlimeActivity
## Snowball fight! It rolls a little pile of snowballs, then picks them up one
## at a time and lobs them at your cursor: dodge! A hit bursts into snow and
## makes it laugh. Grab one and throw it back: it may duck or hop out of the
## way, and when you get it, it throws back all the sooner.

enum Step { ROLL, PICK, AIM, WATCH }

const ROLL_TIME := 0.7  # Seconds to roll one snowball.

var _step := Step.ROLL
var _ball: Snowball  # The one it's rolling, carrying or just threw.
var _pile_x := 0.0  # Where its pile starts.
var _pile_dir := 1.0  # Which way the pile runs.
var _to_roll := 0
var _rolled := 0
var _throws := 0
var _max_throws := 0
var _next := 0.0  # When it may hop (or throw) next.
var _step_t := 0.0
var _set := 0
var _decided := {}  # Your snowballs it has seen coming: instance id -> dodges it.
var _duck_until := 0.0


func _init(slime: Slime) -> void:
	super(slime)
	name = "snowball"
	toy = "snowball"
	hyped = true


func weight() -> float:
	if s.toys == null or s.needs.energy < 20.0:
		return 0.0
	if s.toys.count("snowball") > 0:
		return 1.5
	return 0.6 if s.needs.energy > 30.0 and s.needs.happiness > 30.0 else 0.0


func _begin() -> void:
	_set = _toy_set("snowball")
	var body := s.body
	var half := body.rect.size.x * 0.5
	_pile_dir = signf(body.feet.x - _target().x)
	if _pile_dir == 0.0:
		_pile_dir = _side
	var gap := half + Snowball.RADIUS * s.ui + 6.0 * body.px
	if body.feet.x + _pile_dir * (gap + 90.0 * body.px) > s.world.end.x or body.feet.x + _pile_dir * (gap + 90.0 * body.px) < s.world.position.x:
		_pile_dir = -_pile_dir
	_pile_x = body.feet.x + _pile_dir * gap
	_rolled = 0
	_to_roll = 0 if _resting().size() >= 2 else randi_range(3, 4)
	_throws = 0
	_max_throws = randi_range(5, 8)
	_next = 0.0
	_ball = null
	_decided.clear()
	_duck_until = 0.0
	_go(Step.ROLL if _to_roll > 0 else Step.PICK)


func update(_delta: float) -> bool:
	var body := s.body
	var px := body.px
	var since := t - _step_t
	if _dodge():
		return false
	match _step:
		Step.ROLL:
			# Scoop, pat, roll... a snowball.
			brain.face_hint = "focused"
			body.squash_goal = 0.82
			body.lean_goal = _pile_dir * 0.1 + sin(t * 16.0) * 0.05
			if _ball == null or not is_instance_valid(_ball):
				_start_rolling()
			_look_at(_ball.position)
			var k := clampf(since / ROLL_TIME, 0.0, 1.0)
			_ball.size = lerpf(0.15, 1.0, k)
			_ball.touched()
			if not _ball.carrier.is_valid():
				k = 1.0  # You took it.
			if k >= 1.0:
				_ball.carrier = Callable()
				_ball = null
				_rolled += 1
				if _rolled >= _to_roll:
					_go(Step.PICK)
				else:
					_step_t = t + 0.12
		Step.PICK:
			brain.face_hint = "happy"
			var pile := _resting()
			if pile.is_empty():
				if _throws < _max_throws and _rolled < 7:
					_to_roll = _rolled + 2
					_go(Step.ROLL)
					return false
				return body.grounded and since > 0.6
			var near: Snowball = pile[0]
			for b in pile:
				if absf(b.position.x - body.feet.x) < absf(near.position.x - body.feet.x):
					near = b
			_look_at(near.position)
			var reach := body.rect.size.x * 0.5 + near.reach() + 10.0 * px
			var dx := near.position.x - body.feet.x
			if absf(dx) < reach and body.grounded:
				_ball = near
				_ball.carrier = _on_head
				_ball.touched()
				_next = t + randf_range(0.45, 0.8)
				_go(Step.AIM)
			elif body.grounded and t >= _next:
				_hop_toward(near.position.x - signf(dx) * (reach - 12.0 * px))
				_next = t + randf_range(0.1, 0.25)
		Step.AIM:
			# Leans back... takes aim...
			if not is_instance_valid(_ball) or not _ball.carrier.is_valid():
				_go(Step.PICK)  # You snatched it!
				return false
			var at := _target()
			var dir := signf(at.x - body.feet.x)
			brain.face_hint = "focused"
			body.lean_goal = -dir * 0.2
			body.squash_goal = 0.88
			_look_at(at)
			if t >= _next and body.grounded:
				_throw(at)
				_go(Step.WATCH)
		Step.WATCH:
			if is_instance_valid(_ball):
				_look_at(_ball.position)
				brain.face_hint = "wheee" if _ball.vel.length() > 600.0 * px else "happy"
			else:
				brain.face_hint = "happy"
			if since > 0.8:
				_ball = null
				if _throws >= _max_throws:
					s.feelings.happy = 1.2
					return body.grounded
				_go(Step.PICK)
				_next = t + randf_range(0.1, 0.4)
	return t > 60.0 and body.grounded


func finish() -> void:
	if is_instance_valid(_ball) and _ball.carrier.is_valid():
		_ball.carrier = Callable()
		_ball.vel = Vector2(_side * 40.0, -60.0) * s.body.px


func on_hit() -> void:
	# Got me! Right, your turn...
	if _step == Step.AIM:
		_next = minf(_next, t + 0.25)
	else:
		_next = t + 0.15


func _go(step: Step) -> void:
	_step = step
	_step_t = t


## What it's throwing at: your cursor, or (if it can't see it) a spot up in
## the air out in front.
func _target() -> Vector2:
	if s.world.grow(-2.0).has_point(s.cursor):
		return s.cursor
	var px := s.body.px
	var x := s.body.feet.x - _pile_dir * 380.0 * px
	return Vector2(clampf(x, s.world.position.x + 40.0, s.world.end.x - 40.0), s.world.end.y - 260.0 * px)


## Its snowballs lying on the floor, ready to throw.
func _resting() -> Array[Snowball]:
	var out: Array[Snowball] = []
	for toy_: Toy in s.toys.all("snowball"):
		var b := toy_ as Snowball
		if b.is_resting():
			out.append(b)
	return out


func _start_rolling() -> void:
	var r := Snowball.RADIUS * s.ui
	var slot := _pile_x + _pile_dir * _rolled * (2.0 * r + 3.0 * s.body.px)
	slot = clampf(slot, s.world.position.x + r, s.world.end.x - r)
	_ball = Snowball.new()
	_ball.size = 0.15
	_ball.position = Vector2(slot - _pile_dir * 14.0 * s.body.px, s.world.end.y - r * 0.15)
	_ball.carrier = func() -> Vector2:
		var k := clampf((t - _step_t) / ROLL_TIME, 0.0, 1.0)
		return Vector2(slot - _pile_dir * 14.0 * s.body.px * (1.0 - k), s.world.end.y - r * _ball.size)
	s.toys.add(_ball, _set)


## Where a snowball rides, ready to throw: on its head (or hat).
func _on_head() -> Vector2:
	return s.hold_point() + Vector2(0.0, -Snowball.RADIUS * s.ui + 2.0 * s.body.px)


## Lobs its snowball at `at`, not quite on target.
func _throw(at: Vector2) -> void:
	var px := s.body.px
	var p0 := _ball.position
	var miss := lerpf(1.0, 0.3, _skill())  # Practice makes perfect.
	var aim := at + Vector2(randf_range(-42.0, 42.0), randf_range(-30.0, 30.0)) * px * miss
	var d := aim - p0
	var tt := clampf(d.length() / (650.0 * px), 0.5, 1.2)
	_ball.throw(Vector2(d.x / tt, d.y / tt - 0.5 * Snowball.GRAVITY * tt), "slime")
	s.body.soft.squeeze(-2.0)
	s.body.soft.wobble(signf(d.x) * 3.0)
	_throws += 1


## Your snowballs: sometimes it sees one coming and ducks, or hops out of the
## way. Returns true while it's ducking.
func _dodge() -> bool:
	var body := s.body
	if t < _duck_until:
		brain.face_hint = "focused"
		body.squash_goal = 0.55
		return true
	for toy: Toy in s.toys.all("snowball"):
		var b := toy as Snowball
		if b.thrown_by != "you" or not b.is_flying() or absf(b.vel.x) < 1.0:
			continue
		var id := b.get_instance_id()
		var mid := body.rect.get_center()
		var eta := (mid.x - b.position.x) / b.vel.x
		if eta < 0.0 or eta > 0.35:
			continue
		if not _decided.has(id):
			_decided[id] = randf() < 0.45
		if not _decided[id]:
			continue
		_decided[id] = false  # Once.
		var y := b.position.y + b.vel.y * eta + 0.5 * Snowball.GRAVITY * eta * eta
		if y < mid.y:
			_duck_until = t + 0.45  # Duck!
			return true
		if body.grounded:
			_jump(Vector2(signf(b.vel.x) * 120.0, -440.0) * sqrt(body.px))  # Hop over it!
	return false
