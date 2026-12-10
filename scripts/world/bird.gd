class_name Bird
extends Toy
## A little bird that comes to visit. It flies in and lands on the floor a
## little way off, then hops about, pecks and sings. The longer the slime
## keeps still, the more it trusts it (`trust`), hopping closer, until it
## flies up and perches on its head for a while. Crumbs (the slime eating a
## snack) bring it hopping over to peck. A fast-moving cursor nearby, or the
## slime jumping about, frightens it away (`scared`). Clicking it makes it
## chirp. Its position is where its feet are.
##
## It tells the app (Toy.happened): "chirp" (it sang, at its beak).

enum Mode { FLY, GROUND, HEAD, LEAVE }

const SPEED := 190.0  # Flying, pixels/second.
const HOP_TIME := 0.18
const SCARE_SPEED := 1500.0  # A cursor moving faster than this nearby frightens it.
## Back, wing, breast, belly colours: a robin, a blue tit, a sparrow.
const PLUMAGE := [
	[Color(0.56, 0.44, 0.34), Color(0.46, 0.35, 0.26), Color(0.96, 0.52, 0.26), Color(0.97, 0.93, 0.86)],
	[Color(0.5, 0.66, 0.42), Color(0.33, 0.52, 0.92), Color(1.0, 0.86, 0.3), Color(1.0, 0.95, 0.75)],
	[Color(0.62, 0.47, 0.32), Color(0.44, 0.31, 0.21), Color(0.86, 0.8, 0.7), Color(0.93, 0.9, 0.84)],
]

var mode := Mode.FLY
var vel := Vector2.ZERO
var facing := 1.0
## How much it trusts the slime, 0-1: at 1 it flies up onto its head.
var trust := 0.0
## How fast trust grows while the slime keeps still (per second). Set by the
## slime's activity.
var trust_rate := 0.1
## Where it can perch on the slime (returns the top of its head), while the
## slime is watching it.
var perch := Callable()
## It flew off frightened.
var scared := false
## Seconds until it decides to fly off on its own.
var stay := 40.0

var _plumage := 0
var _goal := Vector2.ZERO
var _to_head := false
var _flap := 0.0
var _act_t := 0.6  # Seconds until it does something else, on the ground.
var _hop_t := 0.0
var _hop_from := Vector2.ZERO
var _hop_to := Vector2.ZERO
var _peck_t := 0.0
var _head_t := 0.0  # Seconds left on the slime's head.
var _crumb_x := 0.0
var _crumb_t := 0.0  # Seconds left pecking at crumbs.
var _last_cursor := Vector2.ZERO
var _sang := false


func _init() -> void:
	kind = "bird"
	grabbable = false
	lifetime = 120.0
	play_limit = 150.0
	_plumage = randi() % PLUMAGE.size()


func reach() -> float:
	return 12.0 * ui


## The middle of its body (its position is its feet).
func middle() -> Vector2:
	return position + Vector2(0.0, -10.0 * ui)


## Its head, to look at.
func head() -> Vector2:
	return position + Vector2(facing * 6.5 * ui, -15.0 * ui)


func hit(p: Vector2, slop: float) -> bool:
	return middle().distance_to(p) <= reach() * 1.3 + slop


## Flies in from `from` to land on the floor at `x`.
func arrive(from: Vector2, x: float) -> void:
	position = from
	_fly_to(Vector2(x, world.end.y), false)


## Flies away (frightened or not).
func leave(frightened: bool) -> void:
	if mode == Mode.LEAVE:
		return
	mode = Mode.LEAVE
	scared = frightened
	var box: Rect2 = slime_body()[0]
	var away := signf(position.x - box.get_center().x) if box.has_area() else facing
	if away == 0.0:
		away = facing
	facing = away
	vel = Vector2(away * 120.0, -260.0) * ui


