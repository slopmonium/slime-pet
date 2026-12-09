class_name SlimeActivity
extends RefCounted
## Something the slime does on its own when it's bored (Strategy pattern):
## each activity is a subclass that runs for a few seconds, steering the body
## with shape goals and kicks, and choosing its face and where it looks.
## catalog.gd picks one at random by weight().

var name := ""
## More likely during a sugar rush.
var hyped := false

var t := 0.0  # Seconds since it started (the act state advances it).
var yaw := 0.0  # How far it's turned (radians); the body follows.

var s: Slime
var brain: SlimeBrain:  # Reached through the slime, so they don't hold each other.
	get:
		return s.brain
var _n := 0  # Counts steps (beats, bounces, bubbles...).
var _side := 1.0  # A random side (-1 or 1), for things that go left or right.


func _init(slime: Slime) -> void:
	s = slime


## How likely it is to be picked right now (0 = not now).
func weight() -> float:
	return 0.0


func start() -> void:
	t = 0.0
	yaw = 0.0
	_n = 0
	_side = -1.0 if randf() < 0.5 else 1.0
	_begin()


## Sets up a new run (random durations and counts).
func _begin() -> void:
	pass


## One frame. Returns true when it's done.
func update(_delta: float) -> bool:
	return true


## It got poked mid-activity. Returns true if the activity reacted.
func on_poke() -> bool:
	return false
