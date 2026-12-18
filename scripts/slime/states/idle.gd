class_name IdleState
extends SlimeState
## Standing around, breathing. Every so often it decides what to do next: go
## for a snack, nap when exhausted, hop about, look around, wiggle, come say
## hi to your cursor, or start an activity.
##
## The wait between decisions runs slower the longer it's been left alone
## (attention.gd), except while it's chasing a snack or in the middle of a
## string of hops.


func update(delta: float) -> void:
	s.body.squash_goal = 1.0 + sin(s.time * 2.4) * 0.02  # Breathing.
	if not s.body.grounded and s.body.air_time > 0.15:
		brain.change(SlimeBrain.State.AIR)  # Knocked off its feet.
		return
	var f := s.feelings
	if f.chew > 0.0 or f.yawn > 0.0 or f.notice > 0.0:
		return
	if s.hovered and brain.target_food == null:
		return  # Holds still while you pet it or read its stats.
	var pace := 1.0 if _busy() else s.attention.rate()
	brain.think_t -= delta * (2.2 if f.hyper > 0.0 else 1.0) * pace
	if brain.think_t <= 0.0:
		_decide()


## Busy with something that shouldn't be slowed down: a snack to get to, or
## more hops to do.
func _busy() -> bool:
	return brain.hop_chain > 0 or s.appetite.nearest(true) != null


func _decide() -> void:
	var needs := s.needs
	var feet := s.body.feet
	var px := s.body.px
	var f := s.appetite.nearest(true)
	if f != null:
		brain.target_food = f
		brain.hop_toward(f)
		return
	brain.target_food = null
	if s.appetite.nearest() != null and not s.speech.is_thinking() and randf() < 0.4:
		s.think("full", 3.0)  # Too full to eat right now.
	elif s.appetite.nearest(true, false) != null and not s.speech.is_thinking() and randf() < 0.5:
		s.think("food", 3.0)  # It wants the snack hanging up there: hand it over!
	if needs.energy < 12.0:
		brain.go_to_sleep()
		return
	if brain.hop_chain > 0:
		brain.hop_chain -= 1
		brain.hop(brain.chain_dir, randf_range(0.45, 0.8))
		return
	var r := randf()
	if r < 0.14:
		s.gaze.glance = Vector2(randf_range(-1.0, 1.0), randf_range(-0.5, 0.5))  # Look around.
		brain.think_t = randf_range(1.5, 3.5)
		return
	if r < 0.22 and needs.happiness > 55.0:
		s.feelings.happy = 1.0  # Happy wiggle.
		s.body.soft.wobble(7.0)
		s.body.soft.squeeze(2.5)
		brain.think_t = randf_range(1.0, 2.5)
		return
	if r < 0.32 and s.host != null and absf(s.host.position.x - feet.x) > 200.0 * px:
		brain.chain_dir = signf(s.host.position.x - feet.x)  # Back over to its host.
		brain.hop_chain = 1
		brain.hop(brain.chain_dir, 0.7)
		return
	if r < 0.32 and needs.happiness > 40.0 and absf(s.cursor.x - feet.x) < 500.0 * s.ui and absf(s.cursor.x - feet.x) > 80.0 * px:
		brain.chain_dir = signf(s.cursor.x - feet.x)  # Come say hi to the cursor.
		brain.hop_chain = 1
		brain.hop(brain.chain_dir, 0.7)
		return
	if r < 0.66:
		var act := brain.pick_activity()
		if act != null:
			brain.start_activity(act)
			return
	brain.chain_dir = _pick_dir()
	brain.hop_chain = randi_range(0, 2)
	brain.hop(brain.chain_dir, randf_range(0.45, 1.0))


## Which way to hop: away from a nearby wall, otherwise either way.
func _pick_dir() -> float:
	var margin := 160.0 * s.body.px
	var x := s.body.feet.x
	if x < s.world.position.x + margin:
		return 1.0
	if x > s.world.end.x - margin:
		return -1.0
	return -1.0 if randf() < 0.5 else 1.0
