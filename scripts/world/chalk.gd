class_name Chalk
extends Toy
## A stick of chalk. The slime draws with it, holding it out on a stretchy
## jelly arm (`arm`). Click it and it rides on your cursor (Toy.sticky): hold
## the button down to draw (doodle.gd), anywhere in a band above the floor,
## and let go to lift it. Right-click or shake the cursor to put it down.
## Whatever you draw, the slime comes and adds a smiley. On a touchscreen it
## draws as you drag it. Its position is the tip that draws.

const BAND := 130.0  # How far above the floor you can draw (pixels at ui 1).
const JOIN := 40.0  # A line begun this close to one of your doodles adds to it (pixels at ui 1).
const GUIDE := 110.0  # How far either side of the chalk the band's edge shows (pixels at ui 1).
const LENGTH := 13.0
const GRAVITY := 1500.0

var color: Color
## While the slime holds it: returns [shoulder (Vector2), colour (Color),
## thickness (float), body (Rect2, the slime's bounds)], and the chalk draws
## the arm from its shoulder. Where the arm lies over the body it has no
## outline, so it grows out of the slime rather than sitting on it.
var arm := Callable()
var vel := Vector2.ZERO

var _ang := -0.9  # The stick's angle (from the tip back along it).
var _rest := false
var _doodle: Doodle  # The one you're drawing.
var _pen := false  # Your button is down.
var _line := false  # A line is under way (pen down, in the band).


func _init() -> void:
	kind = "chalk"
	sticky = true
	lifetime = 45.0
	play_limit = 120.0
	color = Doodle.COLORS.pick_random()


func reach() -> float:
	return 9.0 * ui


func is_busy() -> bool:
	return arm.is_valid() or held or not _rest


## The middle of the stick.
func middle() -> Vector2:
	return position + Vector2.from_angle(_ang) * LENGTH * 0.5 * ui


func hit(p: Vector2, slop: float) -> bool:
	return middle().distance_to(p) <= reach() * 1.3 + slop


func tick(delta: float) -> void:
	if arm.is_valid():
		_ang = lerp_angle(_ang, -2.3 if (arm.call()[0] as Vector2).x < position.x else -0.85, 1.0 - exp(-10.0 * delta))
		_rest = false
		return
	if held:
		_ang = lerp_angle(_ang, -1.2 if _pen else -0.75, 1.0 - exp(-14.0 * delta))  # Pressed to the desktop.
		return
	if _rest:
		return
	vel.y += GRAVITY * ui * delta
	position += vel * delta
	var floor_y := world.end.y - 2.0 * ui
	if position.y >= floor_y:
		position.y = floor_y
		vel = Vector2.ZERO
		_rest = true
	_ang = lerp_angle(_ang, 0.0 if cos(_ang) >= 0.0 else PI, 1.0 - exp(-8.0 * delta))  # Lies flat.
	position.x = clampf(position.x, world.position.x + 4.0 * ui, world.end.x - LENGTH * ui)


## You picked it up (out of the slime's hand, maybe).
func grab(at: Vector2) -> void:
	super(at)
	arm = Callable()
	_rest = false
	_ang = -0.9
	_doodle = null
	_pen = false
	_line = false


func drag_to(mouse: Vector2, _mouse_vel: Vector2, _delta: float) -> void:
	_move_to(mouse)
	touched(true)
	_mark()


## Your button: down draws, up lifts it off the desktop.
func pen(down: bool, at: Vector2) -> void:
	_pen = down
	_line = false
	if down:
		_move_to(at)
		_mark()


func _move_to(p: Vector2) -> void:
	position = Vector2(clampf(p.x, world.position.x + 4.0 * ui, world.end.x - 4.0 * ui),
			clampf(p.y, world.position.y + 4.0 * ui, world.end.y - 3.0 * ui))


## Whether it's down on the desktop, drawing.
func is_drawing() -> bool:
	return _line


## Draws where the tip is, if the pen is down there.
func _mark() -> void:
	if not _pen or position.y < world.end.y - BAND * ui:
		_line = false  # Up off the desktop: no line.
		return
	if _line and is_instance_valid(_doodle):
		_doodle.extend(position - _doodle.position)
		_doodle.touched(true)
		return
	var box := get_parent() as Toybox
	if box == null:
		return
	_line = true
	_doodle = _doodle_near(box)
	if _doodle == null:
		_doodle = Doodle.new()
		_doodle.by_you = true
		_doodle.color = color
		_doodle.position = Vector2(position.x, world.end.y - 3.0 * ui)
		box.add(_doodle, set_id)
	_doodle.begin(position - _doodle.position)  # A new line.
	_doodle.touched(true)


