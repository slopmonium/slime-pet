class_name SoftBody
extends RefCounted
## The slime's jelly body: a cloud of particles on its surface held together by
## "shape matching" (Müller et al., "Meshless Deformations Based on Shape
## Matching", 2005).
##
## Every step we find the rotation (plus a little volume-preserving stretch)
## that best fits the particles to their rest shape, and pull each particle
## part of the way toward where that fit says it belongs. Low stiffness makes
## wobbly jelly. Each particle hits the floor and walls on its own, so the body
## really squashes on landing, splats against walls and sags when you hold it.
##
## Coordinates are the 3D world's: x right, y UP, z toward the viewer, and
## 1 unit = 1 screen pixel. (body.gd converts to and from screen space.)

const STEP := 1.0 / 120.0  # Fixed simulation step.
const MAX_SPEED := 4500.0
## How fast (rest units/second) a particle that's already past a Surface is
## moved back to it, so two bodies placed inside each other ease apart.
const SURFACE_PUSH := 500.0


## A flat surface something soft is pressing against it with (another slime,
## friends.gd). Its particles stay behind it, like the floor and the walls, but
## not all squashed flat onto it: the side that's `depth` too far over is
## squeezed together smoothly in front of it, so it comes out rounded and
## nothing on it (its face) is cut off. Everything where `normal` * p >
## `offset` is beyond it.
class Surface:
	var normal := Vector3.RIGHT  # Points out of this body.
	var offset := 0.0
	var speed := 0.0  # How fast it moves along `normal`.
	var depth := 0.0  # How far over it the body would reach if it could.

	## How far over the surface (< 0: behind it) something can be that would be
	## `past` over it if nothing were there.
	func limit(past: float) -> float:
		if past <= -depth or depth <= 0.0:
			return minf(past, 0.0)
		var t := minf(past, depth) + depth
		return t - depth - t * t / (4.0 * depth)

var rest := PackedVector3Array()  # Rest shape at unit size, centred on its centre of mass.
## Another shape it can turn into (same particles, also centred), and how far
## it has: 0 is `rest`, 1 is `morph_rest`.
var morph_rest := PackedVector3Array()
var morph := 0.0
var x := PackedVector3Array()  # Particle positions.
var v := PackedVector3Array()  # Particle velocities.
var n := 0
var rest_center := Vector3.ZERO  # Where the centre of mass sits in the original rest points.

# --- Knobs (body.gd changes these as it moves and plays) ---
var scale := 1.0  # Pixels per rest unit.
var target := Basis.IDENTITY  # Extra shape it's trying to make (squash, stretch, lean).
var yaw := 0.0  # Which way it wants to face, in radians (used for spins).
var upright := 6.0  # How fast it rights itself when tipped sideways, per second.
var upright_pitch := 14.0  # ...and when tipped forward/back (keeps its face toward you).
var turn_speed := 10.0  # How fast it turns toward `yaw`.
var hold_drag := 4.0  # Air drag (relative to the hand) while held, so swinging settles.
var hang_support := 0.45  # Share of its weight carried evenly while held, so it dangles but doesn't stretch like gum.
var stiffness_hz := 5.0  # Wobble frequency. Lower = softer jelly.
var wobble_damping := 9.0  # How fast wobbles (changes of shape) die down.
var damping := 1.5  # Damps motion relative to the body's average (slows spinning).
var stretchiness := 0.2  # How much the fit may stretch/squash instead of only rotating.
var gravity := Vector3(0.0, -2000.0, 0.0)
var max_strain := 20.0  # Furthest (rest units) a particle may stray from its goal before being reined in.
var friction := 0.35  # Fraction of sliding speed lost per step when touching floor/walls.
## Damps the whole body's up-and-down motion (per second), for while it rests
## on the floor. Only the centre of mass is slowed: the jelly still wobbles.
var ground_damping := 0.0
var box_min := Vector3(0.0, -720.0, 0.0)  # Floor (y) and left wall (x).
var box_max := Vector3(1280.0, 0.0, 0.0)  # Ceiling (y) and right wall (x).

var surfaces: Array[Surface] = []  # What's pressing against it (besides the box).

# --- Results, updated by step() ---
var com := Vector3.ZERO  # Centre of mass.
var com_vel := Vector3.ZERO
var rot := Quaternion.IDENTITY  # Best-fit rotation of the body.
var floor_contacts := 0  # Particles touching the floor.
var floor_impact := 0.0  # Fastest particle that hit the floor since the last step() call.
var wall_impact := 0.0  # Fastest wall hit, signed (< 0 = left wall).
var holding := false

