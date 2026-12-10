class_name Stick
extends Toy
## A stick for playing fetch. Thrown, it flies end over end, clatters on the
## floor and comes to rest lying flat. The slime carries it in its mouth.
##
## It moves as a rigid rod: its two ends bounce off the floor and walls with
## a little spin, so it tumbles and skids instead of just stopping.

const LENGTH := 64.0
const THICK := 6.0
const GRAVITY := 1800.0
const BOUNCE := 0.3  # Share of speed kept hitting the floor or a wall.
const FRICTION := 0.5

var vel := Vector2.ZERO
var spin := 0.0  # Radians per second.
var ang := 0.0  # Which way it points (radians).
## While the slime carries it: returns [Vector2 where, float angle]. Unset
## (an empty Callable) while it's loose.
var carrier := Callable()

var _rest := false  # Lying still: no need to move it.


func _init() -> void:
	kind = "stick"
	lifetime = 30.0


func tick(delta: float) -> void:
	if held:
		return
	if carrier.is_valid():
		var pose: Array = carrier.call()
		var to: Vector2 = pose[0]
		var was := position
		position = position.lerp(to, 1.0 - exp(-40.0 * delta))
		ang = lerp_angle(ang, pose[1], 1.0 - exp(-20.0 * delta))
		vel = (position - was) / maxf(delta, 0.001)
		spin = 0.0
		_rest = false
		return
	if _rest:
		return
	# A few small steps, so a fast stick can't tunnel through the floor.
	var steps := 3
	var h := delta / steps
	for i in steps:
		_step(h)
	if _on_floor() and vel.length() < 12.0 * ui and absf(spin) < 0.3:
		_rest = true
		vel = Vector2.ZERO
		spin = 0.0


func _step(h: float) -> void:
	vel.y += GRAVITY * h
	position += vel * h
	ang += spin * h
	var half := Vector2.from_angle(ang) * LENGTH * 0.5 * ui
	var r := THICK * 0.5 * ui
	for end: Vector2 in [half, -half]:
		var p := position + end
		if p.y + r > world.end.y:
			position.y -= p.y + r - world.end.y
			_contact(end, Vector2.UP)
		if p.x - r < world.position.x:
			position.x += world.position.x - (p.x - r)
			_contact(end, Vector2.RIGHT)
		elif p.x + r > world.end.x:
			position.x -= p.x + r - world.end.x
			_contact(end, Vector2.LEFT)
	if position.y - r < world.position.y:
		position.y = world.position.y + r
		vel.y = absf(vel.y) * BOUNCE


## An end (`arm` from the middle) touches a surface facing `n`: an impulse
## stops it going in (and bounces it a little), and friction drags it along.
func _contact(arm: Vector2, n: Vector2) -> void:
	var inv_i := 12.0 / pow(LENGTH * ui, 2.0)  # A rod of mass 1.
	var v := vel + Vector2(-spin * arm.y, spin * arm.x)
	var vn := v.dot(n)
	if vn >= 0.0:
		return
	var e := BOUNCE if vn < -150.0 * ui else 0.0
	var rn := arm.cross(n)
	var j := -(1.0 + e) * vn / (1.0 + rn * rn * inv_i)
	vel += n * j
	spin += rn * j * inv_i
	var t := Vector2(-n.y, n.x)
	var vt := (vel + Vector2(-spin * arm.y, spin * arm.x)).dot(t)
	var rt := arm.cross(t)
	var jt := clampf(-vt / (1.0 + rt * rt * inv_i), -FRICTION * j, FRICTION * j)
	vel += t * jt
	spin += rt * jt * inv_i


# ---------------------------------------------------------------- Other toys


## Three circles along it: its ends and its middle, a quarter of a block's
## weight each.
func solids() -> Array[ToyPhysics.Solid]:
	if carrier.is_valid():
		return []
	var out: Array[ToyPhysics.Solid] = []
	var along := Vector2.from_angle(ang) * LENGTH * 0.42 * ui
	for k: float in [-1.0, 0.0, 1.0]:
		var arm := along * k
		out.append(_solid(position + arm, THICK * 0.9 * ui, vel + Vector2(-spin * arm.y, spin * arm.x), 0.25, BOUNCE))
	return out


## A push on one of its circles: it moves and turns, as a rod would.
func bumped(s: ToyPhysics.Solid, dv: Vector2, push: Vector2, _speed: float) -> void:
	if held:
		return
	var arm := s.p - position
	var impulse := dv * 0.25  # Per circle; the stick weighs 0.75 in all.
	vel += impulse / 0.75
	spin += arm.cross(impulse) / (0.75 * pow(LENGTH * ui, 2.0) / 12.0)
	position += push * 0.5
	if dv.length() > 2.0 or push.length() > 0.5:
		_rest = false


