class_name PaperPlane
extends Toy
## A paper plane. It glides: lift grows with its speed and curves its path
## upward, so a gentle throw sails down in long swoops, and a hard one pulls
## up into a loop-the-loop before it settles into a glide. It skids to a stop
## on the floor. The slime can carry it on its head and catch it.
##
## Rain soaks it (`wet`): soggy paper is heavier, drags more and lifts less,
## so it slows and sinks; it dries out again in a few seconds. It weighs
## next to nothing, so it bounces off other toys and barely nudges a block.
## It flies through the air, so a kite's breeze (Toy.air) carries it along.
##
## With 3D extras on (`Toy.in_3d`) it's a folded paper dart in 3D
## (paper_plane_model.gd); off, a flat drawing. Its whoosh is drawn flat
## either way.

const LENGTH := 44.0
const GRAVITY := 800.0
const GLIDE_SPEED := 300.0  # Speed at which lift holds it up.
const GLIDE_RATIO := 5.0  # Lift over drag.
const MAX_LIFT := 10.0  # In g's.
const DRY_TIME := 6.0  # Seconds for a soaked plane to dry out.

var vel := Vector2.ZERO
## 0-1: how soaked it is (rain).
var wet := 0.0
var facing := 1.0  # 1: nose to the right, -1: to the left.
## While the slime carries it: returns [Vector2 where, float angle]. Unset
## (an empty Callable) while it's loose.
var carrier := Callable()

var _ang := 0.0  # Which way the nose points (radians).
var _rest := false
var _trail: Array[Vector2] = []
var _trail_t := 0.0
var _model: PaperPlaneModel = null  # The 3D plane (null: drawn flat).


func _init() -> void:
	kind = "plane"
	lifetime = 30.0


## Whether it's in the air on its own (not carried, held or lying down).
func is_flying() -> bool:
	return not held and not carrier.is_valid() and not _rest and not _on_floor()


func is_resting() -> bool:
	return _rest


func is_busy() -> bool:
	return not _rest


func reach() -> float:
	return LENGTH * 0.45 * ui


## Sends it off at `v` (pixels/second).
func launch(v: Vector2) -> void:
	carrier = Callable()
	vel = v
	if absf(v.x) > 1.0:
		facing = signf(v.x)
	_rest = false


func _process(delta: float) -> void:
	super(delta)
	if in_3d != (_model != null):
		if _model != null:
			_model.queue_free()
			_model = null
		else:
			_model = PaperPlaneModel.new()
			_model.z_index = 0  # In among the other toys, like the flat one.
			add_child(_model)
	if _model != null:
		var a := alpha()
		_model.modulate = Color(a, a, a, a)  # The stage's picture is premultiplied.
		_model.show_plane(position, _ang, facing, _length(), maxf(1.0, 1.4 * ui), is_flying(), wet, minf(delta, 0.05))


func tick(delta: float) -> void:
	_trail_t -= delta
	wet = maxf(0.0, wet - delta / DRY_TIME)
	if held:
		return
	if carrier.is_valid():
		var pose: Array = carrier.call()
		var was := position
		position = position.lerp(pose[0], 1.0 - exp(-40.0 * delta))
		_ang = lerp_angle(_ang, pose[1] if facing > 0.0 else PI - pose[1], 1.0 - exp(-20.0 * delta))
		vel = (position - was) / maxf(delta, 0.001)
		_rest = false
		_trail.clear()
		return
	if _rest:
		return
	for i in 4:
		_step(delta / 4.0)
	if vel.length() > 120.0 * ui:
		_ang = vel.angle()
	if _trail_t <= 0.0:
		_trail_t = 0.03
		_trail.push_front(position)
		if _trail.size() > 10 or vel.length() < 200.0 * ui:
			_trail.pop_back()


func _step(h: float) -> void:
	var g := GRAVITY * ui * (1.0 + 0.6 * wet)  # Soggy paper is heavy...
	# It flies through the air, so in a breeze (`air`) a tailwind carries it
	# and a headwind lifts it.
	var through := vel - air
	var speed := through.length()
	var acc := Vector2(0.0, g)
	if speed > 1.0:
		var k := GRAVITY * ui / pow(GLIDE_SPEED * ui, 2.0)
		var dir := through / speed
		var lift := Vector2(dir.y, -dir.x) * facing * minf(k * speed * speed, MAX_LIFT * g) * (1.0 - 0.55 * wet)  # ...and limp.
		acc += lift - dir * k / GLIDE_RATIO * (1.0 + 3.0 * wet) * speed * speed
	vel += acc * h
	position += vel * h
	var r := 4.0 * ui
	if position.y + r > world.end.y:
		# Skids along the floor.
		position.y = world.end.y - r
		vel.y = minf(vel.y, 0.0) * 0.2
		vel.x = move_toward(vel.x, 0.0, 900.0 * ui * h)
		if absf(vel.x) < 25.0 * ui and vel.y > -20.0:
			_rest = true
			vel = Vector2.ZERO
			_ang = 0.0 if facing > 0.0 else PI
	if position.x - r < world.position.x or position.x + r > world.end.x:
		# Bumps its nose on the edge of the screen and turns round.
		var left := position.x - r < world.position.x
		position.x = world.position.x + r if left else world.end.x - r
		vel.x = absf(vel.x) * 0.35 * (1.0 if left else -1.0)
		facing = 1.0 if left else -1.0
	if position.y - r < world.position.y:
		position.y = world.position.y + r
		vel.y = absf(vel.y) * 0.3