## Crumbs fell at `at`: it hops (or flies) over for a peck.
func crumbs(at: Vector2) -> void:
	if mode == Mode.LEAVE or absf(at.x - position.x) > 400.0 * ui:
		return
	# The ones that fell just in front of the slime, on this side of it.
	var box: Rect2 = slime_body()[0]
	_crumb_x = at.x
	if box.has_area() and absf(at.x - box.get_center().x) < box.size.x * 0.5 + 10.0 * ui:
		var side := signf(position.x - box.get_center().x) if position.x != box.get_center().x else 1.0
		_crumb_x = box.get_center().x + side * (box.size.x * 0.5 + randf_range(8.0, 16.0) * ui)
	_crumb_x = clampf(_crumb_x, world.position.x + 12.0 * ui, world.end.x - 12.0 * ui)
	_crumb_t = 4.0
	trust = minf(trust + 0.35, 0.95)
	if mode == Mode.HEAD:
		_fly_to(Vector2(_crumb_x, world.end.y), false)


func click(_at: Vector2) -> void:
	_chirp()
	if mode == Mode.GROUND and _hop_t <= 0.0:
		_hop(position.x)  # A startled little jump on the spot.


func tick(delta: float) -> void:
	_flap += delta * TAU * (9.0 if mode == Mode.FLY or mode == Mode.LEAVE else 0.0)
	if mode == Mode.LEAVE:
		_fly_off(delta)
		return
	if gone:
		leave(false)
		return
	_watch_out(delta)
	if mode == Mode.LEAVE:
		return
	stay -= delta
	if stay <= 0.0 and mode != Mode.FLY:
		leave(false)
		return
	match mode:
		Mode.FLY:
			_fly(delta)
		Mode.GROUND:
			_on_ground(delta)
		Mode.HEAD:
			_on_head(delta)


## Frightened by a fast cursor nearby, or the slime leaping about.
func _watch_out(delta: float) -> void:
	var c := cursor_at()
	var moved := c.distance_to(_last_cursor)
	var speed := moved / maxf(delta, 0.001)
	# (A jump of hundreds of pixels in one frame is the cursor coming back
	# onto the screen, not a swipe.)
	if _last_cursor != Vector2.ZERO and moved < 250.0 * ui and middle().distance_to(c) < 150.0 * ui and speed > SCARE_SPEED * ui:
		leave(true)
	_last_cursor = c
	var info := slime_body()
	var box: Rect2 = info[0]
	var v: Vector2 = info[1]
	if not box.has_area():
		return
	if mode == Mode.HEAD and v.length() > 260.0 * ui:
		leave(true)  # Whoa!
	elif mode == Mode.GROUND and box.grow(50.0 * ui).has_point(position) and v.length() > 450.0 * ui:
		leave(true)
	elif v.length() < 40.0 * ui and mode == Mode.GROUND:
		trust = minf(trust + trust_rate * delta, 1.0)  # It's keeping so still...


func _fly_to(goal: Vector2, to_head: bool) -> void:
	mode = Mode.FLY
	_goal = goal
	_to_head = to_head
	_hop_t = 0.0
	_peck_t = 0.0


func _fly(delta: float) -> void:
	if _to_head:
		if not perch.is_valid():
			_fly_to(Vector2(position.x, world.end.y), false)
			return
		_goal = perch.call()
	var to := _goal - position
	var dist := to.length()
	var want := to / maxf(dist, 0.001) * minf(SPEED * ui, dist * 5.0 + 30.0 * ui)
	vel = vel.lerp(want, 1.0 - exp(-6.0 * delta))
	position += vel * delta
	if absf(vel.x) > 8.0 * ui:
		facing = signf(vel.x)
	if dist < 3.0 * ui:
		position = _goal
		vel = Vector2.ZERO
		if _to_head:
			mode = Mode.HEAD
			_head_t = randf_range(8.0, 14.0)
		else:
			mode = Mode.GROUND
			position.y = world.end.y
		_act_t = randf_range(0.3, 0.8)