func _on_floor() -> bool:
	var half := absf(sin(ang)) * LENGTH * 0.5 * ui + THICK * 0.5 * ui
	return position.y + half >= world.end.y - 1.0


## Whether it's lying still on the floor.
func is_resting() -> bool:
	return _rest or (not held and not carrier.is_valid() and _on_floor() and vel.length() < 30.0 * ui)


func is_busy() -> bool:
	return not _rest


func reach() -> float:
	return LENGTH * 0.5 * ui


func hit(p: Vector2, slop: float) -> bool:
	var half := Vector2.from_angle(ang) * LENGTH * 0.5 * ui
	var q := Geometry2D.get_closest_point_to_segment(p, position - half, position + half)
	return q.distance_to(p) <= (THICK + 10.0) * ui + slop


func shifted(_offset: Vector2) -> void:
	_rest = false


# ---------------------------------------------------------------- The hand


func grab(at: Vector2) -> void:
	carrier = Callable()  # Taken from the slime's mouth.
	vel = Vector2.ZERO
	spin = 0.0
	_rest = false
	super(at)


func drag_to(mouse: Vector2, mouse_vel: Vector2, delta: float) -> void:
	super(mouse, mouse_vel, delta)
	# It swings a little with the hand.
	ang = lerp_angle(ang, clampf(-mouse_vel.x * 0.0006, -0.6, 0.6), 1.0 - exp(-6.0 * delta))


func release(mouse_vel: Vector2) -> void:
	vel = mouse_vel.limit_length(2600.0)
	spin = clampf(mouse_vel.x * 0.012, -18.0, 18.0) + randf_range(-2.0, 2.0)
	_rest = false
	super(mouse_vel)


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if _fade <= 0.0:
		return
	var half := Vector2.from_angle(ang) * LENGTH * 0.5 * ui
	var w := (THICK + 8.0) * ui
	var a := ((position - half) / 2.0).round() * 2.0
	var b := ((position + half) / 2.0).round() * 2.0
	var side := Vector2.from_angle(ang + PI * 0.5) * w
	var along := Vector2.from_angle(ang) * w * 0.6
	out.append(PackedVector2Array([a - along - side, b + along - side, b + along + side, a - along + side]))


# ---------------------------------------------------------------- Drawing


func _draw() -> void:
	var a := alpha()
	var pop := minf(_age * 6.0, 1.0)
	var k := ui * (0.3 + 0.7 * pop + sin(pop * PI) * 0.2)
	draw_set_transform(Vector2.ZERO, ang, Vector2.ONE)
	var half := LENGTH * 0.5 * k
	var w := THICK * k
	var outline := Color(0.25, 0.16, 0.1, 0.85 * a)
	var bark := Color(0.62, 0.42, 0.24, a)
	# A twig with a leaf near one end.
	var fork := Vector2(half * 0.45, -w * 0.3)
	var twig := fork + Vector2(w * 1.6, -w * 1.8)
	draw_line(fork, twig, outline, w * 0.75 + 2.0 * k, true)
	draw_line(fork, twig, bark, w * 0.55, true)
	var leaf := Shapes.ellipse(twig + Vector2(w * 0.9, -w * 0.5), w * 1.05, w * 0.5, -0.5, 12)
	draw_colored_polygon(leaf, Color(0.3, 0.6, 0.28, a))
	draw_polyline(leaf + PackedVector2Array([leaf[0]]), Color(0.14, 0.32, 0.14, 0.8 * a), maxf(1.0, k), true)
	# The stick: rounded ends, a lighter top edge and a few knots.
	draw_line(Vector2(-half, 0), Vector2(half, 0), outline, w + 2.5 * k, true)
	draw_circle(Vector2(-half, 0), (w + 2.5 * k) * 0.5, outline)
	draw_circle(Vector2(half, 0), (w + 2.5 * k) * 0.5, outline)
	draw_line(Vector2(-half, 0), Vector2(half, 0), bark, w, true)
	draw_circle(Vector2(-half, 0), w * 0.5, Color(0.85, 0.7, 0.5, a))
	draw_circle(Vector2(half, 0), w * 0.5, bark)
	draw_line(Vector2(-half * 0.9, -w * 0.22), Vector2(half * 0.9, -w * 0.22), Color(0.78, 0.58, 0.36, a), w * 0.3, true)
	for x: float in [-0.45, 0.1, 0.7]:
		draw_circle(Vector2(half * x, w * 0.08), w * 0.17, Color(0.42, 0.27, 0.14, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
