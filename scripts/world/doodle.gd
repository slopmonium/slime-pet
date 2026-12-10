class_name Doodle
extends Toy
## A chalk doodle on the desktop, standing on the floor: a heart, a star, a
## flower, a sun, a little house, a cat, a rainbow, the slime itself, or you
## (a mouse pointer with a smile). The slime draws it bit by bit (`shown`);
## yours appears as you draw with the chalk (chalk.gd), dots and all. Click
## one to rub it out (Toy.happened "rubbed"). Its position is the middle of
## its bottom edge. Rain washes it away, bit by bit.

const COLORS := [Color(0.97, 0.97, 0.94), Color(1.0, 0.72, 0.82), Color(1.0, 0.9, 0.52), Color(0.62, 0.83, 1.0), Color(0.7, 0.95, 0.76)]
const SHAPES := ["heart", "star", "flower", "sun", "house", "cat", "rainbow", "slime", "you"]
const STEP := 3.0  # Points along a line, this far apart (pixels at ui 1).

var color: Color = Color.WHITE
## How much is drawn, in pixels of line (it all shows at INF).
var shown := INF
## You drew it (the slime adds a smiley to yours).
var by_you := false
## The slime has added its smiley.
var smiled := false

var _strokes: Array[PackedVector2Array] = []  # In local pixels.
var _total := 0.0
var _box := Rect2()
var _has_box := false
var _specks := PackedVector3Array()  # Chalk grain: x, y and how far along the line.
var _speck_at := 0.0
var _washed := 0.0  # 0-1: how much the rain has washed away.


func _init() -> void:
	kind = "doodle"
	game = "chalk"
	grabbable = false
	lifetime = 50.0
	play_limit = 100.0
	z_index = -1  # On the desktop, behind the slime.
	color = COLORS.pick_random()


func is_busy() -> bool:
	return shown < _total


## How long its lines are altogether (pixels).
func total() -> float:
	return _total


## How many lines it has.
func lines() -> int:
	return _strokes.size()


## Whether it's all drawn.
func is_done() -> bool:
	return shown >= _total


## Its bounds on the screen.
func bounds() -> Rect2:
	return Rect2(_box.position + position, _box.size)


## Adds a line (points in local pixels), shaky by `wobble` pixels.
func add_stroke(points: PackedVector2Array, wobble := 0.0) -> void:
	var line := _resample(points)
	if wobble > 0.0:
		var ph := Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		for i in line.size():
			line[i] += Vector2(sin(i * 0.31 + ph.x) + 0.5 * sin(i * 0.87 + ph.y), cos(i * 0.27 + ph.z) + 0.5 * sin(i * 0.71 + ph.x)) * wobble * 0.7
	_strokes.append(PackedVector2Array())
	for p in line:
		_append(p)


## Starts a new line at `p` (local), for drawing by hand.
func begin(p: Vector2) -> void:
	_strokes.append(PackedVector2Array())
	_append(p)


## Carries the current line on to `p` (local), if it has moved far enough.
func extend(p: Vector2) -> void:
	if _strokes.is_empty():
		begin(p)
		return
	var line := _strokes[-1]
	if line.is_empty() or line[-1].distance_to(p) >= STEP * ui * 0.8:
		_append(p)


## Where the chalk is: the point `shown` pixels along its lines (screen).
func tip() -> Vector2:
	var left := shown
	for line in _strokes:
		for i in range(1, line.size()):
			var d := line[i - 1].distance_to(line[i])
			if left <= d:
				return position + line[i - 1].lerp(line[i], left / maxf(d, 0.001))
			left -= d
	if _strokes.is_empty() or _strokes[-1].is_empty():
		return position
	return position + _strokes[-1][-1]