func _on_floor() -> bool:
	return position.y >= world.end.y - 5.0 * ui


func shifted(offset: Vector2) -> void:
	for i in _trail.size():
		_trail[i] += offset


# ---------------------------------------------------------------- Other toys


func solids() -> Array[ToyPhysics.Solid]:
	if carrier.is_valid():
		return []
	return [_solid(position, 6.0 * ui, vel, 0.04, 0.2)]


func bumped(_s: ToyPhysics.Solid, dv: Vector2, push: Vector2, _speed: float) -> void:
	if held:
		return
	vel += dv
	position += push
	if dv.length() > 2.0 or push.length() > 0.5:
		_rest = false
		if absf(vel.x) > 30.0 * ui:
			facing = signf(vel.x)


func catches_rain() -> bool:
	return not held and not carrier.is_valid()


## Rain lands all along its wings, not just where it bumps into things.
func rain_shape() -> Array[ToyPhysics.Solid]:
	var out: Array[ToyPhysics.Solid] = []
	var along := Vector2.from_angle(_ang) * _length() * 0.32
	for k: float in [-1.0, 0.0, 1.0]:
		out.append(ToyPhysics.Solid.new(position + along * k, _length() * 0.2, vel, 0.0, 0.0))
	return out


## Each drop knocks it down a little and soaks in.
func rained_on(_at: Vector2, _cloud: Toy) -> void:
	wet = minf(1.0, wet + 0.12)
	if not _rest:
		vel = vel * 0.95 + Vector2(0.0, 30.0 * ui)


# ---------------------------------------------------------------- The hand


func grab(at: Vector2) -> void:
	carrier = Callable()  # Taken off the slime's head.
	_rest = false
	_trail.clear()
	super(at)


func drag_to(mouse: Vector2, mouse_vel: Vector2, delta: float) -> void:
	super(mouse, mouse_vel, delta)
	if absf(mouse_vel.x) > 60.0:
		facing = signf(mouse_vel.x)
	var aim := mouse_vel.angle() if mouse_vel.length() > 250.0 else (0.0 if facing > 0.0 else PI)
	_ang = lerp_angle(_ang, aim, 1.0 - exp(-10.0 * delta))


func release(mouse_vel: Vector2) -> void:
	var v := mouse_vel.limit_length(1500.0 * ui)
	if v.length() < 150.0 * ui:
		v = Vector2(facing * 150.0 * ui, -20.0 * ui)  # A gentle push off.
	launch(v)
	super(mouse_vel)


# ---------------------------------------------------------------- Drawing


func _draw() -> void:
	var a := alpha()
	# A whoosh behind it while it's fast.
	for i in range(1, _trail.size()):
		var k := 1.0 - float(i) / _trail.size()
		draw_line(_trail[i - 1] - position, _trail[i] - position, Color(0.6, 0.66, 0.82, 0.5 * k * a), 2.0 * ui * k, true)
	if _model != null:
		return  # The 3D one.
	var l := _length()
	# Drawn nose to the right, wing on top and the folded keel underneath;
	# mirrored when it faces left, so the keel stays on the side away from
	# its lift (underneath, unless it's upside down in a loop).
	draw_set_transform(Vector2.ZERO, _ang, Vector2(1.0, facing))
	var nose := Vector2(l * 0.5, 0.0)
	var tail := -l * 0.5
	var wing := PackedVector2Array([nose, Vector2(tail, -l * 0.3), Vector2(tail + l * 0.12, l * 0.02)])
	var keel := PackedVector2Array([nose, Vector2(tail + l * 0.1, l * 0.02), Vector2(tail + l * 0.05, l * 0.19)])
	var line := Color(0.3, 0.33, 0.45, 0.9 * a)
	var w := maxf(1.0, 1.4 * ui)
	var soak := Color(0.72, 0.78, 0.9)  # Wet paper goes dark and see-through-ish.
	draw_colored_polygon(keel, Color(Color(0.78, 0.84, 0.95).lerp(soak, wet * 0.6), a))
	draw_polyline(keel + PackedVector2Array([keel[0]]), line, w, true)
	draw_colored_polygon(wing, Color(Color(1.0, 1.0, 0.99).lerp(soak, wet * 0.6), a))
	draw_polyline(wing + PackedVector2Array([wing[0]]), line, w, true)
	# The centre fold, and a stripe for a bit of character.
	draw_line(nose, Vector2(tail + l * 0.12, l * 0.02), Color(line, 0.5 * a), w * 0.8, true)
	draw_line(Vector2(tail + l * 0.2, -l * 0.18), Vector2(tail + l * 0.36, -l * 0.2), Color(1.0, 0.45, 0.5, 0.9 * a), w * 1.6, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## How long it is, in pixels: it pops in small, overshoots and settles.
func _length() -> float:
	var pop := minf(_age * 5.0, 1.0)
	return LENGTH * ui * (0.3 + 0.7 * pop + sin(pop * PI) * 0.15)
