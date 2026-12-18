class_name Leaves
extends Toy
## A heap of autumn leaves (the "leaves" game). They flutter down, settle on
## the floor and stack up into piles that slump when they get too steep.
## The slime bulldozes them into a pile as it slides along the floor, then
## dives in and they go flying. You can kick them up too: swish your cursor
## through them, or click the pile. A kite's breeze blows them about, and
## some land on the slime's head for a while. Slimelings dive in and peek
## out (hide_kid(), and their game, KidPlay).
##
## One toy holds all the leaves; each is drawn on its own. The floor is cut
## into bins: a resting leaf sits in a bin at a level (0 on the floor), and
## the pile's shape is how many leaves each bin holds.

const BIN := 8.0  # Width of a bin (pixels at ui 1).
const THICK := 3.0  # How much a leaf adds to a pile's height.
const SLOPE := 3  # A bin may stand this many leaves above its neighbour.
const FALL := 95.0  # How fast a leaf drifts down in still air.
const FLUTTER := 45.0  # How far it swings from side to side as it falls.
const DRAG := 2.4  # How fast the air takes over a leaf's motion (per second).
const SIZE := 8.0  # Half a leaf's length.
const KICK_SPEED := 520.0  # Your cursor kicks leaves up when it's this fast.
const MAX_ON_SLIME := 8  # Most leaves that sit on the slime's head at once.
const COLORS: Array[Color] = [
	Color(0.93, 0.55, 0.18), Color(0.85, 0.3, 0.15), Color(0.96, 0.78, 0.26),
	Color(0.68, 0.4, 0.2), Color(0.9, 0.42, 0.14),
]

enum State { AIR, REST, ON_SLIME }


class Leaf:
	var p := Vector2.ZERO  # Where it is (window pixels).
	var v := Vector2.ZERO
	var state := State.AIR
	var rot := 0.0
	var spin := 0.0
	var phase := 0.0  # Its flutter.
	var size := 1.0
	var col := Color.ORANGE
	var bin := 0
	var level := 0
	var ox := 0.0  # Where it lies across its bin (pixels).
	var stick := Vector2.ZERO  # Where it sits on the slime (a share of its size).
	var on := 0  # Which slime it sits on (its key, Toy.obstacles).
	var timer := 0.0  # Seconds before it slides off the slime; before it falls.
	var waiting := false  # Not out yet (a shower comes down bit by bit).


var leaves: Array[Leaf] = []
## How many leaves the last big crunch sent flying.
var last_burst := 0

var _bins := PackedInt32Array()
var _bins_for := Rect2()  # The world (and ui) the bins were cut for.
var _bins_ui := 0.0
var _cursor_prev := Vector2.INF
var _cursor_vel := Vector2.ZERO
var _kites: Array[Kite] = []
var _shape := PackedVector2Array()  # A leaf's outline, at size 1.
## Draws the leaves in the air and on the slime's head, in front of the
## slime (the ones lying on the floor are behind it).
var _front := Node2D.new()


func _init() -> void:
	kind = "leaves"
	z_index = -1  # On the desktop, behind the slime.
	grabbable = false
	lifetime = 45.0
	play_limit = 150.0
	_front.z_as_relative = false
	_front.z_index = 0
	_front.draw.connect(func() -> void: _draw_leaves(_front, true))
	add_child(_front)
	var n := 8
	for i in n + 1:  # Top edge, stem to tip.
		var k := float(i) / n
		_shape.append(Vector2(-1.0 + 2.0 * k, -0.55 * pow(sin(PI * k), 0.8) * (1.0 - 0.25 * k)))
	for i in range(n - 1, 0, -1):  # And back along the bottom.
		var k := float(i) / n
		_shape.append(Vector2(-1.0 + 2.0 * k, 0.55 * pow(sin(PI * k), 0.8) * (1.0 - 0.25 * k)))


## Brings out `count` leaves over `span` pixels around `x`, falling from
## `height` pixels above the floor, a few at a time over `over` seconds.
func shower(x: float, span: float, count: int, height: float, over: float) -> void:
	for i in count:
		var l := Leaf.new()
		var lx := clampf(x + randf_range(-0.5, 0.5) * span, world.position.x + 10.0 * ui, world.end.x - 10.0 * ui)
		l.p = Vector2(lx, world.end.y - height * randf_range(0.75, 1.15))
		l.v = Vector2(randf_range(-20.0, 20.0), FALL * 0.5) * ui
		l.phase = randf() * TAU
		l.rot = randf() * TAU
		l.size = randf_range(0.8, 1.2)
		l.col = COLORS.pick_random().lerp(Color(0.5, 0.3, 0.15), randf() * 0.2)
		l.timer = randf() * over
		l.waiting = l.timer > 0.0
		leaves.append(l)
	position = Vector2(x, world.end.y)
	touched()


