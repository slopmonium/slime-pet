class_name CrouchState
extends SlimeState
## Squats for a moment before a hop, then jumps with `brain.hop_v`.


func update(_delta: float) -> void:
	s.body.squash_goal = 0.72
	if brain.state_time >= 0.12:
		s.launch(brain.hop_v)
		brain.change(SlimeBrain.State.AIR)
