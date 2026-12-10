class_name Balloon
extends Toy
## A balloon, for keepy-uppy. It drifts down slowly, swaying, with its string
## trailing below. The slime bats it back up with its head, and you can click
## it to help. Every bat counts, until it touches the floor and the rally is
## over. It tells the app (Toy.happened): "balloon_bat" (`amount` the count so
## far) and "balloon_down" (the rally's over, `amount` how many it got to).

const RADIUS := 19.0
const GRAVITY := 240.0  # Pixels/second²: only just heavier than air.
const DRAG := 1.3  # How quickly the air slows it (per second).
const BAT := 430.0  # Speed it leaves a bat at, pixels/second.
const STRING := 34.0  # Length of its string.
const COLORS := [Color(1.0, 0.36, 0.42), Color(0.36, 0.62, 1.0), Color(1.0, 0.78, 0.25), Color(0.5, 0.85, 0.5), Color(0.8, 0.5, 1.0)]
const LINKS := 7

var vel := Vector2.ZERO
var hits := 0  # Bats since it last touched the floor.
var rallies := 0  # Rallies over (it has touched the floor after being batted).
var last_rally := 0  # How many bats the last one got to.

var _color: Color
var _rest := false
var _last_bat := -1.0  # When it was last batted (its age): one touch counts once.
var _squash := 0.0
var _phase := 0.0
var _string := PackedVector2Array()  # Its string: a chain of points (Verlet).
var _string_prev := PackedVector2Array()


func _init() -> void:
	kind = "balloon"
	grabbable = false
	lifetime = 30.0
	play_limit = 120.0
	_color = COLORS.pick_random()
	_phase = randf() * TAU


func reach() -> float:
	return RADIUS * 1.1 * ui


func is_busy() -> bool:
	return not _rest


## Whether it's in the air (a rally may be on).
func is_flying() -> bool:
	return not _rest


## Sent up at `v` by someone (the slime bringing it out, say).
func toss(v: Vector2) -> void:
	vel = v
	_rest = false
	_last_bat = _age  # Not a bat: it's just setting off.
	touched()


## You clicked it: up it goes, and that counts.
func click(_at: Vector2) -> void:
	var box: Rect2 = slime_body()[0]
	var toward := signf(box.get_center().x - position.x) if box.has_area() else 0.0
	vel = Vector2(toward * 70.0, -BAT * 0.95) * ui
	_bat()


func tick(delta: float) -> void:
	_squash = move_toward(_squash, 0.0, delta * 3.0)
	_move_string(delta)
	if _rest:
		var moved := [position]
		if push_out_of(slime_body()[0], position, reach(), moved) == Vector2.ZERO and absf(air.x) < 120.0 * ui:
			return
		_rest = false  # Nudged, or blown along by a stiff breeze.
	var r := RADIUS * ui
	vel.y += GRAVITY * ui * delta
	vel.x += sin(_age * 1.3 + _phase) * 22.0 * ui * delta  # Swaying on the air.
	vel = air + (vel - air) * exp(-DRAG * delta)  # The air slows it, and carries it in a breeze (Toy.air).
	position += vel * delta
	if gone:
		vel.y -= GRAVITY * 2.0 * ui * delta  # Fading away: it floats off.
		return
	_meet_slime()
	if position.y + r >= world.end.y:
		position.y = world.end.y - r
		if hits > 0:
			last_rally = hits
			rallies += 1
			hits = 0
			happened.emit(&"balloon_down", position + Vector2(0.0, r), last_rally)
		_squash = clampf(vel.y / (300.0 * ui), 0.0, 0.25)
		vel = Vector2(vel.x * 0.6, -absf(vel.y) * 0.25)
		if absf(vel.y) < 12.0 * ui and absf(vel.x) < 8.0 * ui:
			_rest = true
			vel = Vector2.ZERO
	if position.y - r < world.position.y:
		position.y = world.position.y + r
		vel.y = absf(vel.y) * 0.4
	if position.x - r < world.position.x or position.x + r > world.end.x:
		position.x = clampf(position.x, world.position.x + r, world.end.x - r)
		vel.x = -vel.x * 0.5