var _shape := PackedVector3Array()  # The rest shape right now: `rest` blended toward `morph_rest`.
var _shape_morph := -1.0  # The `morph` that _shape was made for.
var _aqq_inv := Basis.IDENTITY
var _aqq_t_inv := Basis.IDENTITY
var _q := PackedVector3Array()
var _e := PackedVector3Array()  # Last step's offset of each particle from its goal.
var _goal := PackedVector3Array()
var _acc := 0.0
var _grab_idx := PackedInt32Array()
var _grab_w := PackedFloat32Array()
var _grab_off := PackedVector3Array()
var _grab_target := Vector3.ZERO
var _grab_prev := Vector3.ZERO
var _hand_vel := Vector3.ZERO


## `points` is the rest shape in rest units; it is re-centred on its centroid
## (which is kept in `rest_center` so meshes can use the same origin).
func setup(points: PackedVector3Array, center: Vector3, px: float) -> void:
	n = points.size()
	rest_center = Vector3.ZERO
	for p in points:
		rest_center += p
	rest_center /= n
	rest = PackedVector3Array()
	for p in points:
		rest.append(p - rest_center)
	scale = px
	x.resize(n)
	v.resize(n)
	_q.resize(n)
	_e.resize(n)
	_goal.resize(n)
	_e.fill(Vector3.ZERO)
	morph_rest = rest.duplicate()
	morph = 0.0
	_shape_morph = -1.0
	_update_shape()
	for i in n:
		x[i] = center + rest[i] * px
		v[i] = Vector3.ZERO
		_goal[i] = x[i]
	com = center
	com_vel = Vector3.ZERO
	rot = Quaternion.IDENTITY


## The other shape it can turn into (see `morph`): the same particles,
## centred on their centre of mass.
func set_morph_shape(points: PackedVector3Array) -> void:
	morph_rest = points
	_shape_morph = -1.0


## Puts every particle right where its shape now says (see `morph`), keeping
## the centre and the motion: an instant change of shape with no wobble.
func snap_to_shape() -> void:
	_update_shape()
	var b := Basis(rot) * target
	for i in n:
		x[i] = com + b * (_shape[i] * scale)


## Moves the whole body (used when it's placed or the screen changes).
func teleport(center: Vector3) -> void:
	var shift := center - com
	for i in n:
		x[i] += shift
		v[i] = Vector3.ZERO
		_goal[i] += shift
	com = center
	com_vel = Vector3.ZERO


## Moves everything by `d`, keeping its motion (and whatever is holding it).
func shift(d: Vector3) -> void:
	for i in n:
		x[i] += d
		_goal[i] += d
	com += d
	_grab_target += d
	_grab_prev += d


func step(delta: float) -> void:
	floor_impact = 0.0
	wall_impact = 0.0
	_prepare_target()
	if holding and delta > 0.0:
		_hand_vel = _hand_vel.lerp((_grab_target - _grab_prev) / delta, 0.5)
		_grab_prev = _grab_target
	_acc = minf(_acc + delta, STEP * 6.0)
	while _acc >= STEP:
		_acc -= STEP
		_substep(STEP)
	_update_com()


func add_velocity(dv: Vector3) -> void:
	for i in n:
		v[i] += dv


## Sets it spinning in the screen's plane, `omega` radians/second (> 0
## clockwise on screen): a somersault.
func spin(omega: float) -> void:
	for i in n:
		var d := x[i] - com
		v[i] += Vector3(d.y, -d.x, 0.0) * omega


## A squash (amount > 0) or stretch (< 0) kick, like being bopped on the head.
func squeeze(amount: float) -> void:
	for i in n:
		var d := x[i] - com
		v[i] += Vector3(d.x, -d.y, d.z) * amount


## A side-to-side jiggle kick: the top goes one way, the bottom the other.
func wobble(amount: float) -> void:
	for i in n:
		v[i].x += (x[i].y - com.y) * amount


## Pushes particles near `at` (screen-plane distance), e.g. a poke or a rub.
## `inward` pushes toward the centre (a dent); `dv` pushes in a direction.
func push(at: Vector3, radius: float, dv: Vector3, inward := 0.0) -> void:
	for i in n:
		var d := Vector2(x[i].x - at.x, x[i].y - at.y).length()
		if d >= radius or x[i].z < com.z - radius * 0.3:
			continue
		var f := 1.0 - d / radius
		f *= f
		v[i] += dv * f + (com - x[i]).normalized() * inward * f


