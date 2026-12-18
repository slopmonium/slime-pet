class_name Toy
extends Node2D
## Something the slime plays with, lying around on the desktop: its ball, a
## stick, a paper plane, building blocks, a rain cloud, a kite, treasure, its
## little slimelings. Each kind is a subclass; this holds what they share.
##
## Tidy: nothing stays forever. A toy fades away once nobody (you or the
## slime) has touched it for `lifetime` seconds, and once you haven't touched
## it for `play_limit` seconds, however much the slime plays with it. The
## toybox also sends the oldest set of toys away when too many are out.
##
## The hand picks up a toy that's `grabbable` (grab(), drag_to(), release());
## a click on one that isn't calls tap() instead (treasure gets collected).
## A `sticky` one (the chalk) rides on the cursor once clicked, button up or
## down, until you put it down; your button works it (pen()).
##
## Toys meet each other through the toybox (toy_physics.gd): round ones give
## their shape in solids() and get pushed about in bumped() (unless meets()
## takes the meeting over: two slimelings merge); rain stops on
## the ones that catches_rain() (on their rain_shape()), which hear of each
## drop in rained_on().
##
## The slime and its slimelings land on toys: every toy hears of each landing
## in landed_on() (a slimeling's landings come with a bounce back), a toy
## with a top to stand on gives it in surface_at(), and one with a seat holds
## a toy there through its `carrier` (fling() throws it off). A toy that has
## a game for a slimeling offers it in kid_game() (kid_game.gd): new toys
## bring their own games, and slimeling.gd never needs to know about them.

signal hit_body(at: Vector2, speed: float)  # Bounced off the slime.
## Pushed the slime's body out of its way: by `by` (pixels), moving at `vel`
## (pixels/second), touching it at `at`.
signal shoved_body(by: Vector2, vel: Vector2, at: Vector2)
signal grabbed  # You picked it up.
signal thrown  # You let go of it.
signal tapped  # You clicked it (one that isn't grabbable).
## Anything else worth telling the app about: "treasure" (collected, `amount`
## its value), "rain" (raining on the slime), "merge" (a slimeling hopped
## back in), "merge_in" and "merge_out" (one slammed into the slime and
## popped back out, `amount` the side), "kid_merge" and "kid_split" (two
## slimelings squished together and apart), "toppled" (a block tower fell
## down), and more (see main.gd).
signal happened(what: StringName, at: Vector2, amount: float)

const FADE_TIME := 1.2

## 3D extras (the setting, set by main.gd): toys that have a 3D look use it
## (the slimelings, the paper plane); off, they're flat drawings.
static var in_3d := true

## Which kind of toy (the name of the activity that plays with it).
var kind := ""
## The game it belongs to, when that isn't the one playing with its kind (a
## bunny out of the magic hat belongs to the magic show).
var game := ""
## Toys brought out together (a tower's blocks, one dig's treasure) share a
## set; the toybox tidies away whole sets.
var set_id := 0
var ui := 1.0
var world := Rect2(0, 0, 1280, 720)
## Returns the bodies of the slimes out on the screen, the active one first,
## each as [Rect2 bounds, Vector2 velocity, int key] (`key` tells them apart
## and stays the same while that slime is out), so toys can bounce off them
## without knowing what a slime is. Set by the toybox.
var obstacles := Callable()
## Returns where your cursor is (window pixels). Set by the toybox.
var cursor := Callable()
var held := false
var gone := false  # Fading away: no longer playable.
var grabbable := true
## Click it and it rides on your cursor until a right-click or a shake puts it
## down (with a mouse; a finger drags it as usual).
var sticky := false
var lifetime := 25.0  # Seconds untouched before it fades away.
var play_limit := 90.0  # Seconds without you touching it before it fades away.

## While valid, something holds it (the slime's head or mouth, a seesaw's
## seat): returns where its middle goes (window pixels; a stick or a paper
## plane, held at an angle, also gets the angle: [where, angle]). Toys that
## can be carried follow it in their tick().
var carrier := Callable()

var _idle := 0.0  # Seconds since anyone touched it.
var _since_user := 0.0  # Seconds since you touched it.
var _age := 0.0
var _fade := 1.0
var _sent_away := false
## How fast it's moving (pixels/second), measured from where it was each
## frame, whoever moved it: your hand, the slime or itself.
var moving := Vector2.ZERO
## How the air is moving where it is (pixels/second): the breeze while a
## kite is flying (kite.gd), else still. Set by the toybox each frame; toys
## that the air carries (a paper plane, a balloon) fly relative to it.
var air := Vector2.ZERO
var _last_pos := Vector2.INF
var _grab_off := Vector2.ZERO
## Built from simple 3D shapes (parts(), util/flat3d.gd): drawn flat, or,
## with 3D extras on, as a real 3D model of the same shapes (toy_model.gd).
var built_from_parts := false
var _parts_model: ToyModel = null
var _over: Node2D = null  # Draws _draw_over(), over the model.


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_age += delta
	if not held:
		_idle += delta
		_since_user += delta
	tick(delta)
	if built_from_parts:
		_show_parts()
	if _last_pos != Vector2.INF and delta > 0.0:
		moving = (position - _last_pos) / delta
	_last_pos = position
	if _sent_away or _idle > lifetime or _since_user > play_limit:
		gone = true
		_fade -= delta / FADE_TIME
		if _fade <= 0.0:
			queue_free()
	queue_redraw()


