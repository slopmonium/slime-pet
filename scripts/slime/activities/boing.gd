class_name BoingActivity
extends SlimeActivity
## Bounces in place, higher each time.

var _count := 0
var _crouching := true
var _next := 0.0  # When to jump next (seconds since start).


func _init(slime: Slime) -> void:
	super(slime)
	name = "boing"
	hyped = true


func weight() -> float:
	return 2.0 if s.needs.energy > 40.0 else 0.0


func _begin() -> void:
	_crouching = true
	_count = randi_range(3, 4)
	_next = 0.1


func update(_delta: float) -> bool:
	brain.face_hint = "happy"
	if _crouching:
		s.body.squash_goal = 0.74
		if t >= _next:
			_crouching = false
			_n += 1
			s.launch(Vector2(0.0, -(360.0 + 110.0 * _n) * sqrt(s.body.px)))
		return false
	s.body.squash_goal = 1.12
	if s.body.just_landed:
		if _n >= _count:
			s.feelings.happy = 1.2
			s.felt_love.emit(s.body.head(), 1)
			return true
		_crouching = true
		_next = t + 0.08
	return t > 8.0
