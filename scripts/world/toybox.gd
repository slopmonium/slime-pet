class_name Toybox
extends Node2D
## The slime's toys lying around (this node is their parent). For now that's
## at most one ball: the slime brings it out to play, and it fades away by
## itself once nobody has played with it for a while (ball.gd).

signal ball_hit_body(at: Vector2, speed: float)  # The ball bounced off the slime.
signal ball_grabbed  # You picked the ball up.
signal ball_thrown  # You threw the ball.
signal ball_gone(at: Vector2)  # A ball faded away.

var world := Rect2(0, 0, 1280, 720)
var ui := 1.0  # Size of the toys: screen scale * chosen size.
## Returns the slime's body as [Rect2 bounds, Vector2 velocity], for the ball
## to bounce off. Set by the app.
var obstacle := Callable()


## The ball, if there's one still in play.
func ball() -> Ball:
	for b: Ball in get_children():
		if not b.gone and not b.is_queued_for_deletion():
			return b
	return null


## Brings out a ball at `at`, moving at `vel` (or returns the one already out).
func spawn_ball(at: Vector2, vel: Vector2) -> Ball:
	var existing := ball()
	if existing:
		existing.touched()
		return existing
	var b := Ball.new()
	b.world = world
	b.ui = ui
	b.position = at
	b.vel = vel
	b.obstacle = obstacle
	b.hit_body.connect(func(p: Vector2, speed: float) -> void: ball_hit_body.emit(p, speed))
	b.grabbed.connect(func() -> void: ball_grabbed.emit())
	b.thrown.connect(func() -> void: ball_thrown.emit())
	b.tree_exiting.connect(func() -> void:
		if b.gone:
			ball_gone.emit(b.position))
	add_child(b)
	return b


## The toy under `p` (within `slop` extra pixels), or null.
func toy_at(p: Vector2, slop: float) -> Ball:
	for b: Ball in get_children():
		if not b.gone and b.position.distance_to(p) <= b.radius * 1.3 + slop:
			return b
	return null


func set_world(w: Rect2, size: float) -> void:
	world = w
	ui = size
	for b: Ball in get_children():
		if not w.grow(64.0 * size).has_point(b.position):
			b.queue_free()  # Left behind on another monitor.
			continue
		b.world = w
		b.ui = size


## The window moved by `-offset`: keeps the toys where they are on the desktop.
func shift(offset: Vector2) -> void:
	for b: Ball in get_children():
		b.position += offset


func clear() -> void:
	for b in get_children():
		b.queue_free()


func collect_regions(out: Array[PackedVector2Array]) -> void:
	for b: Ball in get_children():
		b.collect_regions(out)
