class_name BoxWorld
extends RefCounted
## A tiny rigid-body solver for boxes, after Erin Catto's Box2D-Lite: boxes
## collide (separating axes, then clipping for up to two contact points),
## and contacts are solved by sequential impulses with warm starting (each
## contact starts from the push it needed last step), which is what lets a
## stack of blocks stand still instead of jittering apart.
##
## Static boxes (the floor, the walls) have no inverse mass. A `driven` body
## is moved from outside each frame (the slime, an ellipse: `round`): it
## shoves the blocks, and what they push back with is thrown away. One box
## at a time can be dragged by a soft spring (the hand).
## The engine's own 2D physics isn't built in (see build/custom.py), so the
## blocks use this.

const ALLOWED_PENETRATION := 0.5  # Pixels.
const BIAS := 0.2  # Share of any overlap pushed apart per step.
const MAX_SPEED := 2400.0  # Pixels/second: faster and a block could pass through another.

class Box:
	var p := Vector2.ZERO  # Middle.
	var a := 0.0  # Angle.
	var v := Vector2.ZERO
	var w := 0.0  # Angular velocity.
	var h := Vector2.ONE  # Half size.
	var im := 0.0  # 1 / mass (0: static or kinematic).
	var ii := 0.0  # 1 / moment of inertia.
	var friction := 0.6
	var active := true  # Left out of the simulation while false (carried).
	var driven := false  # Moved from outside (see above).
	var round := false  # An ellipse with radii `h` (and no turning), not a box.

	func _init(half: Vector2, density := 0.0) -> void:
		h = half
		if density > 0.0:
			var m := density * 4.0 * half.x * half.y
			im = 1.0 / m
			ii = 1.0 / (m * (4.0 * half.x * half.x + 4.0 * half.y * half.y) / 12.0)

	func corners() -> PackedVector2Array:
		var x := Vector2(cos(a), sin(a))
		var y := Vector2(-x.y, x.x)
		return PackedVector2Array([p - x * h.x - y * h.y, p + x * h.x - y * h.y, p + x * h.x + y * h.y, p - x * h.x + y * h.y])

	func aabb() -> Rect2:
		if round:
			return Rect2(p - h, h * 2.0)
		var c := absf(cos(a))
		var s := absf(sin(a))
		var e := Vector2(c * h.x + s * h.y, s * h.x + c * h.y)
		return Rect2(p - e, e * 2.0)

	func has_point(q: Vector2, slop := 0.0) -> bool:
		var l := (q - p).rotated(-a)
		return absf(l.x) <= h.x + slop and absf(l.y) <= h.y + slop

	func speed() -> float:
		return v.length() + absf(w) * maxf(h.x, h.y)

	## Whether the simulation moves it.
	func moves() -> bool:
		return im > 0.0 and active and not driven


class Contact:
	var p := Vector2.ZERO
	var n := Vector2.ZERO  # From box A to box B.
	var sep := 0.0
	var r1 := Vector2.ZERO
	var r2 := Vector2.ZERO
	var pn := 0.0  # Accumulated normal impulse.
	var pt := 0.0  # Accumulated friction impulse.
	var mn := 0.0
	var mt := 0.0
	var bias := 0.0
	var key := Vector2.ZERO  # Where it is on box A, to match it up next step.


var boxes: Array[Box] = []
var gravity := Vector2(0.0, 1800.0)
var iterations := 10

## Dragging: the box (index, -1 for none), the point held (on the box) and
## where the hand is.
var drag := -1
var drag_at := Vector2.ZERO
var drag_to := Vector2.ZERO

var _arbiters := {}  # i * 1024 + j -> [i, j, Array[Contact]]
var _dr := Vector2.ZERO
var _dm := PackedFloat32Array([0, 0, 0])
var _dc := Vector2.ZERO
var _dg := 0.0
var _di := Vector2.ZERO
var _dmax := 0.0


## Forgets what the contacts needed last step: call it after changing the
## order of `boxes`.
func forget_contacts() -> void:
	_arbiters.clear()


func step(dt: float) -> void:
	var inv_dt := 1.0 / dt
	_find_contacts()
	for b in boxes:
		if b.moves():
			b.v += gravity * dt
			b.v *= 1.0 / (1.0 + dt * 0.05)
			b.w *= 1.0 / (1.0 + dt * 0.4)
	for key: int in _arbiters:
		_prestep(_arbiters[key], inv_dt)
	var dragging := drag >= 0 and drag < boxes.size() and boxes[drag].moves()
	if dragging:
		_drag_prestep(dt)
	for it in iterations:
		for key: int in _arbiters:
			_apply(_arbiters[key])
		if dragging:
			_drag_apply()
	for b in boxes:
		if b.moves():
			b.v = b.v.limit_length(MAX_SPEED)
			b.p += b.v * dt
			b.a += b.w * dt


