class_name SpinActivity
extends SlimeActivity
## A little hop with a full twirl.


func _init(slime: Slime) -> void:
	super(slime)
	name = "spin"
	hyped = true


func weight() -> float:
	return 2.0 if s.needs.happiness > 45.0 and s.needs.energy > 25.0 else 0.0


func update(_delta: float) -> bool:
	brain.face_hint = "wheee"
	if t < 0.12:
		s.body.squash_goal = 0.8
		return false
	if _n == 0:
		_n = 1
		s.launch(Vector2(0.0, -470.0 * sqrt(s.body.px)))
	yaw = ease(clampf((t - 0.12) / 0.75, 0.0, 1.0), -1.8) * TAU
	if t > 0.9 and _n == 1:
		_n = 2
		s.twirled.emit(s.body.head())
	if t > 1.25 and s.body.grounded:
		yaw = 0.0  # A full turn is the same as no turn.
		s.feelings.happy = 1.0
		return true
	return t > 3.0
