class_name HatRig
extends RefCounted
## A hat's physics: how it sits on the head, and its moving parts.
##
## The head gives a "seat" every frame: a Transform3D from hat space (hat
## units) to the stage's world (pixels), turned and tipped with the head and
## sized with the slime. The hat stays on the seat, never lifting off the
## head, but rocks on it a little: when the head jerks one way the hat tips
## a few degrees the other way and rocks back, and it leans a little
## downhill when the head tips.
##
## Its parts (hat_part.gd) are then stepped with their pinned nodes riding on
## the hat, and stay out of the slime's body. All in fixed steps, with the
## seat moving smoothly between frames.
##
## For drawing, the rig numbers every node: 0 is the hat itself (everything
## rigid hangs off it), then each part's nodes in order. node_t / node_q hold,
## for each, the move that takes its rest spot to where it is now
## (world = node_t + scale * node_q * rest), which the mesh is bent by.

const STEP := 1.0 / 120.0
const GRAVITY := Vector3(0.0, -2000.0, 0.0)  # The slime's.
const MAX_NODES := 128  # Must match NODES in shaders/hat_skin.gdshaderinc.

const TILT_SPRING := 160.0
const TILT_DAMP := 9.0
const TILT_PUSH := 0.005  # Radians per second squared, per hat unit per second squared.
const MAX_TILT := 0.1  # Furthest it tips sideways (radians, eased in)...
const SLEEP_AFTER := 0.5  # Seconds of calm before it goes to sleep.
const WAKE_PUSH := 250.0  # Wakes when the head accelerates this hard (per pixel of size)...
const WAKE_TURN := 1.2  # ...or turns this fast (radians per second).
const CALM_SPEED := 3.0  # Parts slower than this (hat units per second) are calm.
const MAX_TIP := 0.06  # ...and toward or away from you.
const FEEL_RATE := 20.0  # How fast (per second) the parts feel a change in the hat's weight.

var parts: Array[HatPart] = []
var height := 40.0  # The hat's height, hat units.
var rim := 25.0  # The radius of the band it rocks on (hat units).
var pose := Transform3D.IDENTITY  # Where the hat is now: seat and tilt.
var scale := 1.0  # Pixels per hat unit.
## A propeller's turn (radians), and how fast it turns: spin_base radians per
## second, plus spin_per_speed per hat unit per second the hat moves.
var spin := 0.0
var spin_speed := 0.0
var spin_base := 0.0
var spin_per_speed := 0.0

var node_t := PackedVector3Array()
var node_q := PackedVector4Array()

var _seat := Transform3D.IDENTITY
var _seat_prev := Transform3D.IDENTITY
var _seat_v := Vector3.ZERO
var _seat_a := Vector3.ZERO
var _speed := 0.0
var _weight := 1.0  # How much of its weight the hat feels: 0 in free fall, 1 at rest.
var _tilt := Vector2.ZERO  # About the seat's x axis, about its z axis (before easing).
var _tilt_v := Vector2.ZERO
var _acc := 0.0
var _placed := false
## Asleep: all has been calm for a while, so the parts just ride on the hat
## as they were, without being simulated, until the head moves sharply.
var _asleep := false
var _calm := 0.0


## Adds a part; its nodes are numbered after those already there.
func add(part: HatPart) -> HatPart:
	part.first = node_count()
	parts.append(part)
	return part


func node_count() -> int:
	var n := 1
	for p in parts:
		n += p.count()
	return n


func is_placed() -> bool:
	return _placed


## Puts the hat on `seat`, at rest.
func reset(seat: Transform3D) -> void:
	_seat = seat
	_seat_prev = seat
	_seat_v = Vector3.ZERO
	_seat_a = Vector3.ZERO
	_weight = 1.0
	_tilt = Vector2.ZERO
	_tilt_v = Vector2.ZERO
	_acc = 0.0
	_asleep = false
	_calm = 0.0
	scale = seat.basis.x.length()
	pose = seat
	for p in parts:
		p.reset(_part_pose(p))
	_placed = true
	_pack()


## Moves everything by `d` (the window moved).
func shift(d: Vector3) -> void:
	_seat.origin += d
	_seat_prev.origin += d
	pose.origin += d
	for p in parts:
		p.shift(d)
	_pack()


## Runs `delta` seconds with the head giving `seat`; parts stay out of the
## slime's `body`.
func update(delta: float, seat: Transform3D, body: HatBody) -> void:
	scale = seat.basis.x.length()
	if not _placed or seat.origin.distance_to(_seat.origin) > 400.0 * scale:
		reset(seat)  # First time, or the slime was put somewhere else.
		return
	_seat_prev = _seat
	_seat = seat
	if delta <= 0.0:
		return
	var vel := (_seat.origin - _seat_prev.origin) / delta
	_seat_a = _seat_a.lerp(((vel - _seat_v) / delta).limit_length(60000.0 * scale), 0.5)
	_seat_v = vel
	_speed = lerpf(_speed, vel.length(), 1.0 - exp(-6.0 * delta))
	var want := spin_base + spin_per_speed * _speed / scale
	spin_speed = lerpf(spin_speed, want, 1.0 - exp(-(2.5 if want > spin_speed else 0.6) * delta))
	spin = fmod(spin + spin_speed * delta, TAU)

	if _asleep:
		var turning := _seat_prev.basis.get_rotation_quaternion().angle_to(_seat.basis.get_rotation_quaternion()) / delta
		if _seat_a.length() < WAKE_PUSH * scale and turning < WAKE_TURN:
			pose = _place(_seat)
			for p in parts:
				p.ride(_part_pose(p), vel)
			_pack()
			return
		_asleep = false
		_calm = 0.0
		_acc = 0.0
	_acc = minf(_acc + delta, STEP * 8.0)
	var steps := floori(_acc / STEP)
	_acc -= steps * STEP
	for i in steps:
		_step(STEP, _seat_prev.interpolate_with(_seat, float(i + 1) / steps), body)
	if steps == 0:
		pose = _place(_seat)
	_settle(delta, vel)
	_pack()


