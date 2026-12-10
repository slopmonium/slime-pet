class_name ActState
extends SlimeState
## Doing an activity (brain.activity) until it's done. A snack it wants
## interrupts anything.


func update(delta: float) -> void:
	var a := brain.activity
	a.t += delta
	brain.practised(a, delta)
	if s.body.grounded and s.appetite.nearest(true) != null:
		brain.end_activity()  # Snack time beats everything.
		return
	if a.update(delta):
		brain.end_activity()
