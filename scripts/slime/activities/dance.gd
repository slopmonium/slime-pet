class_name DanceActivity
extends SlimeActivity
## Bops to a beat, swaying side to side and humming little notes.

var _dur := 0.0


func _init(slime: Slime) -> void:
	super(slime)
	name = "dance"
	hyped = true


func weight() -> float:
	return 3.0 if s.needs.happiness > 55.0 and s.needs.energy > 30.0 else 0.0


func _begin() -> void:
	_dur = randf_range(4.5, 6.5)


func update(_delta: float) -> bool:
	var body := s.body
	var beat := t * 2.2
	var ph := beat * TAU
	body.squash_goal = 1.0 - 0.1 * (0.5 + 0.5 * cos(ph))
	body.lean_goal = sin(ph * 0.5) * 0.3
	yaw = sin(ph * 0.5) * 0.35
	brain.face_hint = "sing"
	if int(beat) != _n:
		_n = int(beat)
		body.soft.squeeze(1.5)
		if _n % 2 == 0:
			_side = -_side
			s.hummed.emit(s.body.head() + Vector2(_side * SlimeBody.HALF_W * body.px * 0.6, 4.0 * body.px))
	if t > _dur:
		s.feelings.happy = 1.2
		return true
	return false
