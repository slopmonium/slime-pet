class_name Snowball
extends Toy
## A snowball. The slime rolls them and lobs them at your cursor; grab one
## and throw it back at it. Thrown hard, it bursts into a puff of snow on
## whatever it hits, and tells the app (Toy.happened): "snow_hit" (your
## cursor), "snow_splat" (the slime, `amount` how fast), "snow_burst"
## (anything else). Dropped gently, it sits on the floor until it melts.

const RADIUS := 11.0
const GRAVITY := 1500.0
const BURST := 380.0  # Hitting something faster than this (pixels/second), it bursts.
const SNOW := Color(0.96, 0.98, 1.0)
const SHADE := Color(0.72, 0.8, 0.94)

var vel := Vector2.ZERO
## 0-1: how big it is (it grows as the slime rolls it).
var size := 1.0
## While the slime has it (rolling it, or on its head): returns where it is.
var carrier := Callable()
## Who threw it: "slime" (it's after your cursor), "you" (after the slime), "".
var thrown_by := ""

var _ang := 0.0
var _spin := 0.0
var _grace := 0.0  # Seconds it can't hit the slime that just threw it.
var _rest := false
var _squash := 0.0


func _init() -> void:
	kind = "snowball"
	lifetime = 30.0


func reach() -> float:
	return RADIUS * ui * maxf(size, 0.4)


func is_busy() -> bool:
	return not _rest or held or carrier.is_valid()


## Whether it's lying still on the floor, free to be picked up.
func is_resting() -> bool:
	return _rest and not held and not carrier.is_valid()


## Whether it's flying (thrown by someone).
func is_flying() -> bool:
	return not _rest and not held and not carrier.is_valid() and thrown_by != ""


## Thrown at `v` (pixels/second) by `who`.
func throw(v: Vector2, who: String) -> void:
	carrier = Callable()
	vel = v
	thrown_by = who
	_spin = v.x * 0.02
	_rest = false
	_grace = 0.3 if who == "slime" else 0.0
	touched(who == "you")


func tick(delta: float) -> void:
	_squash = move_toward(_squash, 0.0, delta * 4.0)
	_grace = maxf(0.0, _grace - delta)
	if held:
		return
	if carrier.is_valid():
		var to: Vector2 = carrier.call()
		var was := position
		position = position.lerp(to, 1.0 - exp(-30.0 * delta))
		_ang += (position.x - was.x) / maxf(reach(), 1.0)  # Rolls along.
		vel = Vector2.ZERO
		_rest = false
		return
	if _rest:
		var moved := [position]
		if push_out_of(slime_body()[0], position, reach(), moved) == Vector2.ZERO:
			return
		_rest = false  # The slime bumped into it.
	var r := reach()
	vel.y += GRAVITY * delta
	position += vel * delta
	_ang += _spin * delta
	if thrown_by == "slime" and position.distance_to(cursor_at()) < r + 14.0 * ui:
		_burst(&"snow_hit", cursor_at(), 1.0)
		return
	if position.y + r >= world.end.y:
		position.y = world.end.y - r
		if vel.length() > BURST * ui and thrown_by != "":
			_burst(&"snow_burst", position + Vector2(0.0, r * 0.5), 0.0)
			return
		vel.y = 0.0
		vel.x = move_toward(vel.x, 0.0, 600.0 * delta)
		_spin = vel.x / maxf(r, 1.0)
		if absf(vel.x) < 4.0 * ui:
			_rest = true
			thrown_by = ""
			_squash = 0.15
	var side := 0.0
	if position.x - r < world.position.x:
		side = -1.0
	elif position.x + r > world.end.x:
		side = 1.0
	if side != 0.0:
		position.x = clampf(position.x, world.position.x + r, world.end.x - r)
		if absf(vel.x) > BURST * ui and thrown_by != "":
			_burst(&"snow_burst", position + Vector2(side * r, 0.0), 0.0)
			return
		vel.x = -side * absf(vel.x) * 0.2
	if position.y - r < world.position.y:
		position.y = world.position.y + r
		vel.y = absf(vel.y) * 0.2
	_meet_slime()