## How fast the fastest box is moving (pixels/second, spin included).
func max_speed() -> float:
	var m := 0.0
	for b in boxes:
		if b.moves():
			m = maxf(m, b.speed())
	return m


func _find_contacts() -> void:
	var n := boxes.size()
	var bounds: Array[Rect2] = []
	var moving: Array[bool] = []
	for b in boxes:
		bounds.append(b.aabb())
		moving.append(b.moves())
	for i in n:
		var a := boxes[i]
		for j in range(i + 1, n):
			var b := boxes[j]
			var key := i * 1024 + j
			if not (moving[i] or moving[j]) or not a.active or not b.active or not bounds[i].intersects(bounds[j]):
				if not _arbiters.is_empty():
					_arbiters.erase(key)
				continue
			var cs := _collide_round(a, b) if a.round or b.round else _collide(a, b)
			if cs.is_empty():
				_arbiters.erase(key)
				continue
			for c in cs:
				c.key = (c.p - a.p).rotated(-a.a)
			if _arbiters.has(key):
				# Warm start: carry over what each contact needed last step.
				for c in cs:
					for o: Contact in _arbiters[key][2]:
						if c.key.distance_squared_to(o.key) < 9.0:
							c.pn = o.pn
							c.pt = o.pt
							break
			_arbiters[key] = [i, j, cs]


func _prestep(arb: Array, inv_dt: float) -> void:
	var a := boxes[arb[0]]
	var b := boxes[arb[1]]
	for c: Contact in arb[2]:
		c.r1 = c.p - a.p
		c.r2 = c.p - b.p
		var rn1 := c.r1.dot(c.n)
		var rn2 := c.r2.dot(c.n)
		var kn := a.im + b.im + a.ii * (c.r1.dot(c.r1) - rn1 * rn1) + b.ii * (c.r2.dot(c.r2) - rn2 * rn2)
		c.mn = 1.0 / kn
		var t := Vector2(c.n.y, -c.n.x)
		var rt1 := c.r1.dot(t)
		var rt2 := c.r2.dot(t)
		var kt := a.im + b.im + a.ii * (c.r1.dot(c.r1) - rt1 * rt1) + b.ii * (c.r2.dot(c.r2) - rt2 * rt2)
		c.mt = 1.0 / kt
		c.bias = -BIAS * inv_dt * minf(0.0, c.sep + ALLOWED_PENETRATION)
		var imp := c.n * c.pn + t * c.pt
		a.v -= imp * a.im
		a.w -= a.ii * c.r1.cross(imp)
		b.v += imp * b.im
		b.w += b.ii * c.r2.cross(imp)


func _apply(arb: Array) -> void:
	var a := boxes[arb[0]]
	var b := boxes[arb[1]]
	var mu := sqrt(a.friction * b.friction)
	for c: Contact in arb[2]:
		var dv := b.v + Vector2(-b.w * c.r2.y, b.w * c.r2.x) - a.v - Vector2(-a.w * c.r1.y, a.w * c.r1.x)
		var vn := dv.dot(c.n)
		var dpn := c.mn * (-vn + c.bias)
		var pn0 := c.pn
		c.pn = maxf(pn0 + dpn, 0.0)
		dpn = c.pn - pn0
		var imp := c.n * dpn
		a.v -= imp * a.im
		a.w -= a.ii * c.r1.cross(imp)
		b.v += imp * b.im
		b.w += b.ii * c.r2.cross(imp)
		dv = b.v + Vector2(-b.w * c.r2.y, b.w * c.r2.x) - a.v - Vector2(-a.w * c.r1.y, a.w * c.r1.x)
		var t := Vector2(c.n.y, -c.n.x)
		var dpt := c.mt * -dv.dot(t)
		var limit := mu * c.pn
		var pt0 := c.pt
		c.pt = clampf(pt0 + dpt, -limit, limit)
		dpt = c.pt - pt0
		imp = t * dpt
		a.v -= imp * a.im
		a.w -= a.ii * c.r1.cross(imp)
		b.v += imp * b.im
		b.w += b.ii * c.r2.cross(imp)


