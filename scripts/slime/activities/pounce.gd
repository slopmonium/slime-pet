class_name PounceActivity
extends SlimeActivity
## Crouches, wiggles... and pounces at your cursor (when it's nearby).


func _init(slime: Slime) -> void:
	super(slime)
	name = "pounce"


func weight() -> float:
	var cursor := s.cursor
	var world := s.world
	var dx := absf(cursor.x - s.body.feet.x)
	var cursor_near := dx < 520.0 * s.ui and dx > 110.0 * s.body.px and cursor.y > world.end.y - 420.0 * s.ui and cursor.y < world.end.y
	return 3.0 if cursor_near and s.needs.energy > 30.0 else 0.0


func update(_delta: float) -> bool:
	brain.face_hint = "focused"
	if t < 1.2:
		s.body.squash_goal = 0.78
		s.body.lean_goal = sin(t * 24.0) * 0.1 * clampf(t * 2.0, 0.0, 1.0)
		return false
	var dx := clampf(s.cursor.x - s.body.feet.x, -600.0 * s.ui, 600.0 * s.ui)
	s.feelings.happy = 1.0
	brain.leap_out_of_activity()
	s.launch(Vector2(dx / 0.62, -620.0 * sqrt(s.body.px)))
	return false