func _fly_off(delta: float) -> void:
	vel = vel.lerp(Vector2(facing * 230.0, -170.0) * ui, 1.0 - exp(-2.0 * delta))
	position += vel * delta
	if not world.grow(40.0 * ui).has_point(position):
		queue_free()


func _on_ground(delta: float) -> void:
	position.y = world.end.y
	if _hop_t > 0.0:
		_hop_t -= delta
		var k := 1.0 - maxf(_hop_t, 0.0) / HOP_TIME
		position.x = lerpf(_hop_from.x, _hop_to.x, k)
		position.y = world.end.y - sin(k * PI) * 6.0 * ui
		return
	if _peck_t > 0.0:
		_peck_t -= delta
		return
	_act_t -= delta
	if _act_t > 0.0:
		return
	_act_t = randf_range(0.25, 1.0)
	if _crumb_t > 0.0:
		# Crumbs! Hop over and peck at them.
		_crumb_t -= _act_t
		if absf(_crumb_x - position.x) > 6.0 * ui:
			_hop(position.x + clampf(_crumb_x - position.x, -18.0 * ui, 18.0 * ui))
			_act_t = 0.05
		else:
			_peck()
		return
	if trust >= 1.0 and perch.is_valid():
		trust = 0.0
		_fly_to(perch.call(), true)  # Up onto its head!
		return
	var box: Rect2 = slime_body()[0]
	var r := randf()
	if r < 0.4:
		_peck()
	elif r < 0.75:
		# A hop or two, closer to the slime the more it trusts it.
		var side := 1.0 if randf() < 0.5 else -1.0
		if box.has_area():
			var gap := absf(position.x - box.get_center().x) - box.size.x * 0.5
			var want := lerpf(140.0, 25.0, trust) * ui
			side = signf(box.get_center().x - position.x) * (1.0 if gap > want else -1.0)
			if randf() < 0.25:
				side = -side
		_hop(position.x + side * randf_range(8.0, 16.0) * ui)
	elif r < 0.88:
		facing = -facing  # Looks the other way.
	else:
		_chirp()


func _on_head(delta: float) -> void:
	if not perch.is_valid():
		_fly_to(Vector2(position.x + facing * 40.0 * ui, world.end.y), false)
		return
	position = position.lerp(perch.call(), 1.0 - exp(-25.0 * delta))
	if _peck_t > 0.0:
		_peck_t -= delta
	_head_t -= delta
	if _head_t <= 0.0:
		# Back down to the floor, beside it.
		var box: Rect2 = slime_body()[0]
		var side := facing
		_fly_to(Vector2(box.get_center().x + side * (box.size.x * 0.5 + randf_range(30.0, 70.0) * ui), world.end.y), false)
		return
	_act_t -= delta
	if _act_t <= 0.0:
		_act_t = randf_range(0.6, 1.6)
		var r := randf()
		if r < 0.35:
			_chirp()  # It sings more up here.
		elif r < 0.6:
			facing = -facing
		elif r < 0.8:
			_peck_t = 0.3


func _hop(x: float) -> void:
	_hop_from = position
	_hop_to = Vector2(clampf(x, world.position.x + 12.0 * ui, world.end.x - 12.0 * ui), world.end.y)
	_hop_t = HOP_TIME
	if absf(_hop_to.x - position.x) > 1.0:
		facing = signf(_hop_to.x - position.x)


func _peck() -> void:
	_peck_t = randf_range(0.25, 0.4)


func _chirp() -> void:
	happened.emit(&"chirp", head() + Vector2(facing * 6.0 * ui, -4.0 * ui), 0.0)


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if alpha() <= 0.0:
		return
	var r := reach() * 1.25 + 6.0 * ui
	out.append(Shapes.ellipse((middle() / 2.0).round() * 2.0, r, r, 0.0, 14))