## How many leaves are still coming down (or not out yet).
func falling() -> int:
	var n := 0
	for l in leaves:
		if l.state == State.AIR or l.waiting:
			n += 1
	return n


## How many resting leaves lie further than `beyond` pixels from `x`, on
## `side` (-1 left, 1 right).
func stray(x: float, side: float, beyond: float) -> int:
	var n := 0
	for l in leaves:
		if l.state == State.REST and (l.p.x - x) * side > beyond:
			n += 1
	return n


## The furthest resting leaf from `x` on `side`, or `x` if there are none.
func furthest(x: float, side: float) -> float:
	var far := x
	for l in leaves:
		if l.state == State.REST and (l.p.x - far) * side > 0.0:
			far = l.p.x
	return far


## How tall the pile is at `x` (pixels).
func height_at(x: float) -> float:
	_check_bins()
	return _bins[_bin_of(x)] * THICK * ui


## The highest point of the piles within `half` pixels of `x` (pixels).
func peak_near(x: float, half: float) -> float:
	_check_bins()
	var top := 0
	for b in range(_bin_of(x - half), _bin_of(x + half) + 1):
		top = maxi(top, _bins[b])
	return top * THICK * ui


## Something landed on the leaves at `at`, falling at `impact`
## pixels/second: a big landing sends them flying, a little one stirs a few.
## A slimeling thrown down hard into a pile hides in it.
func landed_on(at: Vector2, impact: float, by: Toy) -> Vector2:
	_crunch(at.x, impact, 0.0)
	var kid := by as Slimeling
	if kid != null and impact > 540.0 and height_at(at.x) > 4.0 * ui and not kid.hiding():
		hide_kid(kid, at)
	return Vector2.ZERO


## The top of the tallest pile: (x, its height in pixels).
func tallest() -> Vector2:
	var best := Vector2(world.get_center().x, 0.0)
	var x := world.position.x + 30.0 * ui
	while x < world.end.x - 30.0 * ui:
		var h := height_at(x)
		if h > best.y + 0.5:
			best = Vector2(x, h)
		x += 12.0 * ui
	return best


## A slimeling dived in at `at`: it hides in the pile, peeking out, then
## pops out in a burst of leaves.
func hide_kid(kid: Slimeling, at: Vector2) -> void:
	_crunch(at.x, 560.0, 0.0)  # They fly up a little and settle round it.
	var top := func(x: float) -> float: return world.end.y - maxf(height_at(x), 12.0 * ui)
	var burst := func(where: Vector2) -> void: _crunch(where.x, 950.0, 0.0)
	kid.hide_in(top, randf_range(1.8, 3.2), COLORS, burst)


func kid_game(kid: Slimeling) -> KidGame:
	return KidPlay.new(self, kid)


## A slimeling's game (kid_game.gd): it backs up for a run-up, dives into the
## tallest pile (hide_kid()), and pops out again; once or twice.
class KidPlay extends KidGame:
	var diving := false
	var dives := 0
	var was_hiding := false

	func weight() -> float:
		return 1.0 if (toy as Leaves).tallest().y > 12.0 * toy.ui else 0.0

	func ok() -> bool:
		return super() and (kid.hiding() or (toy as Leaves).tallest().y > 8.0 * toy.ui)

	func next_move() -> void:
		var u := toy.ui
		var peak := (toy as Leaves).tallest()
		var dx := peak.x - kid.position.x
		if absf(dx) < 45.0 * u:
			kid.hop_to(kid.position.x - signf(dx if dx != 0.0 else 1.0) * 70.0 * u)  # Backs up for a run-up.
		elif absf(dx) < 150.0 * u:
			kid.leap_onto(Vector2(peak.x, kid.world.end.y), 85.0 * u)  # Dive!
			diving = true
			kid.wait(0.6)
		else:
			kid.hop_to(peak.x)

	func tick(_delta: float) -> void:
		var hiding := kid.hiding()
		if was_hiding and not hiding:
			dives += 1
			if dives >= 2 or randf() < 0.4:
				done = true
		was_hiding = hiding

	func landed(at: Vector2, _speed: float, bounce: Vector2) -> Vector2:
		var l := toy as Leaves
		if diving:
			diving = false
			if not kid.hiding() and l.height_at(at.x) > 4.0 * l.ui:
				l.hide_kid(kid, at)
		return bounce


