class_name HatPart
extends RefCounted
## One part of a hat that can move on its own: a floppy brim, a bendy
## crown, a pom-pom on its stalk, a sprout's leaves. It's a set of nodes,
## moved by springs and held together by constraints (solved with
## position-based dynamics: Müller et al., "Position Based Dynamics", 2007):
##
## * Pinned nodes ride on the hat exactly.
## * Every other node hangs off a parent node, like a branch, and keeps its
##   distance from the parent. A chain is a branch with one node after
##   another; a brim is a fan of them.
## * Like the slime's own jelly (soft_body.gd), every free node has a spring
##   pulling it back to its spot on the hat (its "goal"), set by how fast it
##   wobbles: its stiffness (0 limp .. 1) picks SOFTEST_HZ .. STIFFEST_HZ,
##   no faster than the slime itself, so parts sway and flop rather than
##   buzz. A node of stiffness 1 is firm instead: it doesn't wobble at all,
##   starting each step on its spot and only giving way where the slime's
##   body pushes into it (a felt brim, the foot of a tall crown). A part can
##   also be softer up and down than across (`flap`), so a brim flaps
##   without its ring twisting. Each node's goal is on the hat itself, not off its
##   parent, so sagging nodes don't drag the rest down with them: a long
##   crown or a wide brim keeps its shape however soft. The springs also
##   hold the shape up against its weight (as the hat is turned), so a part
##   looks as designed when the hat sits still.
## * No node bends more than MAX_BEND from its rest direction, turned as its
##   parent's bit of the hat has. Those turns are carried down the branch
##   from the pinned nodes, so they also follow twists.
## * Links are extra distance constraints between any two nodes (around a
##   brim, so it moves like cloth rather than loose spokes).
## * Nodes stay out of the slime's body (hat_body.gd), so a brim drapes
##   over the head rather than sinking into it.
##
## Rest positions are in hat units (the slime's rest units) in hat space:
## y up, +z toward you, origin at the middle of the band. Live positions are
## in the 3D stage's world (1 unit = 1 pixel, y up).
##
## After each step every node also has a rotation (how its bit of the hat
## has turned since rest), which the hat's mesh is bent by
## (shaders/hat_skin.gdshaderinc).

const ITERATIONS := 4
const SOFTEST_HZ := 2.0  # How fast a node of stiffness 0 wobbles...
const STIFFEST_HZ := 5.0  # ...and of stiffness 1 (the slime's own jelly wobbles at 5).
const DAMPING_RATIO := 0.3  # How quickly its wobbles die down (1: not at all bouncy).
## In a part that flaps (`flap`), linked nodes are also tied to flap
## together, at this rate: a brim rises and falls in broad waves rather than
## scalloping between its spokes.
const TIE_HZ := 4.0
## Furthest any node bends from its rest direction (as turned with its
## parent), radians: so a whipped branch can't fold back on itself, which
## would leave no clear way to turn the mesh round the fold.
const MAX_BEND := 0.8
const _COS_MAX_BEND := cos(MAX_BEND)
const _SIN_MAX_BEND := sin(MAX_BEND)

var rest := PackedVector3Array()
var parent := PackedInt32Array()  # -1: pinned. Always an earlier node.
var stiffness := PackedFloat32Array()
var reach := PackedFloat32Array()  # How far the hat extends around each node (hat units), for its hit area.
var drag := 1.2  # Air drag, per second.
## How much more slowly it wobbles along the hat's up than across it (1:
## the same; 0.6: a brim that flaps up and down more than it swings round).
var flap := 1.0
## A part that spins (a propeller): all its nodes pinned, turning about
## `spin_axis` through `spin_pivot` (hat space) by the rig's spin.
var spins := false
var spin_axis := Vector3.UP
var spin_pivot := Vector3.ZERO
var first := 0  # Its first node's index among all the rig's nodes (the rig sets it).

var x := PackedVector3Array()  # Where the nodes are (world).
var v := PackedVector3Array()
var rot: Array[Quaternion] = []  # Each node's turn from rest (world).

var _link_a := PackedInt32Array()
var _link_b := PackedInt32Array()
var _link_len := PackedFloat32Array()
var _link_k := PackedFloat32Array()
var _link_share := PackedVector2Array()  # How much of a link's fix each end takes (a pinned end none).
var _w := PackedFloat32Array()  # Each node's wobble, radians per second.
var _p := PackedVector3Array()  # Predicted positions.
var _rest_dir := PackedVector3Array()  # Each free node's direction from its parent, at rest.
var _tie := PackedVector3Array()  # Each node's pull toward its linked neighbours' flap, this step.
var _goal := PackedVector3Array()  # Where each node's spot on the hat was last step (world).
var _len := PackedFloat32Array()  # ...and its distance from it this step (pixels).
var _turn := Quaternion.IDENTITY  # The hat's turn this step (pinned nodes').
var _frame: Array[Quaternion] = []  # Each node's turn as this pass found it.
# While the hat is asleep (freeze()): each node's place and turn on the hat.
var _local := PackedVector3Array()
var _local_rot: Array[Quaternion] = []


