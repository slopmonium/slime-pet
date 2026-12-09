class_name AirState
extends SlimeState
## Flying: stretches with speed and leans into the motion. Landing is
## reported by the body (brain.on_land()).


func update(_delta: float) -> void:
	var v := s.body.soft.com_vel
	s.body.squash_goal = 1.0 + clampf(absf(v.y) / 2600.0, 0.0, 0.22)
	s.body.lean_goal = clampf(-v.x * 0.0008, -0.3, 0.3)
	if s.body.grounded and brain.state_time > 0.2 and s.body.air_time <= 0.0:
		brain.settle()  # Put down gently (never really left the floor).
