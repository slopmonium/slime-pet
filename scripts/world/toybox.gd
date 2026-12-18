class_name Toybox
extends Node2D
## The slime's toys lying around (this node is their parent): its ball, a
## stick, paper planes, blocks, rain clouds, kites, treasure, slimelings.
##
## Tidy desktop: toys come out in sets (a whole block tower, one dig's
## treasure), and at most MAX_SETS sets are out at once: bringing out another
## sends the oldest away. Each toy also fades away by itself once nobody has
## played with it for a while (toy.gd).
##
## The toys meet each other here: once a frame, before they move, the shared
## physics (toy_physics.gd) bumps the round ones into each other and into the
## blocks. Rain falling from a cloud stops on the toys it hits (rain_hit()),
## and a flying kite's breeze blows about the toys the air carries (Toy.air).

signal hit_body(at: Vector2, speed: float)  # A toy bounced off the slime.
signal shoved_body(by: Vector2, vel: Vector2, at: Vector2)  # A toy pushed the slime (Toy.shoved_body).
signal grabbed(toy: Toy)  # You picked a toy up.
signal thrown(toy: Toy)  # You let go of a toy.
signal tapped(toy: Toy)  # You clicked a toy that isn't grabbable.
signal gone(at: Vector2)  # A toy faded away.
signal happened(what: StringName, at: Vector2, amount: float)  # See Toy.happened.

const MAX_SETS := 3

var world := Rect2(0, 0, 1280, 720)
var ui := 1.0  # Size of the toys: screen scale * chosen size.
## Returns the slimes' bodies, the active one first, each as [Rect2 bounds,
## Vector2 velocity, int key], for toys to bounce off (Toy.obstacles). Set
## by the app.
var obstacles := Callable()
## Returns where your cursor is, for toys that care. Set by the app.
var cursor := Callable()

var _next_set := 1
var _rain_catchers: Array = []  # This frame's [Toy, its rain_shape()] that rain stops on.


func _process(_delta: float) -> void:
	# Runs before the toys' own _process (a parent goes first).
	var toys := all()
	# The breeze, while a kite flies.
	var kites: Array[Kite] = []
	for t in toys:
		if t is Kite and t.is_flying():
			kites.append(t)
	for t in toys:
		t.air = Vector2.ZERO
		if t is Kite:
			continue
		for k in kites:
			t.air += k.wind_at(t.position)
	ToyPhysics.step(toys, ui)
	_rain_catchers.clear()
	for t in toys:
		if t.catches_rain() and not t.is_queued_for_deletion():
			_rain_catchers.append([t, t.rain_shape()])


## The first toy that a raindrop from `cloud` at `p` lands on, or null:
## inside its rain shape, or on it (Toy.hit()) if it has none.
func rain_hit(p: Vector2, cloud: Toy) -> Toy:
	for c: Array in _rain_catchers:
		var t: Toy = c[0]
		if t == cloud or not is_instance_valid(t) or t.is_queued_for_deletion():
			continue
		var solids: Array = c[1]
		if solids.is_empty():
			if t.hit(p, 0.0):
				return t
			continue
		for s: ToyPhysics.Solid in solids:
			if s.p.distance_squared_to(p) <= s.r * s.r:
				return t
	return null


## Rain from `cloud` reached the floor at `x`.
func rain_on_floor(x: float, cloud: Toy) -> void:
	for t: Toy in get_children():
		t.rain_on_floor(x, cloud)


## Something landed on the floor at `at` (a toy, not the slime): puddles
## splash.
func splash(at: Vector2, impact: float) -> void:
	for t: Toy in get_children():
		if t is RainCloud:
			t.landed_on(at, impact, null)


## The first toy of `kind` still in play, or null.
func first(kind: String) -> Toy:
	for t: Toy in get_children():
		if t.kind == kind and not t.gone and not t.is_queued_for_deletion():
			return t
	return null


## All the toys of `kind` still in play (all of them if `kind` is "").
func all(kind := "") -> Array[Toy]:
	var out: Array[Toy] = []
	for t: Toy in get_children():
		if (kind == "" or t.kind == kind) and not t.gone and not t.is_queued_for_deletion():
			out.append(t)
	return out


## How many toys of `kind` are out (fading ones too).
func count(kind: String) -> int:
	var n := 0
	for t: Toy in get_children():
		if t.kind == kind and not t.is_queued_for_deletion():
			n += 1
	return n


## The ball, if there's one still in play.
func ball() -> Ball:
	return first("ball") as Ball


## Brings out a ball at `at`, moving at `vel` (or returns the one already out).
func spawn_ball(at: Vector2, vel: Vector2) -> Ball:
	var existing := ball()
	if existing:
		existing.touched()
		return existing
	var b := Ball.new()
	b.position = at
	b.vel = vel
	add(b)
	return b