## Splat on the slime (or, slow, just rest against it).
func _meet_slime() -> void:
	if _grace > 0.0 or is_queued_for_deletion():
		return
	var info := slime_body()
	var moved := [position]
	var n := push_out_of(info[0], position, reach(), moved)
	if n == Vector2.ZERO:
		return
	var into := -(vel - (info[1] as Vector2)).dot(n)
	if into > 250.0 * ui and thrown_by == "you":
		_burst(&"snow_splat", position - n * reach() * 0.6, into)
		return
	if into > 700.0 * ui and thrown_by != "":
		_burst(&"snow_burst", position, 0.0)  # Squashed flat.
		return
	position = moved[0]
	if into > 0.0:
		vel += n * into


func _burst(what: StringName, at: Vector2, amount: float) -> void:
	happened.emit(what, at, amount)
	queue_free()


# ---------------------------------------------------------------- Other toys


func solids() -> Array[ToyPhysics.Solid]:
	if carrier.is_valid():
		return []
	return [_solid(position, reach(), vel, 0.45 * size * size, 0.15)]


## Thrown hard into another toy, it bursts all over it.
func bumped(_s: ToyPhysics.Solid, dv: Vector2, push: Vector2, speed: float) -> void:
	if speed > BURST * ui and thrown_by != "" and not held:
		_burst(&"snow_burst", position - dv.normalized() * reach() * 0.5, 0.0)
		return
	vel += dv
	position += push
	if dv.length() > 2.0 or push.length() > 0.5:
		_rest = false


func catches_rain() -> bool:
	return not held and not carrier.is_valid()


## Rain melts it a little (and it melts away sooner).
func rained_on(_at: Vector2, _cloud: Toy) -> void:
	size = maxf(0.45, size - 0.004)
	_idle += 0.25


# ---------------------------------------------------------------- The hand


func grab(at: Vector2) -> void:
	carrier = Callable()  # Snatched off the slime's head.
	vel = Vector2.ZERO
	thrown_by = ""
	_rest = false
	super(at)


func release(mouse_vel: Vector2) -> void:
	super(mouse_vel)
	throw(mouse_vel.limit_length(2400.0), "you" if mouse_vel.length() > 200.0 * ui else "")


# ---------------------------------------------------------------- Drawing


func _draw() -> void:
	var a := alpha()
	var pop := minf(_age * 8.0, 1.0)
	var r := RADIUS * ui * size * (0.5 + 0.5 * pop)
	if r < 0.5:
		return
	draw_set_transform(Vector2(0.0, r * _squash * 0.5), 0.0, Vector2(1.0 + _squash, 1.0 - _squash))
	draw_circle(Vector2.ZERO, r + maxf(1.0, 1.3 * ui), Color(0.55, 0.62, 0.78, 0.8 * a))
	draw_circle(Vector2.ZERO, r, Color(SNOW, a))
	# Shade on the lower right, a lumpy crescent.
	var shade := PackedVector2Array()
	for i in 13:
		var t := lerpf(-0.25, PI * 0.85, i / 12.0)
		shade.append(Vector2.from_angle(t) * r * 0.97)
	for i in 13:
		var t := lerpf(PI * 0.85, -0.25, i / 12.0)
		shade.append(Vector2.from_angle(t) * r * 0.72 + Vector2(-0.12, -0.16) * r)
	draw_colored_polygon(shade, Color(SHADE, 0.55 * a))
	# Lumps that turn as it rolls.
	for i in 4:
		var p := Vector2.from_angle(_ang + i * 1.7) * r * (0.35 + 0.12 * (i % 2))
		draw_circle(p, r * 0.13, Color(SHADE, 0.45 * a))
	draw_circle(Vector2(-0.35, -0.38) * r, r * 0.22, Color(1, 1, 1, 0.9 * a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