## The shapes it's made of now (toys `built_from_parts`), in its own
## pixels (see Flat3D).
func parts() -> Array[Flat3D.Part]:
	return []


## Anything drawn over its parts (a toy `built_from_parts`), on `ci`.
func _draw_over(_ci: CanvasItem) -> void:
	pass


## Draws its parts flat, when there's no 3D model of them (call from _draw()).
func _draw_parts() -> void:
	if _parts_model == null:
		Flat3D.draw(self, parts(), alpha(), ui)


func _show_parts() -> void:
	if in_3d != (_parts_model != null):
		if _parts_model != null:
			_parts_model.queue_free()
			_parts_model = null
		else:
			_parts_model = ToyModel.new()
			add_child(_parts_model)
	if _over == null:
		_over = Node2D.new()
		_over.draw.connect(func() -> void: _draw_over(_over))
		add_child(_over)
	if _parts_model != null:
		move_child(_over, -1)
		_parts_model.position = -position  # It draws in window pixels.
		_parts_model.show_parts(parts(), position, alpha(), ui)
	_over.queue_redraw()


## One frame of the toy's own motion (subclasses).
func tick(_delta: float) -> void:
	pass


## Someone touched it (`by_user`: you): it stays around longer.
func touched(by_user := false) -> void:
	if _sent_away:
		return
	if by_user:
		_since_user = 0.0
	elif _since_user > play_limit:
		return  # Time to go, slime.
	if _fade > 0.0:
		_fade = 1.0
	gone = false
	_idle = 0.0


## The window moved by `-offset` (`position` has moved already): anything
## else the toy keeps in window pixels moves too (subclasses).
func shifted(_offset: Vector2) -> void:
	pass


# ---------------------------------------------------------------- Meeting other toys


## Its round parts in the toys' shared physics (toy_physics.gd), where it is
## right now; none for a toy that doesn't bump into things.
func solids() -> Array[ToyPhysics.Solid]:
	return []


## One of its solids() (`s`) ran into something: its speed changes by `dv`
## and it moves by `push` to get clear. `speed`: how hard it hit, along the
## hit (pixels/second).
func bumped(_s: ToyPhysics.Solid, _dv: Vector2, _push: Vector2, _speed: float) -> void:
	pass


## Whether rain stops on it (rather than falling past).
func catches_rain() -> bool:
	return false


## Where rain lands on it: circles, like solids() (which it is unless a toy
## says otherwise); none means wherever hit() says.
func rain_shape() -> Array[ToyPhysics.Solid]:
	return solids()


## A raindrop from `cloud` landed on it at `at`.
func rained_on(_at: Vector2, _cloud: Toy) -> void:
	pass


## Rain from `cloud` reached the floor at `x` (whatever's drawn there gets
## wet).
func rain_on_floor(_x: float, _cloud: Toy) -> void:
	pass


## A solid for solids(): in your hand it can't be pushed (it pushes) and
## moves as your hand does; `bounce`: share of the speed kept in a hit;
## `mass` in blocks (at ui 1).
func _solid(at: Vector2, radius: float, vel: Vector2, mass: float, bounce: float) -> ToyPhysics.Solid:
	if held:
		return ToyPhysics.Solid.new(at, radius, moving, INF, bounce)
	return ToyPhysics.Solid.new(at, radius, vel, mass * ui * ui, bounce)


## It landed on the floor at `at`, `impact` pixels/second: a puddle there
## splashes.
func _splash_down(at: Vector2, impact: float) -> void:
	var box := get_parent() as Toybox
	if box != null:
		box.splash(at, impact)


## Something came down at `at`, `impact` pixels/second (at size 1): the
## slime (`by` null), or a slimeling (`by`; its impact scaled down for its
## size), on the floor or on a toy's surface_at(). Returns the velocity a
## slimeling bounces back up with (window pixels/second; ZERO: it just lands).
## (Subclasses.)
func landed_on(_at: Vector2, _impact: float, _by: Toy) -> Vector2:
	return Vector2.ZERO


## The top of it at `x` that a slimeling can stand on (window y), or INF.
## `feet`: where its feet were (y); only a top it's above counts, so it lands
## on top instead of popping up through it.
func surface_at(_x: float, _feet: float) -> float:
	return INF


