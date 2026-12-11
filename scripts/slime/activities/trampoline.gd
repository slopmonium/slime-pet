class_name TrampolineActivity
extends SlimeActivity
## Trampoline: it pops out a little trampoline (trampoline.gd in world/),
## hops on and bounces, higher and higher, pumping each time it lands
## (Slime.boinged() asks on_boing() how high). High up it does tricks: a
## somersault, a twirl, a star jump. A wobbly landing off the middle sends it
## sideways, and it has to hop back on. With practice it bounces higher and
## lands its tricks more cleanly. When it's had enough it lets the bounce
## die away and hops off. Throw it onto the trampoline yourself and it boings
## by itself, then joins in.

enum Step { SETUP, GO, BOUNCE, OFF }
enum Trick { NONE, FLIP, TWIRL, STAR }

const PUMP := 170.0  # How much higher (pixels/second) each bounce goes.
const START := 620.0  # Its first bounce (pixels/second, at size 1).
const TRICK_SPEED := 1050.0  # Fast enough off the mat for a trick.

var _tramp: Trampoline
var _step := Step.SETUP
var _step_t := 0.0
var _next := 0.0
var _speed := 0.0  # The last bounce's take-off speed (at size 1).
var _bounces := 0
var _max_bounces := 0
var _trick := Trick.NONE
var _trick_t := 0.0
var _tricks := 0
var _wobbly := false  # Its last trick went wrong: it lands off-centre.
var _drift := 0.0  # Sideways speed on take-off (pixels/second, at size 1).
var _boing_t := -1.0  # When it last bounced off the mat.


func _init(slime: Slime) -> void:
	super(slime)
	name = "trampoline"
	toy = "trampoline"
	hyped = true


func weight() -> float:
	if s.toys == null or s.needs.energy < 22.0:
		return 0.0
	if s.toys.first("trampoline") != null:
		return 1.5
	return 0.55 if s.needs.energy > 35.0 and s.needs.happiness > 35.0 else 0.0


func _begin() -> void:
	_tramp = s.toys.first("trampoline") as Trampoline
	_bounces = 0
	_tricks = 0
	_max_bounces = randi_range(9, 15)
	_trick = Trick.NONE
	_speed = 0.0
	_next = 0.0
	_go(Step.SETUP if _tramp == null else Step.GO)
	if _tramp != null and _tramp.is_over(s.body.feet.x) and not s.body.grounded:
		_go(Step.BOUNCE)  # Thrown on: it's bouncing already.


func update(delta: float) -> bool:
	var body := s.body
	var px := body.px
	var since := t - _step_t
	if _step == Step.SETUP:
		brain.face_hint = "focused"
		body.squash_goal = 0.75
		if since < 0.55:
			return false
		_tramp = Trampoline.new()
		var hw := Trampoline.WIDTH * 0.5 * s.toys.ui
		var room_r := s.world.end.x - body.feet.x
		var room_l := body.feet.x - s.world.position.x
		var dir := _side if minf(room_r, room_l) > hw * 2.5 + body.rect.size.x else (1.0 if room_r > room_l else -1.0)
		var x := body.feet.x + dir * (body.rect.size.x * 0.5 + hw + 20.0 * s.toys.ui)
		_tramp.position = Vector2(clampf(x, s.world.position.x + hw + 10.0, s.world.end.x - hw - 10.0), s.world.end.y - 40.0 * s.toys.ui)
		s.toys.add(_tramp)
		body.soft.squeeze(-4.0)
		s.feelings.happy = 1.0
		_go(Step.GO)
		_next = t + 0.5
		return false
	if not is_instance_valid(_tramp) or _tramp.gone:
		yaw = 0.0
		return body.grounded
	_tramp.touched()
	match _step:
		Step.GO:
			brain.face_hint = "happy"
			_look_at(_tramp.position)
			if t > 30.0:
				return body.grounded
			if _tramp.held:
				_next = t + 0.3  # It waits for you to put it down.
				return false
			if not body.grounded or t < _next:
				return false
			if _tramp.is_over(body.feet.x, _tramp.half_width() * 0.45):
				# On! Here we go.
				_jump(Vector2((_tramp.position.x - body.feet.x) * 2.0, -START * sqrt(px)))
				_speed = START
				_go(Step.BOUNCE)
			else:
				_hop_toward(_tramp.position.x)
				_next = t + randf_range(0.15, 0.3)
		Step.BOUNCE:
			_bouncing(delta)
			if body.grounded and since > 0.4 and t - _boing_t > 0.15 and t > _next:
				# Off the mat (a wobbly landing): back on it.
				_trick = Trick.NONE
				yaw = 0.0
				if _bounces >= _max_bounces or t > 30.0:
					_go(Step.OFF)
				else:
					s.say(["Whoa!", "Oops!", "Wobbly!"].pick_random(), 1.0)
					_go(Step.GO)
					_next = t + 0.4
		Step.OFF:
			brain.face_hint = "happy"
			yaw = 0.0
			if since > 0.6 and body.grounded:
				s.needs.cheer(3.0)
				return true
	return false


