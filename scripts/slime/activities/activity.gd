class_name SlimeActivity
extends RefCounted
## Something the slime does on its own when it's bored (Strategy pattern):
## each activity is a subclass that runs for a few seconds, steering the body
## with shape goals and kicks, and choosing its face and where it looks.
## catalog.gd picks one at random by weight().

var name := ""
## The kind of toy it plays with (toy.gd), if any: picking that toy up or
## throwing it invites the slime to this activity.
var toy := ""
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


## Whether this run counts as playing one of its games, for fondness
## (favourites.gd): one of the games in the Play menu, unless it says
## otherwise.
func counts_as_game() -> bool:
	return true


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


## It stopped, done or not (interrupted by a snack, picked up...): let go of
## anything it's holding.
func finish() -> void:
	pass


# ---------------------------------------------------------------- Helpers


## Jumps off at `v` (screen pixels/second, y down), whatever it was doing:
## the sideways speed it still had from its last hop doesn't add on.
func _jump(v: Vector2) -> void:
	s.launch(Vector2(v.x - s.body.soft.com_vel.x, v.y))


## Hops toward `x` (screen pixels): a small hop when it's close.
func _hop_toward(x: float) -> void:
	var px := s.body.px
	var dx := x - s.body.feet.x
	var vx := clampf(dx * 1.4, -420.0, 420.0) * sqrt(px)
	var vy := lerpf(330.0, 460.0, clampf(absf(dx) / (500.0 * px), 0.0, 1.0)) * sqrt(px)
	_jump(Vector2(vx, -vy))


## Where to head for a ball at `ball_x` (radius `r`), from `x` (where it'd
## like to go): with the ball up against a wall it stops beside it on the open
## side instead, rather than landing on it and pinning it there.
func _clear_of_wall(x: float, ball_x: float, r: float) -> float:
	var half := s.body.rect.size.x * 0.5
	if ball_x - s.world.position.x < 2.0 * half + r:
		return maxf(x, ball_x + half + r)
	if s.world.end.x - ball_x < 2.0 * half + r:
		return minf(x, ball_x - half - r)
	return x


## Looks at `p` (screen pixels) this frame.
func _look_at(p: Vector2) -> void:
	var to := p - s.body.eyes()
	brain.look_override = to / maxf(to.length(), 1.0) * clampf(to.length() / (120.0 * s.body.px), 0.0, 1.0)


## Its toys of `kind` go into one set (toybox.gd): a new one, or the set of
## the first toy of that kind already out.
func _toy_set(kind: String) -> int:
	var t := s.toys.first(kind)
	return t.set_id if t != null else s.toys.new_set()


## How good it's got at this game with practice, 0-1 (skills.gd).
func _skill() -> float:
	return s.skills.skill(name)


## Something you threw hit it mid-activity (a snowball).
func on_hit() -> void:
	pass


## It got poked mid-activity. Returns true if the activity reacted.
func on_poke() -> bool:
	return false