## Adds a node at `at` (hat units) hanging off `from` (-1: pinned), and
## returns its index in this part.
func add(at: Vector3, from := -1, stiff := 1.0, reach_here := 2.0) -> int:
	rest.append(at)
	parent.append(from)
	_rest_dir.append((at - rest[from]).normalized() if from >= 0 else Vector3.ZERO)
	stiffness.append(stiff)
	reach.append(reach_here)
	_w.append(0.0 if stiff >= 1.0 else TAU * lerpf(SOFTEST_HZ, STIFFEST_HZ, clampf(stiff, 0.0, 1.0)))
	return rest.size() - 1


## Keeps nodes `a` and `b` at their rest distance, by `stiff` (0..1).
func link(a: int, b: int, stiff := 0.6) -> void:
	_link_a.append(a)
	_link_b.append(b)
	_link_len.append(rest[a].distance_to(rest[b]))
	_link_k.append(1.0 - pow(1.0 - clampf(stiff, 0.0, 0.999), 1.0 / ITERATIONS))
	var wa := 0.0 if is_pinned(a) else 1.0
	var wb := 0.0 if is_pinned(b) else 1.0
	_link_share.append(Vector2(wa, wb) / maxf(wa + wb, 1.0))


func count() -> int:
	return rest.size()


func is_pinned(i: int) -> bool:
	return parent[i] < 0


## Puts every node at its rest spot on a hat placed by `pose`, standing still.
func reset(pose: Transform3D) -> void:
	var n := rest.size()
	x.resize(n)
	v.resize(n)
	_p.resize(n)
	rot.resize(n)
	_frame.resize(n)
	_len.resize(n)
	_goal.resize(n)
	_tie.resize(n)
	var q := pose.basis.get_rotation_quaternion()
	for i in n:
		x[i] = pose * rest[i]
		_goal[i] = x[i]
		v[i] = Vector3.ZERO
		rot[i] = q
		_frame[i] = q


func shift(d: Vector3) -> void:
	for i in x.size():
		x[i] += d
		_goal[i] += d


## Starts a step of `h` seconds: pinned nodes jump to the hat (`pose`), the
## rest move on under gravity and their springs. `scale` is the hat's size
## (pixels per hat unit).
func predict(h: float, pose: Transform3D, gravity: Vector3, scale: float, weight := 1.0) -> void:
	var air := exp(-drag * h)
	_turn = pose.basis.get_rotation_quaternion()
	# What holds the rest shape up: gravity's pull as it would be on the hat
	# sitting upright, turned with the hat (so upright, it cancels gravity),
	# and only as much of it as the hat feels (`weight`: 0 when it falls
	# freely, where there's nothing to hold up).
	var hold := -(_turn * gravity) * weight
	var up := _turn * Vector3.UP
	if flap != 1.0:
		_tie_flaps(h, pose, up)
	for i in rest.size():
		if is_pinned(i):
			var to := pose * rest[i]
			v[i] = (to - x[i]) / h
			_p[i] = to
		else:
			_len[i] = rest[i].distance_to(rest[parent[i]]) * scale
			var goal := pose * rest[i]
			var w := _w[i]
			if w <= 0.0:  # Firm.
				_goal[i] = goal
				_p[i] = goal
				continue
			# Its spring: toward its spot on the hat, damped against how that
			# spot is moving, and softer along the hat's up by `flap` (but
			# damped as much, so a big flap settles rather than overshooting).
			var off := goal - x[i]
			var slip := v[i] - (goal - _goal[i]) / h
			_goal[i] = goal
			var pull := off * (w * w) - slip * (2.0 * DAMPING_RATIO * w)
			if flap != 1.0:
				var wu := w * flap
				pull += up * (off.dot(up) * (wu * wu - w * w)) + _tie[i]
			v[i] = (v[i] + (pull + gravity + hold) * h) * air
			_p[i] = x[i] + v[i] * h


## Ties linked nodes to flap together: each is pulled toward how far its
## neighbours have moved up or down from their spots (along `up`).
func _tie_flaps(h: float, pose: Transform3D, up: Vector3) -> void:
	_tie.fill(Vector3.ZERO)
	var k := pow(TAU * TIE_HZ, 2.0)
	var c := 2.0 * 0.5 * TAU * TIE_HZ
	for l in _link_a.size():
		var a := _link_a[l]
		var b := _link_b[l]
		var ga := pose * rest[a]
		var gb := pose * rest[b]
		var off := (ga - x[a]).dot(up) - (gb - x[b]).dot(up)
		var slip := (v[a] - (ga - _goal[a]) / h).dot(up) - (v[b] - (gb - _goal[b]) / h).dot(up)
		var f := up * (off * k - slip * c) * 0.5
		_tie[a] += f
		_tie[b] -= f