func _draw() -> void:
	var a := alpha()
	var k := ui
	var col: Array = PLUMAGE[_plumage]
	var back := Color(col[0], a)
	var wing := Color(col[1], a)
	var breast := Color(col[2], a)
	var belly := Color(col[3], a)
	var ink := Color(0.22, 0.17, 0.14, a)
	var flying := mode == Mode.FLY or mode == Mode.LEAVE
	# Pecking tips it forward over its feet.
	var tip := 0.0
	if _peck_t > 0.0:
		tip = sin(clampf(_peck_t / 0.3, 0.0, 1.0) * PI) * 0.7
	if flying:
		tip = clampf(vel.y / (SPEED * ui), -0.4, 0.4) * 0.5
	draw_set_transform(Vector2.ZERO, tip * facing, Vector2(facing, 1.0))
	if not flying:
		for x: float in [-1.5, 1.8]:
			draw_line(Vector2(x, -4.0) * k, Vector2(x + 0.8, 0.0) * k, ink, maxf(1.0, 0.9 * k), true)
	# Tail.
	draw_colored_polygon(PackedVector2Array([Vector2(-5.0, -9.0) * k, Vector2(-14.5, -14.5) * k, Vector2(-15.5, -10.5) * k, Vector2(-5.5, -6.0) * k]), ink)
	draw_colored_polygon(PackedVector2Array([Vector2(-5.5, -8.8) * k, Vector2(-13.8, -13.4) * k, Vector2(-14.5, -11.0) * k, Vector2(-6.0, -6.8) * k]), wing)
	# Body and head, outlined.
	draw_colored_polygon(Shapes.ellipse(Vector2(0.0, -9.0) * k, 9.3 * k, 7.6 * k, -0.15, 18), ink)
	draw_circle(Vector2(6.5, -15.0) * k, 6.3 * k, ink)
	draw_colored_polygon(Shapes.ellipse(Vector2(0.0, -9.0) * k, 8.3 * k, 6.6 * k, -0.15, 18), back)
	draw_colored_polygon(Shapes.ellipse(Vector2(1.5, -6.0) * k, 6.5 * k, 3.6 * k, -0.1, 14), belly)
	draw_circle(Vector2(6.5, -15.0) * k, 5.3 * k, back)
	draw_colored_polygon(Shapes.ellipse(Vector2(5.0, -9.5) * k, 4.2 * k, 4.6 * k, 0.2, 14), breast)
	draw_colored_polygon(Shapes.ellipse(Vector2(8.5, -12.5) * k, 3.0 * k, 3.2 * k, 0.0, 12), breast)
	# Beak and eye.
	draw_colored_polygon(PackedVector2Array([Vector2(11.0, -16.6) * k, Vector2(15.2, -15.0) * k, Vector2(11.0, -13.8) * k]), Color(0.32, 0.26, 0.2, a))
	draw_circle(Vector2(8.6, -16.3) * k, 1.3 * k, Color(0.08, 0.06, 0.06, a))
	draw_circle(Vector2(9.0, -16.8) * k, 0.45 * k, Color(1, 1, 1, 0.9 * a))
	# The wing: folded along its side, or beating.
	if flying:
		var turn := -0.3 + sin(_flap) * 1.0
		var pts := PackedVector2Array()
		for p: Vector2 in [Vector2(2.0, 0.0), Vector2(-3.0, -3.0), Vector2(-11.0, -3.0), Vector2(-9.0, 0.5), Vector2(-4.0, 2.0)]:
			pts.append((Vector2(1.0, -11.0) + p.rotated(turn)) * k)
		draw_colored_polygon(pts, wing)
		draw_polyline(pts + PackedVector2Array([pts[0]]), ink, maxf(1.0, 0.9 * k), true)
	else:
		draw_colored_polygon(Shapes.ellipse(Vector2(-1.5, -10.0) * k, 6.5 * k, 3.8 * k, -0.3, 14), ink)
		draw_colored_polygon(Shapes.ellipse(Vector2(-1.5, -10.0) * k, 5.6 * k, 3.0 * k, -0.3, 14), wing)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
