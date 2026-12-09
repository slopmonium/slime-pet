class_name Pantry
extends Node2D
## The snacks lying around (this node is their parent): puts new ones out,
## finds the one under the cursor, and keeps them inside the play area.

signal snack_released(f: Food)  # You let go of a snack (dropped or threw it).

var world := Rect2(0, 0, 1280, 720)
var ui := 1.0  # Size of the snacks: screen scale * chosen size.


func snacks() -> Array[Node]:
	return get_children()


## Whether any snack is on the move (falling, rolling, carried).
func is_busy() -> bool:
	for f: Food in get_children():
		if f.is_moving():
			return true
	return false


## Puts out a new snack of `kind` in the air, to one side of `near_x`. It
## hangs there until you pick it up.
func spawn(kind: int, near_x: float) -> Food:
	var f := Food.new()
	f.kind = kind
	f.world = world
	f.ui = ui
	var side := -1.0 if randf() < 0.5 else 1.0
	var dist := randf_range(130.0, 300.0) * f.ui
	var x := near_x + side * dist
	if x < 50.0 * f.ui or x > world.size.x - 50.0 * f.ui:
		x = near_x - side * dist
	x = clampf(x, 30.0 * f.ui, world.size.x - 30.0 * f.ui)
	f.position = Vector2(x, maxf(40.0, world.end.y - 380.0 * f.ui))
	f.frozen = true
	f.released.connect(func() -> void: snack_released.emit(f))
	add_child(f)
	return f


## The topmost snack within reach of `p` (`slop` extra pixels), or null.
func food_at(p: Vector2, slop: float) -> Food:
	var items := get_children()
	items.reverse()
	for f: Food in items:
		if not f.eaten and f.position.distance_to(p) <= f.radius * 1.3 + slop:
			return f
	return null


## The play area or size changed. Snacks now far outside it (left behind on
## another monitor) are cleared away.
func set_world(w: Rect2, size: float) -> void:
	world = w
	ui = size
	for f: Food in get_children():
		if not w.grow(64.0 * size).has_point(f.position):
			f.queue_free()
			continue
		f.world = w
		f.ui = size
		if f.frozen:  # Keep a hanging snack inside, where you can reach it.
			var r := Vector2.ONE * f.radius
			f.position = f.position.clamp(w.position + r, w.end - r)


## The window moved by `-offset`: keeps the snacks where they are on the desktop.
func shift(offset: Vector2) -> void:
	for f: Food in get_children():
		f.position += offset


func clear() -> void:
	for f in get_children():
		f.queue_free()


func collect_regions(out: Array[PackedVector2Array]) -> void:
	for f: Food in get_children():
		f.collect_regions(out)
