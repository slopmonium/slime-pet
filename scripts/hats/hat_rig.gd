class_name HatRig
extends RefCounted
## A hat's physics: how it sits on the head, and its moving parts.
##
## The head gives a "seat" every frame: a Transform3D from hat space (hat
## units) to the stage's world (pixels), turned and tipped with the head and
## sized with the slime. The hat rests on the seat but isn't glued to it:
##
## * it can lift off when the head drops away faster than gravity (the bounce
##   after a landing), then settles back;
## * it tilts with a lag: when the head jerks one way the hat leans the other
##   and rocks back, and it leans a little downhill when the head tips.
##
## And a soft hat (`soft`) is soft all over, like the slime: its "jelly"
## sways, the top lagging behind the head's moves and swinging back, and
## squashes as the head lands and stretches as it leaps. That's two springs
## (the top's sway, and how squashed it is) pushed by how the head speeds up
## and slows down, at about the slime's own wobble; the shaders bend the
## whole mesh by them (`jelly`), the band staying put.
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

const LIFT_SPRING := 600.0  # Pulls a lifted hat back down (per second squared).
const LIFT_DAMP := 4.0
const MAX_LIFT := 0.3  # Highest it lifts, as a share of its height.
const TILT_SPRING := 160.0
const TILT_DAMP := 9.0
const TILT_PUSH := 0.018  # Radians per second squared, per hat unit per second squared.
const MAX_TILT := 0.5
const SLEEP_AFTER := 0.5  # Seconds of calm before it goes to sleep.
const WAKE_PUSH := 250.0  # Wakes when the head accelerates this hard (per pixel of size)...
const WAKE_TURN := 1.2  # ...or turns this fast (radians per second).
const CALM_SPEED := 3.0  # Parts slower than this (hat units per second) are calm.
const MAX_TIP := 0.22  # Toward or away from you: little, or you'd see the hat from above or below.
const SWAY_HZ := 3.0  # How fast the jelly sways...
const SQUASH_HZ := 4.0  # ...and squashes and stretches back (the slime's body wobbles at 5).
const JELLY_DAMPING := 0.25  # Damping ratio (1: not at all bouncy).
const MAX_SWAY := 0.3  # Furthest its top sways, as a share of its height (eased in)...
const MAX_SQUASH := 0.28  # ...and most it squashes or stretches.
const FEEL_RATE := 20.0  # How fast (per second) the parts feel a change in the hat's weight.

var parts: Array[HatPart] = []
var height := 40.0  # The hat's height, hat units.
var rim := 25.0  # The radius of the band it rocks on (hat units).
var pose := Transform3D.IDENTITY  # Where the hat is now: seat, lift and tilt.
var scale := 1.0  # Pixels per hat unit.
## A propeller's turn (radians), and how fast it turns: spin_base radians per
## second, plus spin_per_speed per hat unit per second the hat moves.
var spin := 0.0
var spin_speed := 0.0
var spin_base := 0.0
var spin_per_speed := 0.0
## Whether the whole hat sways and squashes like jelly as the head moves. A
## soft hat (a witch's hat, a sprout) turns it on in its design's build();
## a stiff one (a top hat, a crown) stays solid.
var soft := false

var node_t := PackedVector3Array()
var node_q := PackedVector4Array()
## For the shaders: the jelly's sway of the hat's top (x and z, hat units),
## its squash (y: -0.2 is squashed to 80% of its height) and the height the
## sway is measured at (w).
var jelly := Vector4(0.0, 0.0, 0.0, 40.0)

var _seat := Transform3D.IDENTITY
var _seat_prev := Transform3D.IDENTITY
var _seat_v := Vector3.ZERO
var _seat_a := Vector3.ZERO
var _speed := 0.0
var _lift := 0.0
var _lift_v := 0.0
var _weight := 1.0  # How much of its weight the hat feels: 0 in free fall, 1 at rest.
var _tilt := Vector2.ZERO  # About the seat's x axis, about its z axis.
var _tilt_v := Vector2.ZERO
var _sway := Vector2.ZERO  # The jelly's top, off its rest spot (x, z), hat units.
var _sway_v := Vector2.ZERO
var _squash := 0.0  # Share of its height.
var _squash_v := 0.0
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
	_lift = 0.0
	_lift_v = 0.0
	_weight = 1.0
	_tilt = Vector2.ZERO
	_tilt_v = Vector2.ZERO
	_still_jelly()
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
	var calm := _seat_a.length() < WAKE_PUSH * scale * 0.5 and _lift < 0.01 * scale and absf(_lift_v) < 0.5 * scale and _tilt_v.length() < 0.01
	calm = calm and _sway.length() < 0.05 and _sway_v.length() < CALM_SPEED and absf(_squash) < 0.002 and absf(_squash_v) < 0.02
	for p in parts:
		calm = calm and p.unrest(vel) < CALM_SPEED * scale
	_calm = _calm + delta if calm else 0.0
	if _calm > SLEEP_AFTER:
		_asleep = true
		_still_jelly()
		for p in parts:
			p.freeze(_part_pose(p))