## Picks the body up by the scruff: the particles near the top of the body,
## around the cursor's x, get pulled along with the cursor (keeping their
## current offset from it, so nothing jumps). The rest dangles below.
func grab(at: Vector3) -> void:
	var top := -INF
	for i in n:
		top = maxf(top, x[i].y)
	var span := maxf(screen_rect().size.x, 1.0)
	var ranked: Array[Vector2] = []
	for i in n:
		var d := absf(x[i].x - at.x) / span * 40.0 + (top - x[i].y) + absf(x[i].z - com.z) * 0.6
		ranked.append(Vector2(d, i))
	ranked.sort()
	_grab_idx.clear()
	_grab_w.clear()
	_grab_off.clear()
	var count := 9
	for k in count:
		var i := int(ranked[k].y)
		_grab_idx.append(i)
		_grab_w.append(lerpf(0.8, 0.35, float(k) / count))
		_grab_off.append(x[i] - at)
	_grab_target = at
	_grab_prev = at
	_hand_vel = Vector3.ZERO
	holding = true


func move_grab(target_pos: Vector3) -> void:
	_grab_target = target_pos


func release(throw_vel: Vector3) -> void:
	holding = false
	add_velocity((throw_vel - com_vel) * 0.6)


## Where a point given in rest units (relative to the centre) is right now.
func body_to_world(p: Vector3) -> Vector3:
	return com + Basis(rot) * (p * scale)


## Each particle's offset from its rest spot (in the shape it's in now, see
## `morph`), in rest units with the body's rotation removed. The vertex
## shader blends these to bend the mesh.
func displacements() -> PackedVector3Array:
	_update_shape()
	var out := PackedVector3Array()
	out.resize(n)
	var inv := Basis(rot).transposed()
	var k := 1.0 / scale
	for i in n:
		out[i] = inv * (x[i] - com) * k - _shape[i]
	return out


## Bounding box of the particles in screen coordinates (y down).
func screen_rect() -> Rect2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in n:
		var p := Vector2(x[i].x, -x[i].y)
		lo = lo.min(p)
		hi = hi.max(p)
	return Rect2(lo, hi - lo)


## Where the particles would be with nothing pressing on them (screen
## coordinates): the shape it's trying to get back to.
func screen_goals() -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(n)
	for i in n:
		out[i] = Vector2(_goal[i].x, -_goal[i].y)
	return out


func screen_points() -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(n)
	for i in n:
		out[i] = Vector2(x[i].x, -x[i].y)
	return out


## Blends the rest shape toward `morph_rest`, if `morph` changed.
func _update_shape() -> void:
	if morph == _shape_morph:
		return
	_shape_morph = morph
	_shape.resize(n)
	var cx := Vector3.ZERO
	var cy := Vector3.ZERO
	var cz := Vector3.ZERO
	for i in n:
		var q := rest[i].lerp(morph_rest[i], morph)
		_shape[i] = q
		cx += q * q.x
		cy += q * q.y
		cz += q * q.z
	_aqq_inv = Basis(cx, cy, cz).inverse()


func _prepare_target() -> void:
	_update_shape()
	for i in n:
		_q[i] = target * (_shape[i] * scale)
	# Inverse of sum(q q^T) for the current target shape: (s^2 T Aqq T^T)^-1.
	var ti := target.inverse()
	_aqq_t_inv = ti.transposed() * _aqq_inv * ti * (1.0 / (scale * scale))


