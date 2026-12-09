class_name MeltActivity
extends SlimeActivity
## Relaxes into a puddle for a while, then pops back into shape (sooner if
## you poke it).

var _dur := 0.0


func _init(slime: Slime) -> void:
	super(slime)
	name = "melt"


func weight() -> float:
	return 1.5 if s.needs.energy > 40.0 else 3.0


func _begin() -> void:
	_dur = randf_range(3.5, 6.0)


func update(_delta: float) -> bool:
	var body := s.body
	if t < _dur:
		body.squash_goal = 0.42 + sin(t * 1.6) * 0.02
		body.squash_rate = 2.5
		brain.face_hint = "melt"
		return false
	body.squash_goal = 1.12
	body.squash_rate = 18.0
	brain.face_hint = "happy"
	if _n == 0:
		_n = 1
		body.soft.squeeze(-5.0)
	return t > _dur + 0.6


func on_poke() -> bool:
	t = maxf(t, _dur)  # Pops back into shape.
	s.feelings.surprise = 0.5
	return true