# ---------------------------------------------------------------- Dragging
# A soft spring from a point on the box to the hand (like Box2D's mouse
# joint), strong but not infinitely so: a held block still bumps others.


func _drag_prestep(dt: float) -> void:
	var b := boxes[drag]
	var mass := 1.0 / b.im
	var omega := TAU * 5.0
	var d := 2.0 * mass * 0.7 * omega
	var k := mass * omega * omega
	_dg = dt * (d + dt * k)
	_dg = 1.0 / _dg if _dg != 0.0 else 0.0
	var beta := dt * k * _dg
	_dr = drag_at.rotated(b.a)
	var k11 := b.im + b.ii * _dr.y * _dr.y + _dg
	var k12 := -b.ii * _dr.x * _dr.y
	var k22 := b.im + b.ii * _dr.x * _dr.x + _dg
	var det := k11 * k22 - k12 * k12
	det = 1.0 / det if det != 0.0 else 0.0
	_dm = PackedFloat32Array([k22 * det, -k12 * det, k11 * det])
	_dc = (b.p + _dr - drag_to) * beta
	_di = Vector2.ZERO
	_dmax = mass * 9000.0 * dt
	b.w *= 0.96  # Keeps it from spinning round the hand.


func _drag_apply() -> void:
	var b := boxes[drag]
	var cdot := b.v + Vector2(-b.w * _dr.y, b.w * _dr.x)
	var rhs := -(cdot + _dc + _di * _dg)
	var imp := Vector2(_dm[0] * rhs.x + _dm[1] * rhs.y, _dm[1] * rhs.x + _dm[2] * rhs.y)
	var old := _di
	_di += imp
	if _di.length() > _dmax:
		_di = _di.normalized() * _dmax
	imp = _di - old
	b.v += imp * b.im
	b.w += b.ii * _dr.cross(imp)


# ---------------------------------------------------------------- Collision
# Box against box (Box2D-Lite's Collide): find the axis they overlap least
# along; the face of one box on that axis is the reference, the other box's
# edge nearest it is clipped to it, giving up to two contact points.


func _collide(a: Box, b: Box) -> Array[Contact]:
	var out: Array[Contact] = []
	var ha := a.h
	var hb := b.h
	var a1 := Vector2(cos(a.a), sin(a.a))
	var a2 := Vector2(-a1.y, a1.x)
	var b1 := Vector2(cos(b.a), sin(b.a))
	var b2 := Vector2(-b1.y, b1.x)
	var dp := b.p - a.p
	var da := Vector2(dp.dot(a1), dp.dot(a2))
	var db := Vector2(dp.dot(b1), dp.dot(b2))
	var c11 := absf(a1.dot(b1))
	var c12 := absf(a1.dot(b2))
	var c21 := absf(a2.dot(b1))
	var c22 := absf(a2.dot(b2))
	var face_a := Vector2(absf(da.x) - ha.x - (c11 * hb.x + c12 * hb.y), absf(da.y) - ha.y - (c21 * hb.x + c22 * hb.y))
	if face_a.x > 0.0 or face_a.y > 0.0:
		return out
	var face_b := Vector2(absf(db.x) - (c11 * ha.x + c21 * ha.y) - hb.x, absf(db.y) - (c12 * ha.x + c22 * ha.y) - hb.y)
	if face_b.x > 0.0 or face_b.y > 0.0:
		return out
	var axis := 0
	var sep := face_a.x
	var normal := a1 if da.x > 0.0 else -a1
	if face_a.y > 0.95 * sep + 0.01 * ha.y:
		axis = 1
		sep = face_a.y
		normal = a2 if da.y > 0.0 else -a2
	if face_b.x > 0.95 * sep + 0.01 * hb.x:
		axis = 2
		sep = face_b.x
		normal = b1 if db.x > 0.0 else -b1
	if face_b.y > 0.95 * sep + 0.01 * hb.y:
		axis = 3
		sep = face_b.y
		normal = b2 if db.y > 0.0 else -b2
	var front_n: Vector2
	var front: float
	var side_n: Vector2
	var side_h: float
	var inc: PackedVector2Array
	match axis:
		0:
			front_n = normal
			front = a.p.dot(front_n) + ha.x
			side_n = a2
			side_h = ha.y
			inc = _incident(hb, b.p, b1, b2, front_n)
		1:
			front_n = normal
			front = a.p.dot(front_n) + ha.y
			side_n = a1
			side_h = ha.x
			inc = _incident(hb, b.p, b1, b2, front_n)
		2:
			front_n = -normal
			front = b.p.dot(front_n) + hb.x
			side_n = b2
			side_h = hb.y
			inc = _incident(ha, a.p, a1, a2, front_n)
		_:
			front_n = -normal
			front = b.p.dot(front_n) + hb.y
			side_n = b1
			side_h = hb.x
			inc = _incident(ha, a.p, a1, a2, front_n)
	var side := (a.p if axis < 2 else b.p).dot(side_n)
	var clipped := _clip(inc, -side_n, -side + side_h)
	if clipped.size() < 2:
		return out
	clipped = _clip(clipped, side_n, side + side_h)
	if clipped.size() < 2:
		return out
	for v in clipped:
		var s := front_n.dot(v) - front
		if s <= 0.0:
			var c := Contact.new()
			c.sep = s
			c.n = normal
			c.p = v - front_n * s
			out.append(c)
	return out


