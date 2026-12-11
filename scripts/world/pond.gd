class_name Pond
extends Toy
## A little pond, set into the floor and seen from just above: blue water in
## a ring of pebbles, with reeds at one end. The slime fishes in it
## (fishing.gd in activities/): it holds a rod (drawn here, from `rod`), casts
## its float out onto the water and waits. Nibbles dip the float; a bite
## pulls it right under. Click the float during a bite to strike for it
## (Toy.happened "strike"); click it too early and the fish swims off.
## The pond itself can't be picked up; click the water for a ripple.

enum Float { NONE, CAST, FLOAT, NIBBLE, BITE, REEL }

const WIDTH := 200.0  # Across the water (pixels at ui 1).
const DEPTH := 20.0  # The water's half height, seen from above (pixels at ui 1).
const ROD := Color(0.55, 0.36, 0.2)
const LINE := Color(0.95, 0.95, 0.95, 0.75)
const WATER := Color(0.33, 0.62, 0.92)
const DEEP := Color(0.2, 0.42, 0.78)
const CAST_TIME := 0.6
const REEL_TIME := 0.9

## While the slime holds its rod: returns [hand, tip] (window pixels).
var rod := Callable()
## Which end the reeds grow at (-1 left, 1 right): away from the slime.
var reeds_side := 1.0

var state := Float.NONE
var bob := Vector2.ZERO  # The float (window pixels).
## You clicked the float during a bite: strike! (The fishing game reads it.)
var struck := false
## You clicked the float too early: the fish swam off.
var spooked := false

var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _t := 0.0
var _dip := 0.0  # How far under the float is (0-1).
var _ripples: Array = []  # [middle (local), age]


func _init() -> void:
	kind = "fishing"
	grabbable = false
	z_index = -1  # Set into the floor, behind the slime.
	lifetime = 60.0
	play_limit = 180.0


func half_width() -> float:
	return WIDTH * 0.5 * ui


## The water's middle (window pixels).
func water() -> Vector2:
	return Vector2(position.x, world.end.y - DEPTH * ui - 2.0 * ui)


## Whether `x` is over the water (with `margin` to spare).
func is_over(x: float, margin := 0.0) -> bool:
	return absf(x - position.x) < half_width() - margin


## Casts the float from `from` to land on the water at `x`.
func cast(from: Vector2, x: float) -> void:
	_from = from
	_to = Vector2(clampf(x, position.x - half_width() * 0.8, position.x + half_width() * 0.8), water().y + randf_range(-0.3, 0.4) * DEPTH * ui)
	bob = from
	_t = 0.0
	state = Float.CAST
	struck = false
	spooked = false
	touched()


## A nibble: the float dips and bobs back.
func nibble() -> void:
	if state == Float.FLOAT or state == Float.NIBBLE:
		state = Float.NIBBLE
		_dip = 0.55
		_ripple(bob, 0.6)


## A bite: the float is pulled right under (until it's let go or reeled).
func bite() -> void:
	if state == Float.FLOAT or state == Float.NIBBLE:
		state = Float.BITE
		_t = 0.0
		_ripple(bob, 1.0)
		happened.emit(&"splash", bob, 2.0)


## The fish got away: the float pops back up.
func let_go() -> void:
	if state == Float.BITE:
		state = Float.FLOAT
		_ripple(bob, 0.8)


## Reels the float in toward the near shore (`toward`: the slime's side).
func reel(toward: float) -> void:
	_from = bob
	_to = Vector2(position.x + toward * half_width() * 0.85, water().y)
	_t = 0.0
	state = Float.REEL
	_ripple(bob, 1.0)
	happened.emit(&"splash", bob, 4.0)


## Takes the float out of the water.
func wind_in() -> void:
	state = Float.NONE


func is_reeled() -> bool:
	return state == Float.REEL and _t >= REEL_TIME


