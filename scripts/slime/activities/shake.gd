class_name ShakeActivity
extends SlimeActivity
## Shakes itself off like a wet dog, flinging droplets everywhere.

var _dur := 0.0
var _drip := 0.0


func _init(slime: Slime) -> void:
	super(slime)
	name = "shake"
	hyped = true


func weight() -> float:
	return 1.5 if s.needs.energy > 20.0 else 0.0


func _begin() -> void:
	_dur = randf_range(1.2, 1.8)
	_drip = 0.35


func update(_delta: float) -> bool:
	var body := s.body
	if t < 0.35:
		brain.face_hint = "focused"  # Gets ready...
		body.squash_goal = 0.86
		return false
	if t < 0.35 + _dur:
		var k := t - 0.35
		var env := sin(clampf(k / _dur, 0.0, 1.0) * PI)  # Builds up and dies down.
		var wave := sin(k * TAU * 5.5)
		brain.face_hint = "dizzy" if env > 0.6 else "content"
		body.squash_goal = 0.9
		body.squash_rate = 24.0
		body.lean_goal = wave * 0.32 * env
		yaw = wave * 0.55 * env
		if signf(wave) != signf(sin((k - 0.02) * TAU * 5.5)):
			body.soft.wobble(wave * 3.0 * env)
		if t >= _drip:
			_drip = t + 0.14
			s.shook.emit(Vector2(body.feet.x, body.rect.get_center().y), body.rect.size.x * 0.5)
		return false
	brain.face_hint = "happy"
	body.squash_goal = 1.08
	if _n == 0:
		_n = 1
		body.soft.squeeze(-3.0)
	return t > 0.35 + _dur + 0.5
