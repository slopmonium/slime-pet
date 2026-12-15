class_name Seesaw
extends Toy
## A little wooden seesaw: a plank on a red stand, one end down on the floor
## and the other up in the air. A ball sitting on the low end (`load`) rides
## there; when something lands hard on the high end (the slime jumping on
## it, or you dropping the slime on it), that end slams down, the other end
## flips up and the ball flies (Toy.happened "launch"). It flies up and out
## past the low end's side, faster the harder the landing, so the side you
## load it on is the side it flies to. A ball that comes to rest on the low
## end (one you threw, say) gets loaded by itself. Drag the seesaw to move
## it; it drops back to the floor.

const LENGTH := 170.0  # The plank, end to end (pixels at ui 1).
const STAND := 24.0  # How high the pivot is above the floor (pixels at ui 1).
const GRAVITY := 1700.0
const WOOD := Color(0.86, 0.62, 0.36)
const STAND_COLOR := Color(0.88, 0.32, 0.3)
const SEAT := Color(0.38, 0.7, 1.0)
const SLAM_SPEED := 260.0  # Landing on the high end at least this fast (pixels/second at ui 1) slams it.
const MAX_LAUNCH := 1500.0  # Fastest a ball flies off (pixels/second at ui 1).

## Which end is down: -1 left, 1 right.
var down := -1.0
## The ball riding on the low end, if any.
var load: Ball
## Where the next launch should come down (x, window pixels), set by whoever
## loaded it to aim; NAN: out past the low end at a fixed share of the launch.
var aim_x := NAN

var vel := Vector2.ZERO
var _tilt := -1.0  # The plank's tilt now, -1 (left end down) to 1 (right end down).
var _tilt_v := 0.0
var _rest := false
var _slam_cd := 0.0
var _was_above := false  # The slime was above the high end last frame.


func _init() -> void:
	kind = "seesaw"
	z_index = -1  # Behind the slime, so it stands on the plank.
	lifetime = 45.0
	play_limit = 150.0


## The pivot (window pixels).
func pivot() -> Vector2:
	return position + Vector2(0.0, -STAND * ui)


## The most the plank tilts (radians): its ends touch the floor.
func max_angle() -> float:
	return asin(clampf(STAND / (LENGTH * 0.5), 0.0, 1.0))


## Where the top of the plank is at end `side` (-1 left, 1 right), now.
func end_at(side: float) -> Vector2:
	var a := _tilt * max_angle()
	var half := LENGTH * 0.5 * ui
	var along := Vector2(cos(a), sin(a)) * side * half * 0.92
	return pivot() + along + Vector2(0.0, -5.0 * ui)


## Where the low end is, side on (x), for loading and standing.
func low_x() -> float:
	return position.x + down * LENGTH * 0.42 * ui


func high_x() -> float:
	return position.x - down * LENGTH * 0.42 * ui


## Puts `ball` on the low end, ready to fly. `target_x`: where to send it
## (NAN for the usual).
func load_ball(ball: Ball, target_x := NAN) -> void:
	load = ball
	aim_x = target_x
	ball.vel = Vector2.ZERO
	ball.carrier = func() -> Vector2: return end_at(down) + Vector2(0.0, -ball.radius)
	touched()


## Slams the high end down (something landed on it at `speed`, pixels/second
## at ui 1): the plank flips and whatever was on the low end flies.
func slam(speed: float) -> void:
	if _slam_cd > 0.0 or gone:
		return
	_slam_cd = 0.4
	var launched_from := down
	down = -down
	_tilt_v = down * clampf(speed / 90.0, 6.0, 16.0)
	touched()
	var at := end_at(launched_from)
	if is_instance_valid(load) and not load.held and load.carrier.is_valid():
		var v := clampf(speed * 1.8, 750.0, MAX_LAUNCH) * sqrt(ui)
		var vx := launched_from * v * 0.42
		if not is_nan(aim_x):
			# Up and back down to the floor near where it started: over in
			# about 2v/g, so this much across gets it there.
			var flight := 2.0 * v / Ball.GRAVITY
			# (Plus a little for the ball's air drag.)
			vx = clampf((aim_x - at.x) / flight * 1.12, -v, v)
		load.carrier = Callable()
		load.position = at + Vector2(0.0, -load.radius)
		load.vel = Vector2.ZERO
		load.kick(Vector2(vx, -v))
		load.spin = launched_from * 8.0
		happened.emit(&"launch", at, v / sqrt(ui))
	else:
		happened.emit(&"thunk", at, speed)
	load = null
	aim_x = NAN


