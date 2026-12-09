class_name LookActivity
extends SlimeActivity
## Turns to peek one way, then the other (it is 3D now, after all).


func _init(slime: Slime) -> void:
	super(slime)
	name = "look"


func weight() -> float:
	return 1.5


func update(_delta: float) -> bool:
	if t < 1.3:
		yaw = 0.8 * _side
		brain.look_override = Vector2(_side, -0.1)
	elif t < 2.8:
		yaw = -0.8 * _side
		brain.look_override = Vector2(-_side, -0.1)
	else:
		yaw = 0.0
	return t > 3.4
