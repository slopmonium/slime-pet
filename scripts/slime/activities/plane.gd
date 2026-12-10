class_name PlaneActivity
extends SlimeActivity
## Paper planes: it folds one, throws it and watches it glide (a hard throw
## loops the loop), then fetches it and throws it again. Pick the plane up
## and throw it back yourself, and it tries to catch it.

enum Step { FOLD, AIM, WATCH, FETCH }

var _plane: PaperPlane
var _step := Step.FOLD
var _next := 0.0  # When it may hop (or throw) next.
var _dir := 1.0  # Which way it throws.
var _no_catch := 0.0  # No catching its own plane until then.
var _throws := 0
var _max_throws := 3


func _init(slime: Slime) -> void:
	super(slime)
	name = "plane"
	toy = "plane"
	hyped = true


func weight() -> float:
	if s.toys == null or s.needs.energy < 20.0:
		return 0.0
	if s.toys.first("plane") != null:
		return 2.0
	return 0.9 if s.needs.energy > 30.0 and s.needs.happiness > 35.0 else 0.0


func _begin() -> void:
	_plane = s.toys.first("plane") as PaperPlane
	_throws = 0
	_max_throws = randi_range(2, 4)
	_next = 0.0
	_no_catch = 0.0
	if _plane == null:
		_step = Step.FOLD
	elif _plane.is_resting():
		_step = Step.FETCH
	else:
		_step = Step.WATCH


func update(_delta: float) -> bool:
	var body := s.body
	var px := body.px
	if _step == Step.FOLD:
		# Fold, fold... a plane appears on its head.
		brain.face_hint = "focused"
		body.squash_goal = 0.86 + sin(t * 14.0) * 0.04
		brain.look_override = Vector2(0.0, -0.9)
		if _plane == null and t > 0.15:
			_plane = PaperPlane.new()
			_plane.position = s.head()
			s.toys.add(_plane)
			_hold_up()
		if t > 1.0:
			_aim()
		return false
	if not is_instance_valid(_plane) or _plane.gone:
		return true
	match _step:
		Step.AIM:
			# Leans back... and throws!
			brain.face_hint = "focused"
			body.lean_goal = -_dir * 0.22
			body.squash_goal = 0.9
			_look_at(body.head() + Vector2(_dir * 200.0, -60.0) * px)
			if t >= _next:
				_throw()
		Step.WATCH:
			_look_at(_plane.position)
			if _plane.held:
				# You've got it: waiting for the throw.
				brain.face_hint = "focused"
				body.squash_goal = 0.88 + sin(t * 9.0) * 0.05
				_next = t + 0.15
				_no_catch = 0.0
				_max_throws = maxi(_max_throws, _throws + 1)
			elif _plane.carrier.is_valid():
				_step = Step.AIM
			elif _plane.is_resting():
				brain.face_hint = "happy"
				if _throws >= _max_throws:
					return body.grounded and t > _next
				_step = Step.FETCH
				_next = t + 0.4
			else:
				brain.face_hint = "wheee" if _plane.vel.length() > 500.0 * px else "happy"
				if t > _no_catch and body.rect.grow(10.0 * px).has_point(_plane.position):
					_catch()
				elif t > _no_catch and body.grounded and t >= _next:
					_go_for_it()
		Step.FETCH:
			brain.face_hint = "happy"
			_look_at(_plane.position)
			if _plane.held or not _plane.is_resting():
				_step = Step.WATCH
			elif absf(_plane.position.x - body.feet.x) < body.rect.size.x * 0.5 + 8.0 * px and body.grounded:
				_hold_up()
				s.feelings.happy = 1.0
				_aim()
			elif body.grounded and t >= _next:
				_hop_toward(_plane.position.x)
				_next = t + randf_range(0.12, 0.3)
	return t > 60.0 and body.grounded


func finish() -> void:
	if is_instance_valid(_plane) and _plane.carrier.is_valid():
		_plane.launch(Vector2(_dir * 90.0, -40.0) * s.body.px)  # Lets go of it.


## Holds the plane up on its head (or its hat: Slime.hold_point()).
func _hold_up() -> void:
	_plane.carrier = func() -> Array:
		return [s.hold_point() + Vector2(0.0, -5.0 * s.body.px), -0.2 if _step == Step.AIM else 0.0]
	_plane.touched()


func _aim() -> void:
	_step = Step.AIM
	_next = t + 0.5
	var feet := s.body.feet.x
	var room_right := s.world.end.x - feet
	var room_left := feet - s.world.position.x
	_dir = 1.0 if room_right > room_left else -1.0
	if minf(room_left, room_right) > 350.0 * s.ui and randf() < 0.35:
		_dir = -_dir
	_plane.facing = _dir


func _throw() -> void:
	var px := s.body.px
	# Mostly a long glide; now and then a hard one, which loops the loop.
	var hard := randf() < 0.3
	var speed := randf_range(800.0, 920.0) if hard else randf_range(330.0, 460.0)
	_plane.launch(Vector2(_dir * speed, -randf_range(120.0, 220.0) if hard else -randf_range(40.0, 140.0)) * px)
	s.body.lean_goal = _dir * 0.3
	s.body.soft.wobble(_dir * 5.0)
	s.body.soft.squeeze(-3.0)
	s.feelings.happy = 1.2
	_throws += 1
	_no_catch = t + 0.8
	_step = Step.WATCH
	_next = t + 0.5


## Got it!
func _catch() -> void:
	_hold_up()
	s.feelings.happy = 1.5
	s.needs.cheer(2.0)
	s.body.soft.squeeze(3.0)
	s.felt_love.emit(s.head(), 2)
	_max_throws = maxi(_max_throws, _throws + 1)
	_aim()
	_next = t + 0.8


## Gets under the plane: hops toward where it's going, and jumps for it if
## it's coming down within reach overhead.
func _go_for_it() -> void:
	var body := s.body
	var px := body.px
	var ahead := _plane.position.x + clampf(_plane.vel.x * 0.5, -260.0, 260.0) * px
	var dx := ahead - body.feet.x
	var above := body.rect.position.y - _plane.position.y
	var coming := signf(_plane.vel.x) != signf(_plane.position.x - body.feet.x) or absf(_plane.vel.x) < 80.0 * px
	if above > 0.0 and above < 240.0 * px:
		# Where will it be by the time a jump gets up there?
		var rise := sqrt(2.0 * above / SlimeBrain.GRAVITY)
		var meet := _plane.position.x + _plane.vel.x * rise - body.feet.x
		if absf(meet) < body.rect.size.x * 1.2:
			_jump(Vector2(clampf(meet / rise, -500.0, 500.0), -sqrt(2.0 * SlimeBrain.GRAVITY * above) * 1.05))
			_next = t + 0.3
			return
	if coming and absf(dx) > 30.0 * px:
		_hop_toward(ahead)
		_next = t + randf_range(0.1, 0.25)