func tick(delta: float) -> void:
	_slam_cd = maxf(0.0, _slam_cd - delta)
	# The plank swings to whichever end is down, with a little bounce.
	_tilt_v += (90.0 * (down - _tilt) - 9.0 * _tilt_v) * delta
	_tilt += _tilt_v * delta
	if absf(_tilt) > 1.0:
		_tilt = signf(_tilt)
		_tilt_v = -_tilt_v * 0.25
	if is_instance_valid(load):
		if load.held or not load.carrier.is_valid() or load.gone:
			load = null  # Someone took it.
		else:
			load.touched()
	if held:
		return
	var floor_y := world.end.y
	if not _rest:
		vel.y += GRAVITY * delta
		position += vel * delta
		if position.y >= floor_y:
			position.y = floor_y
			vel = Vector2.ZERO
			_rest = true
	var hw := LENGTH * 0.5 * ui + 4.0 * ui
	position.x = clampf(position.x, world.position.x + hw, world.end.x - hw)
	if _rest:
		_watch_slime()
		_catch_balls()


## The slime coming down onto the high end, fast: slam.
func _watch_slime() -> void:
	var body := slime_body()
	var box: Rect2 = body[0]
	if not box.has_area():
		_was_above = false
		return
	var v: Vector2 = body[1]
	var top := end_at(-down)
	var over := absf(box.get_center().x - top.x) < maxf(box.size.x * 0.35, 18.0 * ui) + 14.0 * ui
	var above := box.end.y < top.y + 6.0 * ui
	if over and _was_above and not above and v.y > SLAM_SPEED * ui:
		slam(v.y / sqrt(ui))
	_was_above = above and over


## A free ball resting on (or rolling slowly onto) the low end gets loaded.
func _catch_balls() -> void:
	if is_instance_valid(load):
		return
	var seat := end_at(down)
	var box := get_parent() as Toybox
	if box == null:
		return
	for t in box.all("ball"):
		var b := t as Ball
		if b == null or b.held or b.carrier.is_valid():
			continue
		var gap := seat.y - (b.position.y + b.radius)  # How far above the seat it is.
		var resting := absf(gap) < 18.0 * ui and b.vel.length() < 260.0 * ui
		var dropping := gap < 6.0 * ui and gap > -16.0 * ui and b.vel.y >= 0.0  # Falling onto it.
		if absf(b.position.x - seat.x) < 22.0 * ui and (resting or dropping):
			load_ball(b)
			return


## Something (the slime) landed on the floor at `at`: on the high end's side
## of the stand, it pushes that end down too (it's standing on it).
func stepped_on(at: Vector2, impact: float) -> void:
	if held or not _rest or gone:
		return
	if signf(at.x - position.x) == -down and absf(at.x - position.x) < LENGTH * 0.5 * ui and absf(at.x - position.x) > 20.0 * ui:
		slam(maxf(impact, SLAM_SPEED))


func is_busy() -> bool:
	return not _rest or held or absf(_tilt_v) > 0.05


func reach() -> float:
	return LENGTH * 0.5 * ui


func hit(p: Vector2, slop: float) -> bool:
	var d := p - position
	return absf(d.x) <= LENGTH * 0.5 * ui + slop and d.y > -(STAND + 30.0) * ui - slop and d.y < 4.0 * ui + slop


func grab(at: Vector2) -> void:
	_rest = false
	vel = Vector2.ZERO
	super(at)


func drag_to(mouse: Vector2, _mouse_vel: Vector2, delta: float) -> void:
	var hw := LENGTH * 0.5 * ui
	var to := mouse + _grab_off
	position = position.lerp(to, 1.0 - exp(-30.0 * delta)).clamp(world.position + Vector2(hw, 40.0 * ui), world.end - Vector2(hw, 0.0))
	touched(true)