## Goes to sleep once the hat and its parts have been calm for a while.
func _settle(delta: float, vel: Vector3) -> void:
	var calm := _seat_a.length() < WAKE_PUSH * scale * 0.5 and _tilt_v.length() < 0.01
	for p in parts:
		calm = calm and p.unrest(vel) < CALM_SPEED * scale
	_calm = _calm + delta if calm else 0.0
	if _calm > SLEEP_AFTER:
		_asleep = true
		for p in parts:
			p.freeze(_part_pose(p))


func _step(h: float, seat: Transform3D, body: HatBody) -> void:
	var b := seat.basis.orthonormalized()
	# Tilt: lags the head's jerks, and leans downhill sideways. A push along
	# x tips the top the other way (about z); a push toward you tips it back
	# (about x), though not downhill that way: a hat leaning toward you just
	# looks like it's flipping over.
	var push := (_seat_a - GRAVITY) / scale
	var drive := Vector2(-_seat_a.dot(b.z) / scale, push.dot(b.x)) * TILT_PUSH
	_tilt_v += (drive - _tilt * TILT_SPRING) * h
	_tilt_v *= exp(-TILT_DAMP * h)
	# Kept to a few times what's shown, so a hard knock can't wind it up.
	_tilt = (_tilt + _tilt_v * h).clamp(Vector2(-MAX_TIP, -MAX_TILT) * 3.0, Vector2(MAX_TIP, MAX_TILT) * 3.0)
	# Its weight: gravity, less what the hat is accelerating at. Falling
	# (the head in the air) it weighs nothing, so a brim doesn't flip up;
	# pushed up (landing) it feels its full weight and the push as well.
	var felt := GRAVITY - _seat_a
	var weight := clampf(felt.dot(GRAVITY) / GRAVITY.length_squared(), 0.0, 1.0)
	_weight = lerpf(_weight, weight, 1.0 - exp(-FEEL_RATE * h))
	pose = _place(seat)
	for p in parts:
		p.predict(h, _part_pose(p), GRAVITY, scale, _weight)
	for n in HatPart.ITERATIONS:
		for p in parts:
			p.solve(scale, body, n == HatPart.ITERATIONS - 1)
	for p in parts:
		p.finish(h, _part_pose(p).basis.get_rotation_quaternion())


func _place(seat: Transform3D) -> Transform3D:
	# Eased in toward its limits, never stopping dead at them.
	var t := Vector2(MAX_TIP * tanh(_tilt.x / MAX_TIP), MAX_TILT * tanh(_tilt.y / MAX_TILT))
	var tip := Basis.from_euler(Vector3(t.x, 0.0, t.y))
	return seat * Transform3D(tip, Vector3(0.0, rest_on_rim(tip, rim), 0.0))


## How far to raise a hat turned by `turn` so it rests on the lowest point
## of its band (radius `r`), as a hat rocks on its edge rather than sinking
## into the head.
static func rest_on_rim(turn: Basis, r: float) -> float:
	return r * Vector2(turn.x.y, turn.z.y).length()


## Where a part's pinned nodes go: on the hat, turned by the spin if it spins.
func _part_pose(p: HatPart) -> Transform3D:
	if not p.spins:
		return pose
	var turn := Transform3D(Basis(p.spin_axis.normalized(), spin), Vector3.ZERO)
	return pose * Transform3D(Basis.IDENTITY, p.spin_pivot) * turn * Transform3D(Basis.IDENTITY, -p.spin_pivot)


## Fills node_t and node_q for the shaders.
func _pack() -> void:
	node_t.resize(MAX_NODES)
	node_q.resize(MAX_NODES)
	var q := pose.basis.get_rotation_quaternion()
	node_t[0] = pose.origin
	node_q[0] = Vector4(q.x, q.y, q.z, q.w)
	for p in parts:
		for i in p.count():
			var k := p.first + i
			if k >= MAX_NODES:
				return
			var r := p.rot[i]
			node_t[k] = p.x[i] - (r * p.rest[i]) * scale
			node_q[k] = Vector4(r.x, r.y, r.z, r.w)


## The hat's extents on screen (window pixels): `outline` (hat space points
## around its rigid body) plus every part's nodes.
func screen_points(outline: PackedVector3Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for o in outline:
		var w := pose * o
		out.append(Vector2(w.x, -w.y))
	for p in parts:
		p.screen_points(scale, out)
	return out