## A new set id: toys added with it are tidied away together.
func new_set() -> int:
	_next_set += 1
	return _next_set


## Puts `toy` out, in set `set_id` (a set of its own if -1). If that makes
## too many sets, the oldest goes away.
func add(toy: Toy, set_id := -1) -> Toy:
	toy.set_id = set_id if set_id >= 0 else new_set()
	toy.world = world
	toy.ui = ui
	toy.obstacles = obstacles
	toy.cursor = cursor
	toy.hit_body.connect(func(p: Vector2, speed: float) -> void: hit_body.emit(p, speed))
	toy.shoved_body.connect(func(by: Vector2, v: Vector2, p: Vector2) -> void: shoved_body.emit(by, v, p))
	toy.grabbed.connect(func() -> void: grabbed.emit(toy))
	toy.thrown.connect(func() -> void: thrown.emit(toy))
	toy.tapped.connect(func() -> void: tapped.emit(toy))
	toy.happened.connect(func(what: StringName, p: Vector2, amount: float) -> void: happened.emit(what, p, amount))
	toy.tree_exiting.connect(func() -> void:
		if toy.gone:
			gone.emit(toy.position))
	add_child(toy)
	_tidy(toy.set_id)
	return toy


## Sends the oldest sets away while there are more than MAX_SETS (never the
## set `keep`, nor one you're holding a toy of).
func _tidy(keep: int) -> void:
	var sets: Array[int] = []
	var held: Array[int] = []
	for t: Toy in get_children():
		if t.gone or t.is_queued_for_deletion() or t is Slimeling:
			continue  # (Slimelings don't count: they're family, not toys.)
		if t.set_id not in sets:
			sets.append(t.set_id)
		if t.held:
			held.append(t.set_id)
	var extra := sets.size() - MAX_SETS
	for id in sets:  # Oldest first: children keep the order they were added.
		if extra <= 0:
			break
		if id == keep or id in held:
			continue
		for t: Toy in get_children():
			if t.set_id == id:
				t.send_away()
		extra -= 1


## Clean up: every toy fades away now, whatever set it's in.
func put_all_away() -> void:
	for t: Toy in get_children():
		t.send_away()


## A slime landed on the floor at `at` (Slime.landed).
func stepped_on(at: Vector2, impact: float) -> void:
	landed_on(at, impact, null)


## Something came down at `at` (Toy.landed_on()): the slime (`by` null) or a
## slimeling. Every toy hears of it; returns the bounce a toy gave it (ZERO:
## none).
func landed_on(at: Vector2, impact: float, by: Toy) -> Vector2:
	var bounce := Vector2.ZERO
	for t: Toy in get_children():
		if t == by:
			continue
		var v := t.landed_on(at, impact, by)
		if v != Vector2.ZERO:
			bounce = v
	return bounce


## The highest top of any toy at `x` that `by` can land on (Toy.surface_at()),
## or INF.
func surface_at(x: float, feet: float, by: Toy) -> float:
	var top := INF
	for t: Toy in get_children():
		if t != by and not t.held:
			top = minf(top, t.surface_at(x, feet))
	return top


## Crumbs fell on the floor at `at` (a bird might come for them).
func crumbs(at: Vector2) -> void:
	for t: Toy in get_children():
		t.crumbs(at)


## Whether any toy is on the move.
func is_busy() -> bool:
	for t: Toy in get_children():
		if t.is_busy():
			return true
	return false


## The topmost toy under `p` (within `slop` extra pixels), or null: the one
## drawn on top (the highest z_index; a doodle on the desktop itself loses to
## any other, a slimeling on a xylophone wins), else the latest.
func toy_at(p: Vector2, slop: float) -> Toy:
	var items := get_children()
	items.reverse()
	var top: Toy = null
	for t: Toy in items:
		if not t.gone and t.hit(p, slop) and (top == null or t.z_index > top.z_index):
			top = t
	return top


func set_world(w: Rect2, size: float) -> void:
	world = w
	ui = size
	for t: Toy in get_children():
		if not w.grow(64.0 * size).has_point(t.position):
			t.queue_free()  # Left behind on another monitor.
			continue
		t.world = w
		t.ui = size


## The window moved by `-offset`: keeps the toys where they are on the desktop.
func shift(offset: Vector2) -> void:
	for t: Toy in get_children():
		t.position += offset
		t._last_pos += offset
		t.shifted(offset)


func clear() -> void:
	for t in get_children():
		t.queue_free()


func collect_regions(out: Array[PackedVector2Array]) -> void:
	for t: Toy in get_children():
		t.collect_regions(out)
