class_name StretchActivity
extends SlimeActivity
## Reaches up as tall as it can, wiggles, and flops back down.


func _init(slime: Slime) -> void:
	super(slime)
	name = "stretch"


func weight() -> float:
	return 2.0 if s.needs.energy > 50.0 else 3.0


func update(_delta: float) -> bool:
	var body := s.body
	brain.face_hint = "content"
	if t < 0.35:
		body.squash_goal = 0.85
	elif t < 1.8:
		body.squash_goal = 1.42
		body.squash_rate = 6.0
		if t > 0.9:
			body.lean_goal = sin((t - 0.9) * 7.0) * 0.12
	else:
		body.squash_goal = 0.94 if t < 2.2 else 1.0
		brain.face_hint = ""
		if _n == 0:
			_n = 1
			body.soft.squeeze(3.0)
			if s.needs.energy < 60.0 and randf() < 0.6:
				s.feelings.yawn = 1.3
	return t > 2.8
