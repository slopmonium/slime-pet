class_name ButterfliesActivity
extends SlimeActivity
## Butterflies: it puffs up and lets a few butterflies out of the top of its
## head, then chases them about, hopping after them and leaping for the ones
## overhead (they veer away). When it catches one, it sits very still while
## the butterfly rests on its head. Click one yourself to catch it on your
## cursor (butterfly.gd).

enum Step { RELEASE, CHASE, PERCH }

var _step := Step.RELEASE
var _count := 0  # How many it lets out.
var _out := 0
var _set := 0
var _dur := 0.0  # Seconds of chasing.
var _next := 0.0  # When it may hop next.
var _caught: Butterfly
var _catches := 0
var _step_t := 0.0


func _init(slime: Slime) -> void:
	super(slime)
	name = "butterflies"
	toy = "butterfly"
	hyped = true


func weight() -> float:
	if s.toys == null or s.needs.energy < 20.0:
		return 0.0
	if s.toys.count("butterfly") > 0:
		return 1.3
	return 0.6 if s.needs.happiness > 35.0 and s.needs.energy > 25.0 else 0.0


func _begin() -> void:
	_set = _toy_set("butterfly")
	_count = 0 if s.toys.count("butterfly") > 0 else randi_range(3, 5)
	_out = 0
	_dur = randf_range(12.0, 20.0)
	_next = 0.0
	_caught = null
	_catches = 0
	_go(Step.RELEASE if _count > 0 else Step.CHASE)


func update(_delta: float) -> bool:
	var body := s.body
	var px := body.px
	var since := t - _step_t
	match _step:
		Step.RELEASE:
			# Puffs up... and out they flutter, one after another.
			brain.face_hint = "puff" if since < 0.6 else "happy"
			body.squash_goal = 1.12 if since < 0.6 else 0.9
			brain.look_override = Vector2(0.0, -0.9)
			if since >= 0.6 + _out * 0.22 and _out < _count:
				_let_one_out()
			if _out >= _count and since > 0.6 + _count * 0.22 + 0.6:
				_go(Step.CHASE)
		Step.CHASE:
			var flying := _flying()
			if flying.is_empty():
				return body.grounded and since > 0.5
			var near := flying[0]
			for b in flying:
				if b.position.distance_to(body.head()) < near.position.distance_to(body.head()):
					near = b
			_look_at(near.position)
			brain.face_hint = "happy" if body.grounded else "wheee"
			var deft := _skill()  # Practice makes perfect.
			if body.rect.grow((6.0 + 10.0 * deft) * px).has_point(near.position) and _catches < 2 + int(deft * 3.0):
				_catch(near)
				return false
			if body.grounded and t >= _next:
				var dx := near.position.x - body.feet.x
				var above := body.rect.position.y - near.position.y
				if absf(dx) < body.rect.size.x * 0.7 and above > 0.0 and above < 240.0 * px:
					_jump(Vector2(dx * 2.2, -sqrt(2.0 * SlimeBrain.GRAVITY * (above + 20.0 * px))))  # Leap for it!
					_next = t + 0.5
				else:
					_hop_toward(near.position.x)
					_next = t + randf_range(0.15, 0.45)
			if t > _dur and body.grounded:
				return true
		Step.PERCH:
			# Shh... don't move...
			brain.face_hint = "content"
			body.squash_goal = 1.0 + sin(t * 2.0) * 0.02
			brain.look_override = Vector2(sin(t * 0.8) * 0.15, -1.0)
			if not is_instance_valid(_caught) or _caught.mode != Butterfly.Mode.ON_SLIME:
				_caught = null
				s.feelings.happy = 1.2
				_go(Step.CHASE)
				_next = t + 0.6
	return t > 50.0 and body.grounded


func finish() -> void:
	if is_instance_valid(_caught) and _caught.mode == Butterfly.Mode.ON_SLIME:
		_caught.perch = Callable()  # It flutters off.


func _go(step: Step) -> void:
	_step = step
	_step_t = t


func _flying() -> Array[Butterfly]:
	var out: Array[Butterfly] = []
	for toy_: Toy in s.toys.all("butterfly"):
		var b := toy_ as Butterfly
		if b.is_flying():
			out.append(b)
	return out


func _let_one_out() -> void:
	var px := s.body.px
	var b := Butterfly.new()
	b.position = s.top() + Vector2(0.0, 6.0 * px)
	var dir := Vector2.from_angle(-PI * 0.5 + randf_range(-0.9, 0.9))
	b.vel = dir * Butterfly.SPEED * 1.4 * s.ui
	s.toys.add(b, _set)
	s.body.soft.squeeze(-1.5)
	_out += 1


## Got one! It lands on its head.
func _catch(b: Butterfly) -> void:
	_caught = b
	_catches += 1
	b.land_on(func() -> Vector2: return s.hold_point() + Vector2(0.0, -2.0 * s.body.px), randf_range(2.5, 4.0))
	s.feelings.happy = 1.6
	s.needs.cheer(2.0)
	s.felt_love.emit(s.head(), 1)
	_go(Step.PERCH)
