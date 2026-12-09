class_name BubblesActivity
extends SlimeActivity
## Puffs up its cheeks and blows soap bubbles (click them to pop them!).

const CYCLE := 1.9  # Seconds per bubble.

var _count := 0


func _init(slime: Slime) -> void:
	super(slime)
	name = "bubbles"


func weight() -> float:
	return 2.0


func _begin() -> void:
	_count = randi_range(1, 3)


func update(_delta: float) -> bool:
	var k := int(t / CYCLE)
	var ct := fmod(t, CYCLE)
	if k >= _count:
		brain.face_hint = "content"
		return t > _count * CYCLE + 0.5
	var look := s.gaze.look
	if ct < 0.9:
		s.body.puff_goal = 1.0 + 0.1 * ct / 0.9
		brain.face_hint = "puff"
	elif ct < 1.15:
		s.body.puff_goal = 0.95
		brain.face_hint = "blow"
		if _n == k:
			_n += 1
			s.body.soft.squeeze(-1.5)
			var r := randf_range(7.0, 12.0) * s.body.px
			s.blew_bubble.emit(s.body.mouth() + Vector2(look.x * 6.0 * s.body.px, -r * 0.6), r)
	else:
		brain.face_hint = "content"
		brain.look_override = Vector2(look.x * 0.5, -1.0)  # Watches it float away.
	return false