## Bumped into the slime: batted back up (from above), or just pushed aside.
func _meet_slime() -> void:
	var info := slime_body()
	var moved := [position]
	var n := push_out_of(info[0], position, reach(), moved)
	if n == Vector2.ZERO:
		return
	position = moved[0]
	var body_vel: Vector2 = info[1]
	var into := -(vel - body_vel).dot(n)
	if n.y < -0.35 and _age - _last_bat > 0.3:
		# Off its head: boing!
		vel = n * BAT * ui + body_vel * 0.3
		vel.y = minf(vel.y, -BAT * 0.6 * ui)
		_squash = 0.25
		_bat()
	elif into > 0.0:
		vel += n * into * 1.2


# ---------------------------------------------------------------- Other toys


func solids() -> Array[ToyPhysics.Solid]:
	return [_solid(position, RADIUS * ui, vel, 0.04, 0.6)]  # Light as air.


func bumped(_s: ToyPhysics.Solid, dv: Vector2, push: Vector2, speed: float) -> void:
	vel = (vel + dv).limit_length(BAT * 1.2 * ui)  # The air holds it back.
	position += push
	if dv.length() > 2.0 or push.length() > 0.5:
		_rest = false
	if speed > 120.0 * ui:
		_squash = clampf(speed / (900.0 * ui), _squash, 0.25)


func catches_rain() -> bool:
	return not held


## Each drop pats it down a little.
func rained_on(_at: Vector2, _cloud: Toy) -> void:
	vel.y += 9.0 * ui
	_rest = false


func _bat() -> void:
	_last_bat = _age
	_rest = false
	hits += 1
	touched()
	happened.emit(&"balloon_bat", position, hits)


func _move_string(delta: float) -> void:
	var knot := position + Vector2(0.0, RADIUS * 1.12 * ui)
	var link := STRING * ui / LINKS
	if _string.size() != LINKS + 1:
		_string.clear()
		for i in LINKS + 1:
			_string.append(knot + Vector2(0.0, i * link))
		_string_prev = _string.duplicate()
	_string[0] = knot
	_string_prev[0] = knot
	var g := Vector2(0.0, 500.0 * ui) * delta * delta
	for i in range(1, _string.size()):
		var p := _string[i]
		_string[i] = p + (p - _string_prev[i]) * 0.94 + g
		_string_prev[i] = p
	for _k in 3:
		for i in range(1, _string.size()):
			var d := _string[i] - _string[i - 1]
			var l := d.length()
			if l > 0.001:
				_string[i] = _string[i - 1] + d / l * link
	for i in _string.size():
		_string[i].y = minf(_string[i].y, world.end.y - 1.0)


func shifted(offset: Vector2) -> void:
	for i in _string.size():
		_string[i] -= offset
		_string_prev[i] -= offset


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if alpha() <= 0.0:
		return
	super(out)
	if _string.size() > 1:
		var box := Rect2(_string[0], Vector2.ZERO)
		for p in _string:
			box = box.expand(p)
		out.append(Shapes.rect(Shapes.snap_rect(box.grow(3.0 * ui), 4.0)))


func _draw() -> void:
	var a := alpha()
	var r := RADIUS * ui
	# The string, in the toy's own coordinates.
	if _string.size() > 1:
		var pts := PackedVector2Array()
		for p in _string:
			pts.append(p - position)
		draw_polyline(pts, Color(0.45, 0.45, 0.5, 0.8 * a), maxf(1.0, 1.0 * ui), true)
	var tilt := clampf(vel.x / (400.0 * ui), -0.3, 0.3)
	draw_set_transform(Vector2.ZERO, tilt, Vector2(1.0 + _squash, 1.0 - _squash))
	var fill := Color(_color, a)
	var dark := Color(_color.darkened(0.35), a)
	# The knot.
	draw_colored_polygon(PackedVector2Array([Vector2(0.0, r * 1.02), Vector2(-3.0 * ui, r * 1.18), Vector2(3.0 * ui, r * 1.18)]), dark)
	draw_colored_polygon(Shapes.ellipse(Vector2.ZERO, r * 0.95 + 1.2 * ui, r * 1.1 + 1.2 * ui, 0.0, 24), dark)
	draw_colored_polygon(Shapes.ellipse(Vector2.ZERO, r * 0.95, r * 1.1, 0.0, 24), fill)
	# A soft shine.
	draw_colored_polygon(Shapes.ellipse(Vector2(-r * 0.35, -r * 0.45), r * 0.22, r * 0.34, -0.5, 12), Color(1, 1, 1, 0.55 * a))
	draw_circle(Vector2(-r * 0.12, -r * 0.78), r * 0.07, Color(1, 1, 1, 0.6 * a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
