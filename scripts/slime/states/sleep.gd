class_name SleepState
extends SlimeState
## Napping: slowly breathing, puffing out z's, getting its energy back. Wakes
## up once rested (a nap lasts at least a little while).

var _zzz_t := 0.0


func enter() -> void:
	_zzz_t = 0.6


func update(delta: float) -> void:
	s.needs.rest(delta)
	s.body.squash_goal = 0.86 + sin(s.time * 1.5) * 0.035
	s.body.squash_rate = 4.0
	_zzz_t -= delta
	if _zzz_t <= 0.0:
		_zzz_t = 1.4
		s.snored.emit(s.body.head() + Vector2(SlimeBody.HALF_W * s.body.px * 0.5, 0.0))
	if s.needs.energy >= 100.0 and brain.state_time > 25.0:
		brain.wake(false)
