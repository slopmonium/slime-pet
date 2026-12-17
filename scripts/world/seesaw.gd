class_name Seesaw
extends Toy
## A little wooden seesaw: a plank on a red stand, one end down on the floor
## and the other up in the air. A ball sitting on the low end (`load`) rides
## there; when something lands hard on the high end (the slime jumping on
## it, or you dropping the slime on it), that end slams down, the other end
## flips up and the ball flies (Toy.happened "launch"). It flies up and out
## past the low end's side, faster the harder the landing, so the side you
## load it on is the side it flies to. A ball that comes to rest on the low
## end (one you threw, say) gets loaded by itself. A slimeling can sit on
## the low end too (`rider`), and goes flying the same way. Drag the seesaw
## to move it; it drops back to the floor.

const LENGTH := 170.0  # The plank, end to end (pixels at ui 1).
const STAND := 24.0  # How high the pivot is above the floor (pixels at ui 1).
const DEPTH := 24.0  # The plank, front to back (pixels at ui 1).
## Seen from a little above (Flat3D), its front edge on the floor shows
## lower than its middle; it's all lifted this much so that edge sits on
## the floor (pixels at ui 1).
static var LIFT := (DEPTH + 6.0) * 0.5 * tan(Flat3D.ELEVATION)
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
## A slimeling sitting on the low end (slimeling.gd), or null. A slam
## catapults it too.
var rider: Slimeling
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
	built_from_parts = true
	z_index = -1  # Behind the slime, so it stands on the plank.
	lifetime = 45.0
	play_limit = 150.0


## The pivot (window pixels).
func pivot() -> Vector2:
	return position + Vector2(0.0, -(STAND + LIFT) * ui)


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
	elif not is_instance_valid(rider):
		happened.emit(&"thunk", at, speed)
	if is_instance_valid(rider) and not rider.held:
		var v := clampf(speed * 1.8, 750.0, MAX_LAUNCH) * sqrt(ui)
		rider.fling(Vector2(launched_from * v * 0.45, -v))
		happened.emit(&"launch", at, v / sqrt(ui))
	rider = null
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
	if is_instance_valid(load) or is_instance_valid(rider):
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
	_draw_parts()


## Its shapes (Flat3D): a red stand on a base plate, the plank tipped on a
## steel bolt through the top, a blue seat at each end with a handlebar in
## front of it.
func parts() -> Array[Flat3D.Part]:
	var pop := minf(_age * 5.0, 1.0)
	var k := ui * (0.3 + 0.7 * pop + sin(pop * PI) * 0.2)
	var out: Array[Flat3D.Part] = []
	var p := Vector3(0.0, STAND * k, 0.0)
	var depth := DEPTH * k
	out.append(Flat3D.box(Vector3(0.0, 1.5 * k, 0.0), Vector3(44.0 * k, 3.0 * k, depth + 6.0 * k), STAND_COLOR.darkened(0.25)))
	var stand := Flat3D.Part.new(Flat3D.Kind.WEDGE, Transform3D(Basis.from_scale(Vector3(34.0 * k, (STAND + 2.0) * k, depth - 4.0 * k)), Vector3(0.0, (STAND + 2.0) * k * 0.5 + 1.0 * k, 0.0)), STAND_COLOR)
	out.append(stand)
	var ang := -_tilt * max_angle()  # (y is up here)
	var turn := Basis(Vector3.BACK, ang)
	var along := turn * Vector3.RIGHT
	var up := turn * Vector3.UP
	var half := LENGTH * 0.5 * k
	out.append(Flat3D.box(p, Vector3(LENGTH * k, 8.0 * k, depth), WOOD, turn))
	for side: float in [-1.0, 1.0]:
		var e := p + along * side * half * 0.86
		out.append(Flat3D.box(e + up * 5.5 * k, Vector3(20.0 * k, 3.0 * k, depth - 2.0 * k), SEAT, turn, 0.3))
		# The handlebar: two posts and a bar across, with knobs.
		var h := e - along * side * 16.0 * k
		for z in [-7.0, 7.0]:
			out.append(Flat3D.rod(h + up * 4.0 * k + Vector3(0, 0, z * k), h + up * 15.0 * k + Vector3(0, 0, z * k), 1.3 * k, STAND_COLOR))
		var top := h + up * 15.0 * k
		out.append(Flat3D.rod(top + Vector3(0, 0, -9.0 * k), top + Vector3(0, 0, 9.0 * k), 1.6 * k, STAND_COLOR))
		for z in [-9.5, 9.5]:
			out.append(Flat3D.ball(top + Vector3(0, 0, z * k), 2.4 * k, STAND_COLOR.lightened(0.15), 0.5))
	# The bolt's head, on the front (the rest is inside).
	out.append(Flat3D.rod(p + Vector3(0, 0, depth * 0.5 - 1.0 * k), p + Vector3(0, 0, depth * 0.5 + 2.0 * k), 2.6 * k, Color(0.78, 0.8, 0.86), Flat3D.Kind.CYLINDER, 0.8))
	for part in out:
		part.xf.origin.y += LIFT * k
	return out