func _substep(h: float) -> void:
	var c := Vector3.ZERO
	var cv := Vector3.ZERO
	for i in n:
		c += x[i]
		cv += v[i]
	c /= n
	cv /= n
	# Resting on the floor: the body as a whole settles instead of bobbing.
	# (Changing cv moves every particle's velocity by the same amount below,
	# so the jiggle relative to the centre is untouched.)
	var cv_free := cv
	if ground_damping > 0.0:
		cv.y *= exp(-ground_damping * h)

	# How the particles are arranged now, compared to the target shape.
	var ax := Vector3.ZERO
	var ay := Vector3.ZERO
	var az := Vector3.ZERO
	for i in n:
		var d := x[i] - c
		var q := _q[i]
		ax += d * q.x
		ay += d * q.y
		az += d * q.z
	var apq := Basis(ax, ay, az)
	rot = _extract_rotation(apq, rot)

	# Goal: the best-fit rotation, nudged upright (and toward `yaw`), times a
	# bit of the best-fit stretch with its volume kept the same.
	var goal_rot := _right_itself(rot, h)
	var g := Basis(goal_rot)
	if stretchiness > 0.0:
		var stretch := Basis(rot).transposed() * (apq * _aqq_t_inv)
		var det := stretch.determinant()
		if det > 0.05:
			stretch = stretch * (1.0 / pow(det, 1.0 / 3.0))
			var s := stretchiness
			g = g * Basis(Vector3.RIGHT.lerp(stretch.x, s), Vector3.UP.lerp(stretch.y, s), Vector3.BACK.lerp(stretch.z, s))

	var a := pow(TAU * stiffness_hz * h, 2.0) / h
	var damp := exp(-damping * h)
	var kd := 1.0 - exp(-wobble_damping * h)
	var gh := gravity * h * (1.0 - hang_support if holding else 1.0)
	var zfix := Vector3(0.0, 0.0, -c.z * 3.0 * h)  # Stay near the z = 0 plane.
	for i in n:
		_goal[i] = c + g * _q[i]
		var e := x[i] - _goal[i]
		var vi := v[i] - e * a - (e - _e[i]) * (kd / h)
		_e[i] = e
		v[i] = cv + (vi - cv_free) * damp + gh + zfix

	if holding:
		var keep_rel := exp(-hold_drag * h)
		for i in n:
			v[i] = _hand_vel + (v[i] - _hand_vel) * keep_rel
		for k in _grab_idx.size():
			var i := _grab_idx[k]
			var want := (_grab_target + _grab_off[k] - x[i]) / h
			v[i] = v[i].lerp(want, _grab_w[k])

	for s in surfaces:
		s.offset += s.speed * h
	floor_contacts = 0
	var keep := 1.0 - friction
	var lim := max_strain * scale
	var drift := cv * h
	for i in n:
		var vi := v[i]
		if vi.length_squared() > MAX_SPEED * MAX_SPEED:
			vi = vi.normalized() * MAX_SPEED
		var p := x[i] + vi * h
		# Strain limit: a particle can't get too far from where the body's
		# shape says it should be, so hard shakes can't pull it into a noodle.
		var e := p - (_goal[i] + drift)
		var el := e.length()
		if el > lim:
			p -= e * ((el - lim) / el * 0.5)
			vi = (p - x[i]) / h
		for s in surfaces:
			var past := p.dot(s.normal) - s.offset
			var want := (_goal[i] + drift).dot(s.normal) - s.offset
			past -= s.limit(want) if want > -s.depth else 0.0
			if past > 0.0:
				var into := maxf(vi.dot(s.normal) - s.speed, 0.0)
				p -= s.normal * minf(past, (into + SURFACE_PUSH * scale) * h)
				vi -= s.normal * into
		if p.y <= box_min.y:
			floor_impact = maxf(floor_impact, -vi.y)
			p.y = box_min.y
			vi.y = maxf(vi.y, 0.0)
			vi.x *= keep
			vi.z *= keep
			floor_contacts += 1
		elif p.y > box_max.y:
			p.y = box_max.y
			vi.y = minf(vi.y, 0.0)
		if p.x < box_min.x:
			if -vi.x > absf(wall_impact):
				wall_impact = vi.x
			p.x = box_min.x
			vi.x = maxf(vi.x, 0.0)
			vi.y *= keep
		elif p.x > box_max.x:
			if vi.x > absf(wall_impact):
				wall_impact = vi.x
			p.x = box_max.x
			vi.x = minf(vi.x, 0.0)
			vi.y *= keep
		x[i] = p
		v[i] = vi


func _update_com() -> void:
	var c := Vector3.ZERO
	var cv := Vector3.ZERO
	for i in n:
		c += x[i]
		cv += v[i]
	com = c / n
	com_vel = cv / n


## Turns `q` a little toward standing upright and facing `yaw`, at a
## different rate around each of the body's own axes.
func _right_itself(q: Quaternion, h: float) -> Quaternion:
	var up := Quaternion(Vector3.UP, yaw)
	var d := up.inverse() * q
	if d.w < 0.0:
		d = -d
	var angle := 2.0 * acos(clampf(d.w, -1.0, 1.0))
	var s := sqrt(maxf(0.0, 1.0 - d.w * d.w))
	if s < 1.0e-6:
		return up
	var rv := Vector3(d.x, d.y, d.z) / s * angle
	rv.x *= exp(-upright_pitch * h)
	rv.y *= exp(-turn_speed * h)
	rv.z *= exp(-upright * h)
	var a := rv.length()
	if a < 1.0e-6:
		return up
	return up * Quaternion(rv / a, a)


## Rotation part of a 3x3 matrix, warm-started from last step's answer
## (Müller et al., "A Robust Method to Extract the Rotational Part of
## Deformations", 2016).
static func _extract_rotation(a: Basis, q: Quaternion) -> Quaternion:
	for i in 4:
		var r := Basis(q)
		var omega := r.x.cross(a.x) + r.y.cross(a.y) + r.z.cross(a.z)
		omega /= absf(r.x.dot(a.x) + r.y.dot(a.y) + r.z.dot(a.z)) + 1.0e-9
		var w := omega.length()
		if w < 1.0e-9:
			break
		q = (Quaternion(omega / w, w) * q).normalized()
	return q