## It's about to bounce off `other`, coming together at `speed` (pixels/
## second): return true to take the meeting over, with no bounce (two
## slimelings merging). (Subclasses.)
func meets(_other: Toy, _speed: float) -> bool:
	return false


## Thrown off the seat it was carried on (Seesaw.slam()), at `v` (window
## pixels/second). (Toys that sit on seats.)
func fling(_v: Vector2) -> void:
	pass


## A game the slimeling `kid` could play with it now, or null (kid_game.gd).
func kid_game(_kid: Slimeling) -> KidGame:
	return null


## Crumbs fell on the floor at `at` (the slime ate a snack) (subclasses).
func crumbs(_at: Vector2) -> void:
	pass


## Tidied away: it fades out now, whatever happens.
func send_away() -> void:
	_sent_away = true


## Whether it's on the move (so the app keeps its full frame rate).
func is_busy() -> bool:
	return true


## How much it shows (fading in and out), 0-1.
func alpha() -> float:
	return clampf(_fade, 0.0, 1.0)


## How big it is to the hand: within this of `position` counts as on it.
func reach() -> float:
	return 16.0 * ui


## Whether `p` is on it (within `slop` extra pixels).
func hit(p: Vector2, slop: float) -> bool:
	return position.distance_to(p) <= reach() * 1.3 + slop


## You clicked it (a toy that isn't grabbable).
func tap(at: Vector2) -> void:
	touched(true)
	tapped.emit()
	click(at)


## What a click does (subclasses).
func click(_at: Vector2) -> void:
	pass


# ---------------------------------------------------------------- The hand


func grab(at: Vector2) -> void:
	_grab_off = position - at
	held = true
	touched(true)
	grabbed.emit()


func drag_to(mouse: Vector2, _mouse_vel: Vector2, delta: float) -> void:
	var r := Vector2.ONE * reach()
	position = position.lerp(mouse + _grab_off, 1.0 - exp(-30.0 * delta)).clamp(world.position + r, world.end - r)
	touched(true)


func release(_mouse_vel: Vector2) -> void:
	held = false
	touched(true)
	thrown.emit()


## A sticky toy riding on the cursor: your button went down or up, at `at`.
## (A finger dragging one has it down all along.)
func pen(_down: bool, _at: Vector2) -> void:
	pass


## The areas that should catch the mouse.
func collect_regions(out: Array[PackedVector2Array]) -> void:
	if _fade <= 0.0:
		return
	var r := reach() * 1.25 + 6.0 * ui
	out.append(Shapes.ellipse((position / 2.0).round() * 2.0, r, r, 0.0, 14))


# ---------------------------------------------------------------- Helpers


## Where your cursor is (far away if there's no cursor to ask).
func cursor_at() -> Vector2:
	return cursor.call() if cursor.is_valid() else Vector2(-99999, -99999)


## The active slime's body: [Rect2 bounds, Vector2 velocity, int key] (an
## empty rect if there's no slime to ask). For what only the active slime
## does: a bird that perches on it, slimelings going home.
func slime_body() -> Array:
	var bodies := slime_bodies()
	return bodies[0] if not bodies.is_empty() else [Rect2(), Vector2.ZERO, 0]


## Every slime's body, the active one first (see `obstacles`). For bumping
## into: a toy bounces off whichever slime it hits.
func slime_bodies() -> Array:
	if not obstacles.is_valid():
		return []
	return obstacles.call()


## Whether a circle at `pos` (radius `r`) touches any slime's body.
func touches_a_slime(pos: Vector2, r: float) -> bool:
	var moved := [pos]
	for info: Array in slime_bodies():
		if push_out_of(info[0], pos, r, moved) != Vector2.ZERO:
			return true
	return false


## Pushes a circle at `pos` (radius `r`) out of the slime's body, treated as
## an ellipse. Returns the outward normal if they touched, else ZERO; `pos` is
## given back moved in `out_pos`[0].
static func push_out_of(box: Rect2, pos: Vector2, r: float, out_pos: Array) -> Vector2:
	out_pos[0] = pos
	if not box.has_area():
		return Vector2.ZERO
	var half := box.size * 0.5
	var c := box.get_center()
	var d := pos - c
	var rx := half.x + r
	var ry := half.y + r
	var k := Vector2(d.x / rx, d.y / ry)
	if k.length() >= 1.0:
		return Vector2.ZERO
	var n := Vector2(d.x / (rx * rx), d.y / (ry * ry)).normalized()
	if n == Vector2.ZERO:
		n = Vector2.UP
	out_pos[0] = c + (k.normalized() if k != Vector2.ZERO else Vector2.UP) * Vector2(rx, ry)
	return n