func click(at: Vector2) -> void:
	_crunch(at.x, 900.0, 0.0)
	happened.emit(&"crunch", at, last_burst)


## Sends the leaves near `x` flying (or stirs them, for a soft `impact`).
func _crunch(x: float, impact: float, push: float) -> void:
	if impact < 150.0:
		return
	var big := impact > 650.0
	var span := lerpf(24.0, 95.0, clampf((impact - 150.0) / 1000.0, 0.0, 1.0)) * ui
	var n := 0
	for l in leaves:
		if l.state != State.REST:
			continue
		var dx := l.p.x - x
		if absf(dx) > span:
			continue
		var near := 1.0 - absf(dx) / span
		if not big and randf() > 0.35 + 0.4 * near:
			continue
		var up := impact * (0.45 + 0.35 * near) * randf_range(0.7, 1.15) if big else randf_range(60.0, 150.0)
		var out := signf(dx) if dx != 0.0 else randf_range(-1.0, 1.0)
		l.state = State.AIR
		l.v = Vector2(out * randf_range(40.0, 260.0) * (0.4 + near) + push, -up) * ui
		l.spin = randf_range(-12.0, 12.0)
		n += 1
	if big:
		last_burst = n
	if n > 0:
		touched()
		if big:
			happened.emit(&"crunch", Vector2(x, world.end.y - 10.0 * ui), n)


# ---------------------------------------------------------------- Motion


func tick(delta: float) -> void:
	_check_bins()
	var box := get_parent() as Toybox
	_kites.clear()
	if box != null:
		for k: Toy in box.all("kite"):
			if (k as Kite).is_flying():
				_kites.append(k)
	var c := cursor_at()
	if _cursor_prev != Vector2.INF and delta > 0.0:
		_cursor_vel = _cursor_vel.lerp((c - _cursor_prev) / delta, 0.5)
	_cursor_prev = c
	var swish := _cursor_vel.length() > KICK_SPEED * ui
	var bodies := slime_bodies()
	var floor_y := world.end.y
	for body: Array in bodies:
		_rake(body[0], body[1])
	for l in leaves:
		if l.waiting:
			l.timer -= delta
			l.waiting = l.timer > 0.0
			continue
		match l.state:
			State.AIR:
				_fly(l, delta, bodies, floor_y)
			State.ON_SLIME:
				_ride(l, delta, _body_of(bodies, l.on))
			State.REST:
				if _kites:
					_blown_off(l, delta)
		if swish and l.state != State.ON_SLIME and l.p.distance_to(c) < 28.0 * ui:
			_kicked(l, _cursor_vel * randf_range(0.35, 0.6) + Vector2(0.0, -randf_range(80.0, 200.0) * ui))
			touched(true)
	_settle(delta)
	_tidy_up()
	_front.queue_redraw()


func _on_slime() -> int:
	var n := 0
	for l in leaves:
		if l.state == State.ON_SLIME:
			n += 1
	return n


func _wind(p: Vector2) -> Vector2:
	var w := Vector2.ZERO
	for k in _kites:
		w += k.wind_at(p)
	return w


## The body in `bodies` of the slime with `key` ([Rect2(), ZERO, key] if it
## isn't out any more).
static func _body_of(bodies: Array, key: int) -> Array:
	for body: Array in bodies:
		if body[2] == key:
			return body
	return [Rect2(), Vector2.ZERO, key]


func _fly(l: Leaf, delta: float, bodies: Array, floor_y: float) -> void:
	l.phase += delta * randf_range(2.6, 3.4)
	var want := Vector2(_wind(l.p).x + sin(l.phase) * FLUTTER * ui, FALL * ui * (1.0 + 0.25 * cos(l.phase * 2.0)))
	l.v = l.v.lerp(want, 1.0 - exp(-DRAG * delta))
	if l.v.y < 0.0:
		l.v.y += 600.0 * ui * delta  # A kicked leaf soon turns back down.
	l.p += l.v * delta
	l.spin = lerpf(l.spin, cos(l.phase) * 2.5, 1.0 - exp(-2.0 * delta))
	l.rot += l.spin * delta
	l.p.x = clampf(l.p.x, world.position.x + 4.0 * ui, world.end.x - 4.0 * ui)
	if l.p.y < world.position.y - 60.0 * ui:
		l.v.y = maxf(l.v.y, 0.0)
	# Onto a slime?
	for body: Array in bodies:
		var rect: Rect2 = body[0]
		var bvel: Vector2 = body[1]
		if not rect.has_area():
			continue
		var out := [l.p]
		var n := push_out_of(rect, l.p, 2.0 * ui, out)
		if n != Vector2.ZERO:
			if n.y < -0.55 and bvel.length() < 160.0 * ui and l.v.y > 0.0 and randf() < 0.6 and _on_slime() < MAX_ON_SLIME:
				l.state = State.ON_SLIME
				l.on = body[2]
				l.stick = (out[0] - rect.get_center()) / (rect.size * 0.5)
				l.timer = randf_range(2.0, 6.0)
				return
			l.p = out[0]
			l.v = l.v.slide(n) + n * 30.0 * ui + bvel * 0.6
	# Onto the floor (or the pile)?
	var b := _bin_of(l.p.x)
	var top := floor_y - _bins[b] * THICK * ui
	if l.p.y >= top - 1.0 * ui and l.v.y >= 0.0:
		_land(l, b)