## Your doodle that a line begun here adds to: the one you drew last, or any
## other of yours close by. Null: a new one.
func _doodle_near(box: Toybox) -> Doodle:
	var near := JOIN * ui
	if is_instance_valid(_doodle) and not _doodle.gone and _doodle.bounds().grow(near).has_point(position):
		return _doodle
	for toy_: Toy in box.all("doodle"):
		var d := toy_ as Doodle
		if d.by_you and d.bounds().grow(near).has_point(position):
			return d
	return null


func release(mouse_vel: Vector2) -> void:
	if _line and is_instance_valid(_doodle) and _doodle.lines() == 1 and _doodle.total() < 10.0 * ui:
		_doodle.queue_free()  # A finger let go after a tap: not a doodle.
	_doodle = null
	_pen = false
	_line = false
	vel = Vector2(mouse_vel.x * 0.2, 0.0)
	_rest = false
	super(mouse_vel)


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if alpha() <= 0.0:
		return
	var r := reach() * 1.25 + 6.0 * ui
	out.append(Shapes.ellipse((middle() / 2.0).round() * 2.0, r, r, 0.0, 14))
	if arm.is_valid():
		var info: Array = arm.call()
		out.append(_arm_outline(info[0], float(info[2]) + 3.0 * ui))


## The jelly arm, from `from` (its shoulder) to the back of the stick.
func _arm_points(from: Vector2) -> PackedVector2Array:
	var hand := position + Vector2.from_angle(_ang) * LENGTH * 0.8 * ui
	var bend := (from + hand) * 0.5 + Vector2(0.0, -10.0 * ui)
	var pts := PackedVector2Array()
	for i in 13:
		var k := i / 12.0
		pts.append(from.lerp(bend, k).lerp(bend.lerp(hand, k), k))
	return pts


## How far `p` is outside the slime's body (pixels, roughly; 0 or less
## inside), taking the body to be a dome: half an ellipse standing on the
## bottom of `body`.
func _outside(body: Rect2, p: Vector2) -> float:
	var rx := body.size.x * 0.5
	var ry := body.size.y
	var q := Vector2((p.x - body.get_center().x) / rx, (p.y - body.end.y) / ry)
	return (q.length() - 1.0) * minf(rx, ry)


func _arm_outline(from: Vector2, half: float) -> PackedVector2Array:
	var pts := _arm_points(from)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in pts.size():
		var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var n := Vector2(-d.y, d.x) * half
		left.append(pts[i] + n)
		right.append(pts[i] - n)
	right.reverse()
	return left + right


func _draw() -> void:
	var a := alpha()
	if arm.is_valid():
		# The slime's stretchy arm: a tube of jelly, thinner toward the hand.
		var info: Array = arm.call()
		var col: Color = info[1]
		var thick: float = info[2]
		var body: Rect2 = info[3]
		var pts := _arm_points(info[0])
		for pass_i in 2:
			for i in pts.size():
				var r := lerpf(thick, thick * 0.5, i / float(pts.size() - 1))
				if pass_i == 0:
					# The outline fades in as the arm leaves the body.
					var out := smoothstep(0.0, r + 3.0 * ui, _outside(body, pts[i]))
					if out > 0.0:
						draw_circle(pts[i] - position, r + 1.3 * ui, Color(col.darkened(0.45), a * out))
				else:
					draw_circle(pts[i] - position, r, Color(col, a))
		var shine := PackedVector2Array()
		for i in range(2, pts.size() - 3):
			shine.append(pts[i] - position + Vector2(0.0, -thick * lerpf(0.4, 0.25, i / float(pts.size()))))
		draw_polyline(shine, Color(1, 1, 1, 0.3 * a), maxf(1.0, thick * 0.3), true)
	if held:
		_draw_band_edge(a)
	# The stick.
	var d := Vector2.from_angle(_ang)
	var n := Vector2(-d.y, d.x) * 2.2 * ui
	var back := d * LENGTH * ui
	var stick := PackedVector2Array([n * 0.8, back + n, back - n, -n * 0.8])
	draw_colored_polygon(stick, Color(color.darkened(0.25), a))
	draw_colored_polygon(PackedVector2Array([n * 0.5, back + n * 0.6, back - n * 0.4, -n * 0.3]), Color(color, a))


## While you hold it: the top of the band you can draw in, as a dashed chalk
## line either side of it, fading out; clearer when it's above the band.
func _draw_band_edge(a: float) -> void:
	var top := world.end.y - BAND * ui
	var above := position.y < top
	var y := top - position.y
	var reach_x := GUIDE * ui
	var dash := 6.0 * ui
	var strength := (0.7 if above else 0.25) * a
	var x := -reach_x
	while x < reach_x:
		var k := 1.0 - absf(x + dash * 0.5) / reach_x
		draw_line(Vector2(x, y), Vector2(x + dash, y), Color(color, strength * k * k), maxf(1.0, 1.6 * ui), true)
		x += dash * 2.0
