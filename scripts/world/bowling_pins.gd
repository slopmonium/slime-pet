class_name BowlingPins
extends BlockTower
## A row of six bowling pins for the slime's bowling game (bowling.gd in
## activities/). They're a block tower underneath (block_tower.gd): each pin
## is a tall, light block in its rigid-body physics, so a rolled ball (or a
## slime barging through) knocks the front one into the next and down they
## go, and you can pick one up. Seen from the side, the six stand one behind
## the other, running away from the bowler (`dir`).

const COUNT := 6
const PIN := Vector2(13.0, 40.0)  # Pixels at ui 1.
## How wide it is in the physics: a pin stands on a narrow foot, so it tips
## over far more easily than its widest part suggests.
const FOOT := 11.5
const GAP := 33.0  # From one pin to the next (pixels at ui 1).
const TIP := 1.2  # How readily a knocked pin tips over rather than slides.
const WHITE := Color(0.97, 0.96, 0.93)
const STRIPE := Color(0.88, 0.2, 0.25)
## The pin's outline from top to bottom: [height (0 top, 1 bottom), half
## width (share of the widest)].
const PROFILE := [[0.0, 0.25], [0.04, 0.5], [0.1, 0.62], [0.18, 0.55], [0.3, 0.38], [0.42, 0.55], [0.6, 0.95], [0.72, 1.0], [0.86, 0.85], [0.97, 0.62], [1.0, 0.55]]

var dir := 1.0  # Which way the row runs, from the front pin.
var front_x := 0.0  # The front pin.
var _pop := 1.0  # 0-1: popping up after being set up.


func _init() -> void:
	super()
	kind = "bowling"
	lifetime = 60.0
	play_limit = 150.0


func _half_of(_shape: int) -> Vector2:
	return Vector2(FOOT, PIN.y) * 0.5 * ui


func _density() -> float:
	return 0.0007  # Lighter than a block.


## Stands all six up in a row, the front one at `x`, running `d` (1 right,
## -1 left).
func set_up(x: float, d: float) -> void:
	front_x = x
	dir = d
	base_x = -99999.0  # Not a tower: it never rocks as one.
	var h := PIN.y * 0.5 * ui
	for i in COUNT:
		var at := Vector2(x + d * (i * GAP + (randf_range(-4.0, 4.0) if i > 0 else 0.0)) * ui, world.end.y - h - 0.5)
		if i < count():
			var b := _w.boxes[i]
			b.p = at
			b.a = 0.0
			b.v = Vector2.ZERO
			b.w = 0.0
			b.active = true
			_mode[i] = Mode.FREE
		else:
			add_block(at, Vector2.ZERO, Shape.PILLAR)
	_w.forget_contacts()
	_wake()
	_pop = 0.0
	touched()


## Where the row ends (the back pin's x).
func back_x() -> float:
	return front_x + dir * (COUNT - 1) * GAP * ui


## Whether `x` is within the row (with `margin` pixels to spare).
func spans(x: float, margin := 0.0) -> bool:
	var lo := minf(front_x, back_x()) - margin
	var hi := maxf(front_x, back_x()) + margin
	return x >= lo and x <= hi


## How many pins are still standing.
func standing() -> int:
	var n := 0
	for i in count():
		var b := _w.boxes[i]
		if absf(wrapf(b.a, -PI, PI)) < 0.35 and b.p.y > world.end.y - b.h.y - 8.0 * ui and _held != i:
			n += 1
	return n


## Whether they've stopped tumbling.
func settled() -> bool:
	return not is_settling()


## A round toy hits the pins (BlockTower.hit_circle()). A real pin stands
## on a narrow, rounded foot and carries its weight low, so a knock sends it
## tipping over (and a little up), where a block would slide: that's added to
## whichever pins the hit pushed.
func hit_circle(s: ToyPhysics.Solid) -> Array:
	var before: Array[Vector2] = []
	for i in count():
		before.append(_w.boxes[i].v)
	var out := super(s)
	if out.is_empty():
		return out
	for i in count():
		var b := _w.boxes[i]
		var dv := b.v - before[i]
		if dv.length() < 5.0 * ui:
			continue
		b.w += dv.x * TIP / b.h.y
		b.v.y -= absf(dv.x) * 0.15
	return out


func landed_on(_at: Vector2, _impact: float, _by: Toy) -> Vector2:
	return Vector2.ZERO  # Pins don't rock as a tower does (they just fall over).


func tick(delta: float) -> void:
	_pop = minf(1.0, _pop + delta / 0.35)
	super(delta)


func is_busy() -> bool:
	return _pop < 1.0 or super()


func _draw() -> void:
	var al := alpha()
	if al <= 0.0:
		return
	var k := ui
	var ink := Color(0.25, 0.2, 0.3, 0.9 * al)
	var pop := ease(_pop, -2.0)
	for i in count():
		var b := _w.boxes[i]
		var h := Vector2(PIN.x * 0.5 * ui, b.h.y * pop)
		# Popping up from the floor, then standing on it.
		var at := b.p + Vector2(0.0, b.h.y - h.y)
		draw_set_transform(at - position, b.a, Vector2.ONE)
		var outline := _outline(h, 1.4 * k)
		draw_colored_polygon(outline, ink)
		draw_colored_polygon(_outline(h, 0.0), Color(WHITE, al))
		# Two red stripes round its neck.
		for sy: float in [0.2, 0.27]:
			var y := -h.y + sy * h.y * 2.0
			var w := _width_at(sy) * h.x * 0.98
			draw_line(Vector2(-w, y), Vector2(w, y), Color(STRIPE, al), 1.8 * k)
		# Shading down one side, and a shine.
		var shade := PackedVector2Array()
		for p: Array in PROFILE:
			shade.append(Vector2(p[1] * h.x * 0.95, -h.y + p[0] * h.y * 2.0))
		for j in range(PROFILE.size() - 1, -1, -1):
			var p: Array = PROFILE[j]
			shade.append(Vector2(p[1] * h.x * 0.45, -h.y + p[0] * h.y * 2.0))
		draw_colored_polygon(shade, Color(0.78, 0.78, 0.82, 0.5 * al))
		draw_line(Vector2(-h.x * 0.45, h.y * 0.05), Vector2(-h.x * 0.4, h.y * 0.45), Color(1, 1, 1, 0.8 * al), 1.6 * k)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The pin's shape, half size `h`, grown by `grow` pixels.
func _outline(h: Vector2, grow: float) -> PackedVector2Array:
	var right := PackedVector2Array()
	for p: Array in PROFILE:
		right.append(Vector2(p[1] * h.x + grow, -h.y + p[0] * h.y * 2.0 + (-grow if p[0] == 0.0 else (grow if p[0] == 1.0 else 0.0))))
	var pts := PackedVector2Array(right)
	for j in range(right.size() - 1, -1, -1):
		pts.append(Vector2(-right[j].x, right[j].y))
	return pts


static func _width_at(y: float) -> float:
	for j in range(1, PROFILE.size()):
		var a: Array = PROFILE[j - 1]
		var b: Array = PROFILE[j]
		if y <= b[0]:
			return lerpf(a[1], b[1], (y - a[0]) / (b[0] - a[0]))
	return 0.55