func _land(l: Leaf, b: int) -> void:
	l.state = State.REST
	l.bin = b
	l.level = _bins[b]
	_bins[b] += 1
	l.ox = clampf(l.p.x - _bin_x(b), -BIN * 0.6 * ui, BIN * 0.6 * ui)
	l.v = Vector2.ZERO
	l.spin = 0.0
	l.rot = wrapf(l.rot, -PI, PI)


## Sitting on a slime's head (`body`): along for the ride, until it slides
## off.
func _ride(l: Leaf, delta: float, body: Array) -> void:
	var rect: Rect2 = body[0]
	var bvel: Vector2 = body[1]
	l.timer -= delta
	if not rect.has_area() or l.timer <= 0.0 or bvel.length() > 420.0 * ui:
		l.state = State.AIR
		l.v = bvel * 0.5 + Vector2(randf_range(-60.0, 60.0), -40.0) * ui
		return
	l.p = rect.get_center() + l.stick * rect.size * 0.5
	l.rot = lerp_angle(l.rot, atan2(l.stick.y, l.stick.x) + PI * 0.5, 1.0 - exp(-6.0 * delta))


## A strong breeze lifts the leaves off the top of a pile.
func _blown_off(l: Leaf, delta: float) -> void:
	if l.level < _bins[l.bin] - 1:
		return  # Buried.
	var w := _wind(l.p)
	var chance := clampf((absf(w.x) - 35.0 * ui) / (150.0 * ui), 0.0, 0.6)
	if randf() < chance * delta:
		_kicked(l, Vector2(w.x * 0.8, -randf_range(60.0, 160.0) * ui))


func _kicked(l: Leaf, v: Vector2) -> void:
	l.state = State.AIR
	l.v = v.limit_length(900.0 * ui)
	l.spin = randf_range(-10.0, 10.0)


## The slime sliding along the floor pushes the leaves in front of it, like
## a bulldozer (and kicks some up if it's quick).
func _rake(rect: Rect2, bvel: Vector2) -> void:
	if not rect.has_area() or rect.end.y < world.end.y - 8.0 * ui or absf(bvel.x) < 25.0 * ui:
		return
	var dir := signf(bvel.x)
	var lo := rect.position.x + rect.size.x * 0.15
	var hi := rect.end.x - rect.size.x * 0.15
	var front := rect.end.x if dir > 0.0 else rect.position.x
	var pushed := false
	for l in leaves:
		if l.state != State.REST or l.p.x < lo or l.p.x > hi:
			continue
		pushed = true
		if absf(bvel.x) > 260.0 * ui and randf() < 0.08:
			_kicked(l, Vector2(bvel.x * randf_range(0.8, 1.3), -randf_range(80.0, 200.0) * ui))
			continue
		var to := _bin_of(front + dir * randf_range(1.0, 7.0) * ui)
		l.bin = to
		l.level = 1 << 20  # On top: _settle() puts it in its place.
		l.ox = randf_range(-0.5, 0.5) * BIN * ui
	if pushed:
		touched()