func release(mouse_vel: Vector2) -> void:
	vel = Vector2(0.0, maxf(mouse_vel.y, 0.0) * 0.5)
	super(mouse_vel)


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if alpha() <= 0.0:
		return
	var c := (position / 2.0).round() * 2.0
	out.append(Shapes.ellipse(c + Vector2(0.0, -STAND * 0.6 * ui), LENGTH * 0.5 * ui + 8.0 * ui, (STAND * 0.6 + 14.0) * ui, 0.0, 18))


func _draw() -> void:
	var a := alpha()
	var pop := minf(_age * 5.0, 1.0)
	var k := ui * (0.3 + 0.7 * pop + sin(pop * PI) * 0.2)
	var ink := Color(0.25, 0.2, 0.3, 0.9 * a)
	var p := Vector2(0.0, -STAND * k)
	# The stand: a rounded red triangle.
	var base := 17.0 * k
	var stand := PackedVector2Array([p + Vector2(0.0, -3.0 * k), Vector2(base, 0.0), Vector2(-base, 0.0)])
	draw_colored_polygon(PackedVector2Array([p + Vector2(0.0, -6.5 * k), Vector2(base + 3.2 * k, 1.2 * k), Vector2(-base - 3.2 * k, 1.2 * k)]), ink)
	draw_colored_polygon(stand, Color(STAND_COLOR, a))
	draw_colored_polygon(PackedVector2Array([p + Vector2(0.0, -1.0 * k), Vector2(-base * 0.55, -1.0 * k), Vector2(-base * 0.2, -1.0 * k)]), Color(STAND_COLOR.lightened(0.2), a))
	draw_line(Vector2(-base - 2.0 * k, 0.0), Vector2(base + 2.0 * k, 0.0), ink, 2.2 * k)
	# The plank.
	var ang := _tilt * max_angle()
	var dir := Vector2(cos(ang), sin(ang))
	var nrm := Vector2(-dir.y, dir.x)
	var half := LENGTH * 0.5 * k
	var th := 4.5 * k
	var plank := PackedVector2Array([p - dir * half - nrm * th, p + dir * half - nrm * th, p + dir * half + nrm * th, p - dir * half + nrm * th])
	var outline := PackedVector2Array([p - dir * (half + 1.8 * k) - nrm * (th + 1.8 * k), p + dir * (half + 1.8 * k) - nrm * (th + 1.8 * k),
			p + dir * (half + 1.8 * k) + nrm * (th + 1.8 * k), p - dir * (half + 1.8 * k) + nrm * (th + 1.8 * k)])
	draw_colored_polygon(outline, ink)
	draw_colored_polygon(plank, Color(WOOD, a))
	draw_line(p - dir * (half - 2.0 * k) - nrm * th * 0.45, p + dir * (half - 2.0 * k) - nrm * th * 0.45, Color(WOOD.lightened(0.3), a), 1.4 * k)
	for i in 5:
		var q := p + dir * lerpf(-half * 0.8, half * 0.8, i / 4.0)
		draw_line(q - nrm * th * 0.1, q + nrm * th * 0.7, Color(WOOD.darkened(0.25), 0.6 * a), 1.0 * k)
	# Seats and handles at each end.
	for side: float in [-1.0, 1.0]:
		var e := p + dir * side * half * 0.86
		var seat := PackedVector2Array([e - dir * 10.0 * k - nrm * th, e + dir * 10.0 * k - nrm * th, e + dir * 9.0 * k - nrm * (th + 3.0 * k), e - dir * 9.0 * k - nrm * (th + 3.0 * k)])
		draw_colored_polygon(seat, Color(SEAT, a))
		var h := e - dir * side * 16.0 * k
		draw_line(h - nrm * th, h - nrm * (th + 13.0 * k), ink, 4.4 * k)
		draw_line(h - nrm * th, h - nrm * (th + 13.0 * k), Color(STAND_COLOR, a), 2.4 * k)
		draw_circle(h - nrm * (th + 13.0 * k), 3.0 * k, ink)
		draw_circle(h - nrm * (th + 13.0 * k), 2.0 * k, Color(STAND_COLOR.lightened(0.2), a))
	# The bolt.
	draw_circle(p, 3.0 * k, ink)
	draw_circle(p, 1.8 * k, Color(0.85, 0.85, 0.9, a))