func tick(delta: float) -> void:
	_t += delta
	for r: Array in _ripples:
		r[1] += delta
	while not _ripples.is_empty() and _ripples[0][1] > 1.4:
		_ripples.pop_front()
	var calm := 0.0
	match state:
		Float.CAST:
			var k := minf(_t / CAST_TIME, 1.0)
			var arc := -sin(k * PI) * 70.0 * ui
			bob = _from.lerp(_to, k) + Vector2(0.0, arc)
			if k >= 1.0:
				state = Float.FLOAT
				_ripple(_to, 1.0)
				happened.emit(&"splash", _to, 3.0)
		Float.FLOAT, Float.NIBBLE:
			_dip = maxf(0.0, _dip - delta * 2.2)
			calm = sin(_age * 2.6) * 1.2 * ui
			bob = Vector2(_to.x, _to.y + calm + _dip * 6.0 * ui)
			if _dip <= 0.0 and state == Float.NIBBLE:
				state = Float.FLOAT
		Float.BITE:
			_dip = 1.0
			bob = Vector2(_to.x + sin(_t * 17.0) * 2.5 * ui, _to.y + 8.0 * ui)
			if fmod(_t, 0.35) < delta:
				_ripple(bob, 0.7)
		Float.REEL:
			var k := minf(_t / REEL_TIME, 1.0)
			bob = _from.lerp(_to, ease(k, 0.6)) + Vector2(sin(_t * 22.0) * 2.0 * ui, 4.0 * ui * (1.0 - k))
			if fmod(_t, 0.2) < delta:
				_ripple(bob, 0.5)


func is_busy() -> bool:
	return state != Float.NONE or not _ripples.is_empty()


func _ripple(at: Vector2, size: float) -> void:
	_ripples.append([at - position, 0.0, size])


func hit(p: Vector2, slop: float) -> bool:
	if state != Float.NONE and p.distance_to(bob) < 18.0 * ui + slop:
		return true
	var w := water()
	var d := (p - w) / Vector2(half_width() + slop, DEPTH * ui + 8.0 * ui + slop)
	return d.length() <= 1.0


func click(at: Vector2) -> void:
	if state != Float.NONE and at.distance_to(bob) < 26.0 * ui:
		if state == Float.BITE:
			struck = true
			happened.emit(&"strike", bob, 0.0)
		elif state == Float.FLOAT or state == Float.NIBBLE:
			spooked = true
			_ripple(bob, 1.0)
		return
	_ripple(at, 0.8)


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if alpha() <= 0.0:
		return
	out.append(Shapes.ellipse((water() / 2.0).round() * 2.0, half_width() + 10.0 * ui, DEPTH * ui + 9.0 * ui, 0.0, 20))
	if state != Float.NONE:
		out.append(Shapes.ellipse((bob / 2.0).round() * 2.0, 18.0 * ui, 18.0 * ui, 0.0, 10))


