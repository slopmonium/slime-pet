class_name FetchActivity
extends SlimeActivity
## Fetch: it brings you a stick, right up to your cursor, and waits for you
## to take it and throw it. Then it dashes after it, catches it (in the air,
## if it can) and brings it back. If nobody takes the stick for a while it
## drops it and wanders off.

enum Step { POP, BRING, OFFER, WATCH, CHASE, DROP }

const WAIT := 8.0  # Seconds it waits for you to take the stick.

var _stick: Stick
var _step := Step.POP
var _wait := 0.0
var _next := 0.0  # When it may hop next (seconds since start).


func _init(slime: Slime) -> void:
	super(slime)
	name = "fetch"
	toy = "stick"
	hyped = true


func weight() -> float:
	if s.toys == null or s.needs.energy < 25.0:
		return 0.0
	if s.toys.first("stick") != null:
		return 2.0  # There's a stick lying around.
	return 0.8 if s.needs.energy > 35.0 and s.needs.happiness > 40.0 else 0.0


func _begin() -> void:
	_stick = s.toys.first("stick") as Stick
	_next = 0.0
	_wait = 0.0
	if _stick == null:
		_step = Step.POP
	elif _stick.held:
		_step = Step.WATCH
	else:
		_step = Step.CHASE


func update(delta: float) -> bool:
	var body := s.body
	var px := body.px
	if _step == Step.POP:
		# Out of its head and into its mouth.
		brain.face_hint = "focused"
		body.squash_goal = 0.75
		if t < 0.5:
			return false
		_stick = Stick.new()
		_stick.position = s.head()
		s.toys.add(_stick)
		_carry()
		body.soft.squeeze(-4.0)
		s.feelings.happy = 1.0
		_step = Step.BRING
		return false
	if not is_instance_valid(_stick) or _stick.gone:
		return true  # The stick's gone.
	if _stick.held:
		_step = Step.WATCH
	match _step:
		Step.BRING:
			brain.face_hint = "happy"
			var goal := _cursor_x()
			_look_at(s.cursor if _cursor_here() else _stick.position + Vector2(_side * 100.0, -40.0) * px)
			if absf(goal - body.feet.x) < 40.0 * px and body.grounded:
				_step = Step.OFFER
				_wait = 0.0
			elif body.grounded and t >= _next:
				_hop_toward(goal)
				_next = t + randf_range(0.1, 0.25)
		Step.OFFER:
			# Here you go! Take it, take it!
			brain.face_hint = "happy"
			if _cursor_here():
				_look_at(s.cursor)
			body.squash_goal = 0.92 + sin(t * 11.0) * 0.05
			body.lean_goal = sin(t * 5.5) * 0.06
			_wait += delta
			if absf(_cursor_x() - body.feet.x) > 140.0 * px:
				_step = Step.BRING
			elif _wait > WAIT or s.needs.energy < 15.0:
				_drop()
				_step = Step.DROP
				_next = t + 1.2
		Step.WATCH:
			# You've got it: eyes on the stick, ready to run.
			brain.face_hint = "focused"
			_look_at(_stick.position)
			body.squash_goal = 0.86 + sin(t * 9.0) * 0.05
			body.lean_goal = clampf((_stick.position.x - body.feet.x) / (400.0 * px), -1.0, 1.0) * 0.12
			_next = t + 0.12
			if not _stick.held:
				_step = Step.CHASE
		Step.CHASE:
			brain.face_hint = "happy"
			_look_at(_stick.position)
			if body.rect.grow(10.0 * px).has_point(_stick.position):
				_catch()
			elif body.grounded and t >= _next:
				# Runs to where it'll come down, and jumps for it if it's
				# coming down right overhead.
				var lead := clampf(_stick.vel.x * 0.35, -300.0, 300.0) * px if not _stick.is_resting() else 0.0
				var dx := _stick.position.x + lead - body.feet.x
				var above := body.rect.position.y - _stick.position.y
				if absf(dx) < body.rect.size.x * 0.6 and above > 0.0 and above < 260.0 * px and _stick.vel.y > -200.0:
					_jump(Vector2(dx * 2.0, -sqrt(2.0 * SlimeBrain.GRAVITY * above) * 1.05))
				else:
					_hop_toward(_stick.position.x + lead)
				_next = t + randf_range(0.08, 0.2)
		Step.DROP:
			brain.face_hint = "content"
			return t > _next and body.grounded
	return t > 90.0 and body.grounded


func finish() -> void:
	if is_instance_valid(_stick) and _stick.carrier.is_valid():
		_drop()


## Into its mouth.
func _carry() -> void:
	_stick.carrier = _mouth_pose
	_stick.touched()


func _mouth_pose() -> Array:
	var x := Basis(s.body.soft.rot).x
	return [s.mouth() + Vector2(0.0, 2.0 * s.body.px), atan2(-x.y, x.x)]


func _drop() -> void:
	_stick.carrier = Callable()
	_stick.vel = Vector2(_side * 40.0, -120.0) * s.body.px


## Got it!
func _catch() -> void:
	_carry()
	_n += 1
	s.feelings.happy = 1.4
	s.needs.cheer(2.0)
	s.body.soft.squeeze(3.0)
	s.body.soft.wobble(4.0 * _side)
	s.felt_love.emit(s.head(), 1 if _n % 2 == 1 else 2)
	_step = Step.BRING
	_next = t + 0.35


## Whether your cursor is on the screen (it isn't when it's off on another
## monitor, or a finger has lifted).
func _cursor_here() -> bool:
	return s.world.grow(-2.0).has_point(s.cursor)


## Where it brings the stick: under your cursor (where it is, if it can't
## see your cursor).
func _cursor_x() -> float:
	if not _cursor_here():
		return s.body.feet.x
	var hw := s.body.rect.size.x * 0.5
	return clampf(s.cursor.x, s.world.position.x + hw, s.world.end.x - hw)