## In the air: tricks at the top, and a face that goes with it.
func _bouncing(delta: float) -> void:
	var body := s.body
	brain.face_hint = "wheee" if body.soft.com_vel.y > 0.0 else "happy"  # (The jelly's y is up.)
	if _trick == Trick.NONE:
		body.lean_goal = clampf(_drift * 0.0006, -0.2, 0.2)
		return
	_trick_t += delta
	match _trick:
		Trick.FLIP:
			brain.face_hint = "wheee"
			body.squash_goal = 0.8  # Tucked in.
		Trick.TWIRL:
			yaw = ease(clampf(_trick_t / 0.6, 0.0, 1.0), -1.8) * TAU
			if _trick_t > 0.6:
				yaw = 0.0
				_trick = Trick.NONE
		Trick.STAR:
			brain.face_hint = "wheee"
			body.squash_goal = 1.0 + 0.3 * sin(minf(_trick_t / 0.5, 1.0) * PI)
			body.puff_goal = 1.0 + 0.12 * sin(minf(_trick_t / 0.5, 1.0) * PI)
			if _trick_t > 0.5:
				_trick = Trick.NONE


## It landed on the mat, falling at `impact` (pixels/second at size 1): how
## it bounces back up (screen pixels/second, y down; ZERO: it doesn't).
func on_boing(impact: float) -> Vector2:
	var body := s.body
	var k := sqrt(body.px)
	yaw = 0.0
	_boing_t = t
	if _step == Step.GO:
		_go(Step.BOUNCE)
	if _step != Step.BOUNCE:
		return Vector2(0.0, -minf(impact * 0.5, 500.0) * k) if impact > 400.0 else Vector2.ZERO
	_bounces += 1
	var skill := _skill()
	var landed_trick := _trick
	_trick = Trick.NONE
	if _bounces >= _max_bounces or t > 30.0:
		# That's enough: it lets the bounce die away, then hops off.
		_speed = maxf(_speed - 380.0, 0.0)
		if _speed < 420.0:
			_hop_off()
			return Vector2(_drift * k, -380.0 * k)
		return Vector2(_drift * k, -_speed * k)
	var top := lerpf(1250.0, 1550.0, skill)
	_speed = minf(maxf(_speed, impact * 0.85) + PUMP, top)
	# Steer back toward the middle of the mat, unless the last trick went
	# wrong: then it shoots off sideways.
	var off := _tramp.position.x - body.feet.x
	_drift = clampf(off * 2.2, -260.0, 260.0)
	if _wobbly:
		_wobbly = false
		_drift = (-1.0 if randf() < 0.5 else 1.0) * randf_range(260.0, 360.0)
		_speed *= 0.7
		s.feelings.surprise = maxf(s.feelings.surprise, 0.5)
	elif landed_trick != Trick.NONE:
		_tricks += 1
		s.feelings.happy = 1.6
		s.needs.cheer(1.0)
		if _tricks % 2 == 0:
			s.felt_love.emit(s.head(), 1)
	# A trick on the way up, if it's high enough.
	if _speed >= TRICK_SPEED and randf() < lerpf(0.45, 0.8, skill):
		_trick = [Trick.FLIP, Trick.FLIP, Trick.TWIRL, Trick.STAR].pick_random()
		_trick_t = 0.0
		_wobbly = randf() < lerpf(0.3, 0.06, skill)
		if _trick == Trick.FLIP:
			body.flip(signf(_drift) if _drift != 0.0 else _side)
		elif _trick == Trick.TWIRL:
			s.twirled.emit(s.head())
	elif _bounces == 1:
		s.say("Boing!", 0.9)
	elif _speed >= top and randf() < 0.3:
		s.say(["Wheee!", "So high!", "Boing boing!"].pick_random(), 1.0)
	return Vector2(_drift * k, -_speed * k)


## It hops off the trampoline, to the side with more room.
func _hop_off() -> void:
	var dir := -1.0 if s.body.feet.x < _tramp.position.x else 1.0
	if absf(s.body.feet.x - _tramp.position.x) < 4.0:
		dir = 1.0 if _tramp.position.x < s.world.get_center().x else -1.0
	_drift = dir * 360.0
	_go(Step.OFF)


func finish() -> void:
	yaw = 0.0


func _go(step: Step) -> void:
	_step = step
	_step_t = t