func _draw() -> void:
	var a := alpha()
	var pop := minf(_age * 4.0, 1.0)
	var k := ui * (0.3 + 0.7 * ease(pop, -2.0))
	var mid := water() - position
	var hw := WIDTH * 0.5 * k
	var ry := DEPTH * k
	var ink := Color(0.25, 0.2, 0.3, 0.85 * a)
	# Pebbles round the edge, then the water.
	draw_colored_polygon(Shapes.ellipse(mid, hw + 9.0 * k, ry + 7.0 * k, 0.0, 36), ink)
	draw_colored_polygon(Shapes.ellipse(mid, hw + 7.5 * k, ry + 5.5 * k, 0.0, 36), Color(0.62, 0.6, 0.58, a))
	for i in 22:
		var ang := TAU * (i + 0.5) / 22.0
		var p := mid + Vector2(cos(ang) * (hw + 4.0 * k), sin(ang) * (ry + 3.0 * k))
		var shade := 0.6 + 0.2 * fmod(i * 0.618, 1.0)
		draw_colored_polygon(Shapes.ellipse(p, 4.2 * k, 2.8 * k, 0.3 * i, 8), Color(shade, shade * 0.98, shade * 0.95, a))
	draw_colored_polygon(Shapes.ellipse(mid, hw, ry, 0.0, 36), Color(DEEP, a))
	draw_colored_polygon(Shapes.ellipse(mid + Vector2(0.0, -2.5 * k), hw * 0.92, ry * 0.75, 0.0, 36), Color(WATER, a))
	# A shine on the water.
	draw_line(mid + Vector2(-hw * 0.5, -ry * 0.35), mid + Vector2(-hw * 0.2, -ry * 0.45), Color(1, 1, 1, 0.45 * a), 2.0 * k)
	draw_line(mid + Vector2(hw * 0.1, -ry * 0.2), mid + Vector2(hw * 0.25, -ry * 0.25), Color(1, 1, 1, 0.35 * a), 1.6 * k)
	# Ripples.
	for r: Array in _ripples:
		var age: float = r[1]
		var size: float = r[2]
		var rr := (6.0 + age * 26.0) * size * k
		var pts := Shapes.ellipse(r[0], rr, rr * 0.32, 0.0, 20)
		pts.append(pts[0])
		draw_polyline(pts, Color(1, 1, 1, 0.55 * a * (1.0 - age / 1.4)), 1.4 * k, true)
	# Reeds at one end.
	var base := mid + Vector2(reeds_side * (hw + 2.0 * k), -2.0 * k)
	for i in 5:
		var off := (i - 2) * 5.0 * k
		var h := (34.0 + 10.0 * sin(i * 1.7)) * k
		var sway := sin(_age * 1.3 + i) * 3.0 * k
		var top := base + Vector2(off * 0.6 + sway + reeds_side * 3.0 * k, -h)
		draw_line(base + Vector2(off, 0.0), top, Color(0.3, 0.6, 0.3, a), 2.4 * k, true)
		if i % 2 == 0:
			draw_colored_polygon(Shapes.ellipse(top + Vector2(0.0, 7.0 * k), 2.6 * k, 7.0 * k, 0.0, 10), Color(0.5, 0.33, 0.2, a))
	_draw_tackle(a)


## The rod, its line and the float.
func _draw_tackle(a: float) -> void:
	if not rod.is_valid():
		return
	var k := ui
	var pts: Array = rod.call()
	var hand: Vector2 = pts[0] - position
	var tip: Vector2 = pts[1] - position
	var ink := Color(0.25, 0.2, 0.3, 0.85 * a)
	# The rod: thick at the hand, thin at the tip; a reel by the hand.
	draw_line(hand, tip, ink, 4.0 * k, true)
	draw_line(hand, tip, Color(ROD, a), 2.4 * k, true)
	var reel := hand.lerp(tip, 0.12) + (tip - hand).orthogonal().normalized() * 4.0 * k * signf(tip.x - hand.x)
	draw_circle(reel, 3.6 * k, ink)
	draw_circle(reel, 2.6 * k, Color(0.75, 0.75, 0.8, a))
	if state == Float.NONE:
		# The float hangs from the tip.
		_draw_float(tip + Vector2(0.0, 16.0 * k), a, 0.0)
		draw_line(tip, tip + Vector2(0.0, 12.0 * k), Color(LINE, LINE.a * a), maxf(1.0, k))
		return
	var b := bob - position
	# The line sags between the tip and the float, tight during a bite.
	var sag := 0.0 if state in [Float.BITE, Float.REEL] else 18.0 * k
	var line := PackedVector2Array()
	for i in 13:
		var u := i / 12.0
		line.append(tip.lerp(b, u) + Vector2(0.0, sin(u * PI) * sag))
	draw_polyline(line, Color(LINE, LINE.a * a), maxf(1.0, k), true)
	_draw_float(b, a, _dip)


## The float at `at`: red top, white bottom; `dip` 0-1 how far it's under.
func _draw_float(at: Vector2, a: float, dip: float) -> void:
	var k := ui
	var r := 5.0 * k
	var ink := Color(0.25, 0.2, 0.3, 0.9 * a)
	var show := 1.0 - dip * 0.75
	draw_circle(at, r + 1.2 * k, ink)
	draw_circle(at, r, Color(1, 1, 1, a))
	draw_colored_polygon(Shapes.half_ellipse(at, r, -r * show, 10), Color(0.92, 0.22, 0.25, a))
	draw_line(at + Vector2(0.0, -r), at + Vector2(0.0, -r - 4.0 * k), ink, 1.4 * k)