## The lines of a doodle of `shape`, `size` pixels to a unit (bottom middle
## at the origin, y up the screen).
static func shape(what: String, size: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	match what:
		"heart":
			var pts := PackedVector2Array()
			for i in 49:
				var t := PI + TAU * i / 48.0
				pts.append(Vector2(16.0 * pow(sin(t), 3), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) - 19.0) * 1.2)
			out.append(pts)
		"star":
			var pts := PackedVector2Array()
			for i in 11:
				var r := 21.0 if i % 2 == 0 else 8.5
				pts.append(Vector2(0.0, -23.0) + Vector2.from_angle(-PI * 0.5 + PI * i / 5.0) * r)
			out.append(pts)
		"flower":
			out.append(PackedVector2Array([Vector2(0, 0), Vector2(1, -8), Vector2(-1, -17), Vector2(0, -24)]))
			out.append(_loop(Vector2(-6.0, -10.0), 5.0, 2.4, -0.6))  # A leaf.
			for i in 5:
				out.append(_loop(Vector2(0.0, -33.0) + Vector2.from_angle(-PI * 0.5 + TAU * i / 5.0) * 8.0, 5.0, 5.0, 0.0))
			out.append(_loop(Vector2(0.0, -33.0), 3.2, 3.2, 0.0))
		"sun":
			out.append(_loop(Vector2(0.0, -24.0), 11.0, 11.0, 0.0))
			for i in 8:
				var d := Vector2.from_angle(TAU * i / 8.0 + 0.2)
				out.append(PackedVector2Array([Vector2(0.0, -24.0) + d * 15.0, Vector2(0.0, -24.0) + d * 21.0]))
		"house":
			out.append(PackedVector2Array([Vector2(-16, 0), Vector2(-16, -24), Vector2(16, -24), Vector2(16, 0), Vector2(-16, 0)]))
			out.append(PackedVector2Array([Vector2(-20, -23), Vector2(0, -42), Vector2(20, -23)]))
			out.append(PackedVector2Array([Vector2(-4, 0), Vector2(-4, -12), Vector2(4, -12), Vector2(4, 0)]))
			out.append(PackedVector2Array([Vector2(8, -15), Vector2(12, -15), Vector2(12, -19), Vector2(8, -19), Vector2(8, -15)]))
		"cat":
			out.append(_loop(Vector2(0.0, -16.0), 15.0, 13.0, 0.0))
			out.append(PackedVector2Array([Vector2(-12, -23), Vector2(-10, -36), Vector2(-3, -29)]))
			out.append(PackedVector2Array([Vector2(3, -29), Vector2(10, -36), Vector2(12, -23)]))
			out.append(_loop(Vector2(-5.0, -18.0), 1.6, 2.2, 0.0))
			out.append(_loop(Vector2(5.0, -18.0), 1.6, 2.2, 0.0))
			out.append(PackedVector2Array([Vector2(-2.5, -13), Vector2(0, -11), Vector2(2.5, -13)]))
			for side: float in [-1.0, 1.0]:
				out.append(PackedVector2Array([Vector2(side * 6, -12), Vector2(side * 19, -14)]))
				out.append(PackedVector2Array([Vector2(side * 6, -10), Vector2(side * 19, -8)]))
		"rainbow":
			for r: float in [24.0, 18.5, 13.0]:
				var pts := PackedVector2Array()
				for i in 25:
					pts.append(Vector2.from_angle(PI + PI * i / 24.0) * r)
				out.append(pts)
		"slime":
			var pts := PackedVector2Array()
			for i in 25:
				var t := PI + PI * i / 24.0
				pts.append(Vector2(cos(t) * 21.0, sin(t) * 30.0))
			pts.append(Vector2(-21.0, 0.0))
			out.append(pts)
			out.append(PackedVector2Array([Vector2(-7, -17), Vector2(-7, -12)]))
			out.append(PackedVector2Array([Vector2(7, -17), Vector2(7, -12)]))
			out.append(_arc(Vector2(0.0, -10.0), 4.5, 0.3, PI - 0.3))
		"you":
			# A mouse pointer, smiling.
			var arrow: Array[Vector2] = [Vector2(0, 0), Vector2(0, 30), Vector2(7, 23), Vector2(12, 34), Vector2(16, 32), Vector2(11, 21), Vector2(21, 21), Vector2(0, 0)]
			var pts := PackedVector2Array()
			for p in arrow:
				pts.append(p * 1.15 + Vector2(-10.0, -41.0))
			out.append(pts)
			out.append(_loop(Vector2(-4.5, -22.5), 0.9, 1.3, 0.0))
			out.append(_loop(Vector2(0.5, -22.5), 0.9, 1.3, 0.0))
			out.append(_arc(Vector2(-2.0, -19.5), 3.2, 0.3, PI - 0.3))
		"smiley":
			out.append(_loop(Vector2(0.0, -11.0), 11.0, 11.0, 0.0))
			out.append(PackedVector2Array([Vector2(-4, -15), Vector2(-4, -12)]))
			out.append(PackedVector2Array([Vector2(4, -15), Vector2(4, -12)]))
			out.append(_arc(Vector2(0.0, -9.0), 5.5, 0.35, PI - 0.35))
	for line in out:
		for i in line.size():
			line[i] *= size
	return out


