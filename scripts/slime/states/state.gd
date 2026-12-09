class_name SlimeState
extends RefCounted
## One kind of behaviour in the slime's state machine (brain.gd). The brain
## calls enter() when it switches to the state and update() every frame while
## it's in it. This base state does nothing (the HELD state uses it as is:
## while you hold the slime, the physics does everything).

var s: Slime
var brain: SlimeBrain:  # Reached through the slime, so they don't hold each other.
	get:
		return s.brain


func _init(slime: Slime) -> void:
	s = slime


func enter() -> void:
	pass


func update(_delta: float) -> void:
	pass