## One pass over the constraints. `scale` is the hat's size (pixels per
## hat unit). With `collide`, nodes are then pushed out of the slime's
## `body`. (This is the hot loop of a hat's physics, hence the local copies.)
func solve(scale: float, body: HatBody, collide: bool) -> void:
	var pos := _p
	var par := parent
	var lens := _len
	var dirs := _rest_dir
	var frame := _frame
	for i in par.size():
		var p := par[i]
		if p < 0:
			frame[i] = _turn
			continue
		var len := lens[i]
		var at_p := pos[p]
		# Its rest direction, turned as its parent's bit has.
		var base := frame[p]
		var dir := base * dirs[i]
		var at := pos[i]
		# Its link's direction, bent no further than MAX_BEND...
		var d := at - at_p
		var dist := d.length()
		var now := d / dist if dist > 1.0e-6 else dir
		var c := now.dot(dir)
		if c < _COS_MAX_BEND:
			var side := now - dir * c
			var sl := side.length()
			now = dir * _COS_MAX_BEND + side * (_SIN_MAX_BEND / sl) if sl > 1.0e-6 else dir
		# ...and its rest length long (the parent takes half the fix, unless
		# it's pinned). It turns as the parent did, plus the least turn that
		# lines its link up.
		var fix := d - now * len
		if par[p] < 0:
			at -= fix
		else:
			at -= fix * 0.5
			pos[p] = at_p + fix * 0.5
		frame[i] = Quaternion(dir, now) * base
		pos[i] = at
	var la := _link_a
	var lb := _link_b
	for k in la.size():
		var a := la[k]
		var b := lb[k]
		var d := pos[a] - pos[b]
		var dist := d.length()
		if dist < 1.0e-6:
			continue
		var fix := d * ((dist - _link_len[k] * scale) / dist * _link_k[k])
		var share := _link_share[k]
		pos[a] -= fix * share.x
		pos[b] += fix * share.y
	if collide:
		for i in par.size():
			if par[i] >= 0:
				pos[i] = body.push_out(pos[i])
	_p = pos


## Ends the step: velocities from how far the nodes went, and each node's
## rotation (the hat's turn, plus however its segment bent away from rest).
func finish(h: float, turn: Quaternion) -> void:
	for i in rest.size():
		if not is_pinned(i):
			v[i] = (_p[i] - x[i]) / h
		x[i] = _p[i]
	# Each node turns as its parent did (a parent is always added before its
	# children), then by the least turn that lines its link up again. Built
	# down the branch like this, neighbouring nodes don't twist apart round
	# a curved chain, which would flatten the mesh between them.
	for i in rest.size():
		var p := parent[i]
		if p < 0:
			rot[i] = turn
			continue
		var base := rot[p]
		var was := base * _rest_dir[i]
		var now := x[i] - x[p]
		rot[i] = (Quaternion(was, now.normalized()) * base) if now.length_squared() > 1.0e-9 else base


## Remembers where every node is on the hat (placed by `pose`), so it can
## ride along without being simulated while all is calm (ride()).
func freeze(pose: Transform3D) -> void:
	var inv := pose.affine_inverse()
	var q := pose.basis.get_rotation_quaternion().inverse()
	_local.resize(x.size())
	_local_rot.resize(x.size())
	for i in x.size():
		_local[i] = inv * x[i]
		_local_rot[i] = q * rot[i]


## Carries every node along with the hat (now at `pose`, moving at `vel`)
## as it was when frozen.
func ride(pose: Transform3D, vel: Vector3) -> void:
	var q := pose.basis.get_rotation_quaternion()
	for i in x.size():
		x[i] = pose * _local[i]
		v[i] = vel
		rot[i] = q * _local_rot[i]
		_goal[i] = pose * rest[i]


## How fast its free nodes are moving compared with `vel` (the hat's speed).
func unrest(vel: Vector3) -> float:
	var most := 0.0
	for i in x.size():
		if not is_pinned(i):
			most = maxf(most, (v[i] - vel).length_squared())
	return sqrt(most)


## Its nodes' extents on screen (window pixels), for the hat's hit area.
func screen_points(scale: float, out: PackedVector2Array) -> void:
	for i in x.size():
		var c := Vector2(x[i].x, -x[i].y)
		var r := reach[i] * scale
		out.append_array(PackedVector2Array([c + Vector2(-r, -r), c + Vector2(r, -r), c + Vector2(r, r), c + Vector2(-r, r)]))