func _step(h: float, seat: Transform3D, body: HatBody) -> void:
	var b := seat.basis.orthonormalized()
	var up := b.y
	# Lift: off the head only when it drops away faster than gravity.
	var rise := GRAVITY.dot(up) - _seat_a.dot(up) - LIFT_SPRING * _lift
	_lift_v += rise * h
	_lift_v *= exp(-LIFT_DAMP * h)
	_lift += _lift_v * h
	if _lift <= 0.0:
		_lift = 0.0
		_lift_v = maxf(_lift_v, 0.0)
	var top := MAX_LIFT * height * scale
	if _lift > top:
		_lift = top
		_lift_v = minf(_lift_v, 0.0)
	# Tilt: lags the head's jerks, and leans downhill sideways. A push along
	# x tips the top the other way (about z); a push toward you tips it back
	# (about x), though not downhill that way: a hat leaning toward you just
	# looks like it's flipping over.
	var push := (_seat_a - GRAVITY) / scale
	var drive := Vector2(-_seat_a.dot(b.z) / scale, push.dot(b.x)) * TILT_PUSH
	_tilt_v += (drive - _tilt * TILT_SPRING) * h
	_tilt_v *= exp(-TILT_DAMP * h)
	_tilt = (_tilt + _tilt_v * h).clamp(Vector2(-MAX_TIP, -MAX_TILT), Vector2(MAX_TIP, MAX_TILT))
	if soft:
		_wobble(h, b)
	# Its weight: gravity, less what the hat is accelerating at. Falling
	# (the head in the air, or the hat lifted off it) it weighs nothing, so
	# a brim doesn't flip up; pushed up (landing) it feels its full weight
	# and the push as well.
	var felt := GRAVITY - _seat_a - (up * rise if _lift > 0.0 else Vector3.ZERO)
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


## Steps the jelly by `h` seconds, on a seat turned by `b`. Like anything
## soft, its top is left behind when the head speeds up, and squashes when
## the head stops falling (or stretches when it leaps or falls).
func _wobble(h: float, b: Basis) -> void:
	var push := (b.transposed() * _seat_a) / scale  # Hat units/s², in the hat's frame.
	var w := TAU * SWAY_HZ
	_sway_v += (-Vector2(push.x, push.z) - _sway * (w * w) - _sway_v * (2.0 * JELLY_DAMPING * w)) * h
	_sway += _sway_v * h
	w = TAU * SQUASH_HZ
	_squash_v += (-push.y / height - _squash * (w * w) - _squash_v * (2.0 * JELLY_DAMPING * w)) * h
	_squash += _squash_v * h
	# Kept to a few times what's shown, so a hard knock can't wind it up.
	var most := MAX_SWAY * height
	_sway = _sway.limit_length(most * 3.0)
	_squash = clampf(_squash, -MAX_SQUASH * 3.0, MAX_SQUASH * 3.0)
	# Eased in toward the limits, never stopping dead at them.
	var shown := _sway
	var len := shown.length()
	if len > 1.0e-6:
		shown *= most * tanh(len / most) / len
	jelly = Vector4(shown.x, MAX_SQUASH * tanh(_squash / MAX_SQUASH), shown.y, height)


func _still_jelly() -> void:
	_sway = Vector2.ZERO
	_sway_v = Vector2.ZERO
	_squash = 0.0
	_squash_v = 0.0
	jelly = Vector4(0.0, 0.0, 0.0, height)


func _place(seat: Transform3D) -> Transform3D:
	var tip := Basis.from_euler(Vector3(_tilt.x, 0.0, _tilt.y))
	return seat * Transform3D(tip, Vector3(0.0, _lift / scale + rest_on_rim(tip, rim), 0.0))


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