static func _loop(c: Vector2, rx: float, ry: float, rot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := maxi(8, int((rx + ry) * 1.6))
	for i in n + 1:
		var a := -PI * 0.5 + TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return pts


static func _arc(c: Vector2, r: float, from: float, to: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 9:
		pts.append(c + Vector2.from_angle(lerpf(from, to, i / 8.0)) * r)
	return pts


## Points along `points`, evenly spaced.
func _resample(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	if points.is_empty():
		return out
	var step := STEP * ui
	out.append(points[0])
	var carry := 0.0
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var d := a.distance_to(b)
		var at := step - carry
		while at <= d:
			out.append(a.lerp(b, at / d))
			at += step
		carry = d - (at - step)
	if out[-1].distance_to(points[-1]) > 0.5:
		out.append(points[-1])
	return out


func _append(p: Vector2) -> void:
	var line := _strokes[-1]
	if not line.is_empty():
		var d := line[-1].distance_to(p)
		_total += d
		# Grain: specks of chalk scattered along the line.
		_speck_at += d
		while _speck_at > 4.0 * ui:
			_speck_at -= 4.0 * ui
			var at := line[-1].lerp(p, randf())
			_specks.append(Vector3(at.x + randf_range(-2.2, 2.2) * ui, at.y + randf_range(-2.2, 2.2) * ui, _total))
	line.append(p)
	_strokes[-1] = line
	_box = _box.expand(p) if _has_box else Rect2(p, Vector2.ZERO)
	_has_box = true


func hit(p: Vector2, slop: float) -> bool:
	var q := p - position
	if not _box.grow(8.0 * ui + slop).has_point(q):
		return false
	var near := 6.0 * ui + slop
	for line in _strokes:
		if line.size() == 1 and line[0].distance_to(q) <= near:
			return true  # A dot.
		for i in range(1, line.size()):
			if Geometry2D.get_closest_point_to_segment(q, line[i - 1], line[i]).distance_to(q) <= near:
				return true
	return false


func rain_on_floor(x: float, _cloud: Toy) -> void:
	var b := bounds()
	if x < b.position.x or x > b.end.x or gone:
		return
	_washed += 0.006  # A few seconds of rain right over it.
	touched()
	if _washed >= 1.0:
		send_away()


func alpha() -> float:
	return super() * (1.0 - 0.8 * minf(_washed, 1.0))


## Clicked: rubbed out in a puff of chalk dust.
func click(_at: Vector2) -> void:
	happened.emit(&"rubbed", bounds().get_center(), 0.0)
	send_away()


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if alpha() <= 0.0 or _strokes.is_empty():
		return
	out.append(Shapes.rect(Shapes.snap_rect(bounds().grow(5.0 * ui), 4.0)))


func _draw() -> void:
	var a := alpha()
	var w := maxf(1.5, 2.6 * ui)
	var soft := Color(color, 0.45 * a)
	var core := Color(color.lightened(0.2), 0.85 * a)
	var left := shown
	for line in _strokes:
		if left <= 0.0:
			break
		if line.size() == 1:
			draw_circle(line[0], w * 1.1, soft)  # A dot.
			draw_circle(line[0], w * 0.55, core)
			continue
		var part := PackedVector2Array([line[0]])
		for i in range(1, line.size()):
			var d := line[i - 1].distance_to(line[i])
			if left < d:
				part.append(line[i - 1].lerp(line[i], left / d))
				left = 0.0
				break
			part.append(line[i])
			left -= d
		draw_polyline(part, soft, w * 1.5, true)
		draw_polyline(part, core, w * 0.6, true)
	for sp in _specks:
		if sp.z > shown:
			break
		draw_rect(Rect2(sp.x, sp.y, ui, ui), Color(color, 0.5 * a))