## Packs each bin's leaves down (no gaps), lets steep piles slump, and slides
## each leaf toward where it lies.
func _settle(delta: float) -> void:
	var stacks := {}
	for l in leaves:
		if l.state == State.REST:
			if not stacks.has(l.bin):
				stacks[l.bin] = []
			stacks[l.bin].append(l)
	_bins.fill(0)
	for b: int in stacks:
		var st: Array = stacks[b]
		st.sort_custom(func(a: Leaf, c: Leaf) -> bool: return a.level < c.level)
		for i in st.size():
			st[i].level = i
		_bins[b] = st.size()
	# Too steep: the top leaf slides down onto the lower side.
	for b: int in stacks.keys():
		var st: Array = stacks[b]
		if st.is_empty():
			continue
		var h := _bins[b]
		var left := _bins[b - 1] if b > 0 else 1 << 20
		var right := _bins[b + 1] if b < _bins.size() - 1 else 1 << 20
		var to := -1
		if h - left > SLOPE and h - right > SLOPE:
			to = b - 1 if randf() < 0.5 else b + 1
		elif h - left > SLOPE:
			to = b - 1
		elif h - right > SLOPE:
			to = b + 1
		if to < 0:
			continue
		var l: Leaf = st.pop_back()
		_bins[b] -= 1
		l.bin = to
		l.level = _bins[to]
		_bins[to] += 1
		l.ox = randf_range(-0.5, 0.5) * BIN * ui
		if stacks.has(to):
			stacks[to].append(l)
	var floor_y := world.end.y
	var k := 1.0 - exp(-10.0 * delta)
	for l in leaves:
		if l.state == State.REST:
			var at := Vector2(_bin_x(l.bin) + l.ox, floor_y - (l.level + 0.5) * THICK * ui)
			l.p = l.p.lerp(at, k)
			l.rot = lerp_angle(l.rot, 0.35 * sin(l.phase * 7.0), k * 0.5)


## Keeps `position` (where the toy counts as being) at the middle of the
## leaves.
func _tidy_up() -> void:
	var sum := 0.0
	var n := 0
	for l in leaves:
		if not l.waiting:
			sum += l.p.x
			n += 1
	if n > 0:
		position = Vector2(sum / n, world.end.y)


func _check_bins() -> void:
	if _bins_for == world and _bins_ui == ui and not _bins.is_empty():
		return
	_bins_for = world
	_bins_ui = ui
	_bins.resize(maxi(1, ceili(world.size.x / (BIN * ui)) + 1))
	_bins.fill(0)
	for l in leaves:  # Restacks what was resting, lowest first.
		if l.state == State.REST:
			l.state = State.AIR
			l.v = Vector2.ZERO


func _bin_of(x: float) -> int:
	return clampi(int((x - world.position.x) / (BIN * ui)), 0, _bins.size() - 1)


func _bin_x(b: int) -> float:
	return world.position.x + (b + 0.5) * BIN * ui


func shifted(offset: Vector2) -> void:
	for l in leaves:
		l.p += offset
	_cursor_prev = Vector2.INF


func is_busy() -> bool:
	for l in leaves:
		if l.state != State.REST or l.waiting:
			return true
	return false


# ---------------------------------------------------------------- The hand


func hit(p: Vector2, slop: float) -> bool:
	if _bins.is_empty():
		return false
	var b := _bin_of(p.x)
	var top := 0
	for i in range(maxi(b - 1, 0), mini(b + 2, _bins.size())):
		top = maxi(top, _bins[i])
	if top == 0:
		return false
	return p.y >= world.end.y - (top * THICK + 10.0) * ui - slop and p.y <= world.end.y + slop


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if gone or _bins.is_empty():
		return
	var start := -1
	var top := 0
	for b in _bins.size() + 1:
		var h := _bins[b] if b < _bins.size() else 0
		if h > 0:
			if start < 0:
				start = b
				top = 0
			top = maxi(top, h)
		elif start >= 0:
			var x0 := world.position.x + start * BIN * ui
			var x1 := world.position.x + b * BIN * ui
			var y0 := world.end.y - (top * THICK + 8.0) * ui
			out.append(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, world.end.y), Vector2(x0, world.end.y)]))
			start = -1


# ---------------------------------------------------------------- Drawing


func _draw() -> void:
	_draw_leaves(self, false)


## Draws the leaves on `canvas`: those in front of the slime (`front`), or
## those lying behind it.
func _draw_leaves(canvas: CanvasItem, front: bool) -> void:
	var a := alpha()
	if a <= 0.0:
		return
	for l in leaves:
		if l.waiting or (l.state != State.REST) != front:
			continue
		var flat := 0.6 if l.state == State.REST else maxf(0.25, absf(cos(l.phase * 0.7)))
		var s := SIZE * ui * l.size
		canvas.draw_set_transform(l.p - position, l.rot, Vector2(s, s * flat))
		var col := l.col
		col.a *= a
		canvas.draw_colored_polygon(_shape, col)
		var dark := col.darkened(0.35)
		canvas.draw_polyline(_shape + PackedVector2Array([_shape[0]]), dark, -1.0)
		canvas.draw_line(Vector2(-1.25, 0.0), Vector2(0.85, 0.0), dark, -1.0)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
