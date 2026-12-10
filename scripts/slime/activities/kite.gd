class_name KiteActivity
extends SlimeActivity
## Flies a kite: it pops one out and lets it rise on the breeze, holding the
## string as the gusts tug it about (it leans into them, and a strong one
## drags it along). Grab the kite and pull, and you drag the slime along by
## the string, lifting it off its feet if you pull hard: it holds on tight.
## When it's had enough it lets go, and the kite flutters down.

enum Step { LAUNCH, REACH, FLY }

var _kite: Kite
var _step := Step.LAUNCH
var _dur := 0.0
var _next := 0.0
var _hand_side := 1.0  # Which side of its body holds the string.


func _init(slime: Slime) -> void:
	super(slime)
	name = "kite"
	toy = "kite"


func weight() -> float:
	if s.toys == null or s.needs.energy < 20.0:
		return 0.0
	if s.toys.first("kite") != null:
		return 1.5
	return 0.7 if s.needs.energy > 30.0 else 0.0


func _begin() -> void:
	_kite = s.toys.first("kite") as Kite
	_dur = randf_range(18.0, 28.0) * (1.0 + _skill())  # Longer flights with practice.
	_next = 0.0
	_step = Step.LAUNCH if _kite == null else Step.REACH


func update(delta: float) -> bool:
	var body := s.body
	var px := body.px
	if _step == Step.LAUNCH:
		brain.face_hint = "focused"
		body.squash_goal = 0.8
		if t < 0.6:
			return false
		_kite = Kite.new()
		_kite.position = s.head() + Vector2(0.0, -20.0 * px)
		var feet := body.feet.x
		_kite.wind_dir = 1.0 if s.world.end.x - feet > feet - s.world.position.x else -1.0
		_kite.vel = Vector2(_kite.wind_dir * 150.0, -520.0) * px
		s.toys.add(_kite)
		body.soft.squeeze(-4.0)
		s.feelings.happy = 1.2
		_hold()
		return false
	if not is_instance_valid(_kite) or _kite.gone:
		return true
	_look_at(_kite.position)
	if _step == Step.REACH:
		# Off to pick up the string.
		brain.face_hint = "happy"
		if absf(_kite.position.x - body.feet.x) < _kite.line_length() * 0.6:
			_kite.wind_dir = signf(_kite.position.x - body.feet.x) if _kite.position.x != body.feet.x else _side
			_hold()
		elif body.grounded and t >= _next:
			_hop_toward(_kite.position.x)
			_next = t + randf_range(0.15, 0.3)
		return false
	_kite.touched()
	_hand_side = signf(_kite.position.x - body.feet.x) if absf(_kite.position.x - body.feet.x) > 4.0 else _hand_side
	var pull := _kite.pull
	var v := Vector2(body.soft.com_vel.x, -body.soft.com_vel.y)
	var dv := pull * delta
	if _kite.held and pull != Vector2.ZERO:
		# You're pulling: the string drags it along (damped, so it doesn't
		# bounce on the string like a yo-yo).
		var n := pull.normalized()
		dv -= n * v.dot(n) * 8.0 * delta
		if not body.grounded:
			dv -= v * 1.2 * delta  # Swinging on the string slows down.
		brain.face_hint = "wheee" if pull.length() > 900.0 * px else "focused"
		s.feelings.happy = maxf(s.feelings.happy, 0.3)
		_dur = maxf(_dur, t + 6.0)
	else:
		brain.face_hint = "wheee" if _kite.gustiness() > 0.75 else "happy"
	body.soft.add_velocity(Vector3(dv.x, -dv.y, 0.0))
	body.lean_goal = clampf(pull.x / (500.0 * px), -0.35, 0.35)
	body.squash_goal = 1.0 + clampf(-pull.y / (900.0 * px), 0.0, 0.15)
	if not _kite.held and body.grounded and t >= _next:
		_next = t + randf_range(0.8, 1.6)
		if _kite.position.y > body.feet.y - (120.0 + 90.0 * _skill()) * px:
			# It's coming down: run into the wind to lift it again.
			_hop_toward(body.feet.x - _kite.wind_dir * 90.0 * px)
		elif _kite.gustiness() > 0.8 and randf() < 0.5:
			_hop_toward(body.feet.x + _kite.wind_dir * 60.0 * px)  # Whoa! Tugged along.
	if t > _dur and not _kite.held and body.grounded:
		return true
	return false


func finish() -> void:
	if is_instance_valid(_kite) and _kite.anchor.is_valid():
		_kite.anchor = Callable()  # Lets go of the string.


## Takes hold of the string.
func _hold() -> void:
	_kite.anchor = func() -> Vector2: return s.body.body_point(_hand_side * 0.95, 0.42)
	_kite.touched()
	_step = Step.FLY
