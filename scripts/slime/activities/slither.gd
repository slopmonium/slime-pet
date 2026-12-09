class_name SlitherActivity
extends SlimeActivity
## Flattens out and inches along the floor like a slug, turning back at the
## walls.

const STRIDE := 1.4  # Pulses per second.

var _dur := 0.0
var _dir := 1.0


func _init(slime: Slime) -> void:
	super(slime)
	name = "slither"


func weight() -> float:
	return 1.5 if s.needs.energy > 15.0 else 0.0


func _begin() -> void:
	_dur = randf_range(4.0, 7.0)
	_dir = _side
	var margin := 220.0 * s.body.px
	if s.body.feet.x < s.world.position.x + margin:
		_dir = 1.0
	elif s.body.feet.x > s.world.end.x - margin:
		_dir = -1.0


func update(_delta: float) -> bool:
	var body := s.body
	var px := body.px
	if t > _dur:
		body.squash_goal = 1.1  # Pops back up.
		brain.face_hint = "happy"
		return t > _dur + 0.4
	var phase := t * STRIDE
	var step := int(phase)
	# Inchworm: bunches up (taller), then stretches forward (flatter).
	var wave := sin(phase * TAU)
	body.squash_goal = 0.6 + 0.1 * wave
	body.squash_rate = 8.0
	body.lean_goal = _dir * 0.12 * wave
	yaw = _dir * 0.35
	brain.face_hint = "content"
	brain.look_override = Vector2(_dir, 0.35)
	if step >= _n and body.grounded and t > 0.3:
		_n = step + 1
		body.soft.add_velocity(Vector3(_dir * 320.0 * sqrt(px), 0.0, 0.0))
	var edge := 70.0 * px + body.rect.size.x * 0.5
	if (_dir > 0.0 and body.feet.x > s.world.end.x - edge) or (_dir < 0.0 and body.feet.x < s.world.position.x + edge):
		_dir = -_dir  # Turns around at the wall.
		body.soft.wobble(3.0)
	return false