## An ellipse against a box: squash the picture so the ellipse is a circle
## (the box becomes a parallelogram), find the polygon's point nearest its
## middle, and turn that back into one contact.
func _collide_round(a: Box, b: Box) -> Array[Contact]:
	var out: Array[Contact] = []
	var e := a if a.round else b
	var q := b if a.round else a
	if q.round:
		return out
	var k := e.h.x / e.h.y
	var r := e.h.x
	var pts := q.corners()
	for i in 4:
		pts[i] = (pts[i] - e.p) * Vector2(1.0, k)
	# Corners go round clockwise on screen (y down): an edge's outward normal
	# is its direction turned a quarter to the left.
	var inside := true
	var best_s := -INF
	var best_m := Vector2.ZERO
	var best_cp := Vector2.ZERO
	var near_d := INF
	var near_cp := Vector2.ZERO
	for i in 4:
		var p0 := pts[i]
		var p1 := pts[(i + 1) % 4]
		var edge := p1 - p0
		var m := Vector2(edge.y, -edge.x).normalized()
		var s := m.dot(-p0)  # How far out past this edge the middle is.
		if s > 0.0:
			inside = false
		if s > best_s:
			best_s = s
			best_m = m
			best_cp = -m * s
		var tt := clampf((-p0).dot(edge) / edge.length_squared(), 0.0, 1.0)
		var cp := p0 + edge * tt
		if cp.length() < near_d:
			near_d = cp.length()
			near_cp = cp
	var n_s: Vector2  # From the ellipse toward the box, squashed.
	var sep_s: float
	var at: Vector2
	if inside:
		n_s = -best_m
		sep_s = best_s - r
		at = best_cp
	else:
		if near_d >= r or near_d < 0.0001:
			return out
		n_s = near_cp / near_d
		sep_s = near_d - r
		at = near_cp
	var n_r := Vector2(n_s.x, n_s.y * k)
	var c := Contact.new()
	c.n = n_r.normalized() * (1.0 if e == a else -1.0)
	c.sep = sep_s / n_r.length()
	c.p = e.p + Vector2(at.x, at.y / k)
	out.append(c)
	return out


## The edge of a box (half size `h`, at `pos`, axes `r1` `r2`) that faces
## most against `normal`.
static func _incident(h: Vector2, pos: Vector2, r1: Vector2, r2: Vector2, normal: Vector2) -> PackedVector2Array:
	var n := -Vector2(normal.dot(r1), normal.dot(r2))
	var v0: Vector2
	var v1: Vector2
	if absf(n.x) > absf(n.y):
		if n.x > 0.0:
			v0 = Vector2(h.x, -h.y)
			v1 = Vector2(h.x, h.y)
		else:
			v0 = Vector2(-h.x, h.y)
			v1 = Vector2(-h.x, -h.y)
	elif n.y > 0.0:
		v0 = Vector2(h.x, h.y)
		v1 = Vector2(-h.x, h.y)
	else:
		v0 = Vector2(-h.x, -h.y)
		v1 = Vector2(h.x, -h.y)
	return PackedVector2Array([pos + r1 * v0.x + r2 * v0.y, pos + r1 * v1.x + r2 * v1.y])


## Keeps the part of segment `seg` on the inside (dot(n, p) <= offset).
static func _clip(seg: PackedVector2Array, n: Vector2, offset: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var d0 := n.dot(seg[0]) - offset
	var d1 := n.dot(seg[1]) - offset
	if d0 <= 0.0:
		out.append(seg[0])
	if d1 <= 0.0:
		out.append(seg[1])
	if d0 * d1 < 0.0:
		out.append(seg[0] + (seg[1] - seg[0]) * (d0 / (d0 - d1)))
	return out
