class_name HatPart
extends RefCounted
## One part of a hat that can move on its own: a floppy brim, a bendy
## crown, a pom-pom on its stalk, a sprout's leaves. It's a set of nodes
## (position-based dynamics: Müller et al., "Position Based Dynamics", 2007):
##
## * Pinned nodes ride on the hat exactly.
## * Every other node hangs off a parent node (and that one's parent), like
##   a branch. It keeps its distance from the parent and bends back toward
##   its rest direction, by its own stiffness (0 limp .. 1 rigid). A chain
##   is a branch with one node after another; a brim is a fan of them.
## * Links are extra distance constraints between any two nodes (around a
##   brim, so it moves like cloth rather than loose spokes).
## * Nodes stay out of the slime's body (an ellipsoid), so a brim drapes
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

var rest := PackedVector3Array()
var parent := PackedInt32Array()  # -1: pinned.
var grand := PackedInt32Array()
var stiffness := PackedFloat32Array()
var reach := PackedFloat32Array()  # How far the hat extends around each node (hat units), for its hit area.
var drag := 1.2  # Air drag, per second.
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
var _k := PackedFloat32Array()  # Stiffness per pass.
var _p := PackedVector3Array()  # Predicted positions.
# For this step (predict()): each free node's rest direction from its
# parent, and its parent's from the grandparent, turned with the hat; and
# its distance from its parent.
var _dir := PackedVector3Array()
var _parent_dir := PackedVector3Array()
var _len := PackedFloat32Array()
# While the hat is asleep (freeze()): each node's place and turn on the hat.
var _local := PackedVector3Array()
var _local_rot: Array[Quaternion] = []


## Adds a node at `at` (hat units) hanging off `from` (-1: pinned), and
## returns its index in this part.
func add(at: Vector3, from := -1, stiff := 1.0, reach_here := 2.0) -> int:
	rest.append(at)
	parent.append(from)
	grand.append(parent[from] if from >= 0 and parent[from] >= 0 else -1)
	stiffness.append(stiff)
	reach.append(reach_here)
	_k.append(1.0 - pow(1.0 - clampf(stiff, 0.0, 0.999), 1.0 / ITERATIONS))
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


## The direction a free node's parent hangs from (for bending): from the
## grandparent if there is one, or from where the parent would be pinned.
func _parent_dir_rest(i: int) -> Vector3:
	var p := parent[i]
	var g := grand[i]
	return rest[p] - (rest[g] if g >= 0 else rest[p] - (rest[i] - rest[p]))


## Puts every node at its rest spot on a hat placed by `pose`, standing still.
func reset(pose: Transform3D) -> void:
	var n := rest.size()
	x.resize(n)
	v.resize(n)
	_p.resize(n)
	rot.resize(n)
	_dir.resize(n)
	_parent_dir.resize(n)
	_len.resize(n)
	var q := pose.basis.get_rotation_quaternion()
	for i in n:
		x[i] = pose * rest[i]
		v[i] = Vector3.ZERO
		rot[i] = q


func shift(d: Vector3) -> void:
	for i in x.size():
		x[i] += d


## Starts a step of `h` seconds: pinned nodes jump to the hat (`pose`), the
## rest move on under gravity. `scale` is the hat's size (pixels per hat
## unit).
func predict(h: float, pose: Transform3D, gravity: Vector3, scale: float) -> void:
	var air := exp(-drag * h)
	var turn := pose.basis.get_rotation_quaternion()
	for i in rest.size():
		if is_pinned(i):
			var to := pose * rest[i]
			v[i] = (to - x[i]) / h
			_p[i] = to
		else:
			v[i] = (v[i] + gravity * h) * air
			_p[i] = x[i] + v[i] * h
			var off := rest[i] - rest[parent[i]]
			_dir[i] = turn * off.normalized()
			_parent_dir[i] = turn * _parent_dir_rest(i).normalized()
			_len[i] = off.length() * scale


## One pass over the constraints. `scale` is the hat's size (pixels per
## hat unit). With `collide`, nodes are then pushed out of the slime's body:
## `body` maps the unit sphere onto it. (This is the hot loop of a hat's
## physics, hence the local copies.)
func solve(scale: float, body: Transform3D, collide: bool) -> void:
	var pos := _p
	var par := parent
	var gp := grand
	var lens := _len
	var dirs := _dir
	var pdirs := _parent_dir
	var ks := _k
	for i in par.size():
		var p := par[i]
		if p < 0:
			continue
		var len := lens[i]
		var at_p := pos[p]
		# Bend back: the rest direction, turned as the parent's link turned.
		var dir := dirs[i]
		var g := gp[i]
		if g >= 0:
			var now := at_p - pos[g]
			var l2 := now.length_squared()
			if l2 > 1.0e-9:
				dir = Quaternion(pdirs[i], now / sqrt(l2)) * dir
		var at := pos[i]
		at += (at_p + dir * len - at) * ks[i]
		# Keep its distance from the parent (which takes half the fix, unless pinned).
		var d := at - at_p
		var dist := d.length()
		if dist > 1.0e-6:
			var fix := d * ((dist - len) / dist)
			if par[p] < 0:
				at -= fix
			else:
				at -= fix * 0.5
				pos[p] = at_p + fix * 0.5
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
		var inv := body.affine_inverse()
		for i in par.size():
			if par[i] < 0:
				continue
			var local := inv * pos[i]
			if local.length_squared() < 1.0:
				pos[i] = body * local.normalized()
	_p = pos


## Ends the step: velocities from how far the nodes went, and each node's
## rotation (the hat's turn, plus however its segment bent away from rest).
func finish(h: float, turn: Quaternion) -> void:
	for i in rest.size():
		if not is_pinned(i):
			v[i] = (_p[i] - x[i]) / h
		x[i] = _p[i]
	for i in rest.size():
		var p := parent[i]
		if p < 0:
			rot[i] = turn
			continue
		var was := turn * (rest[i] - rest[p]).normalized()
		var now := x[i] - x[p]
		rot[i] = (Quaternion(was, now.normalized()) * turn) if now.length_squared() > 1.0e-9 else turn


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
