class_name HatMesh
extends RefCounted
## Builds a hat's mesh out of simple pieces, in hat units and hat space
## (y up, +z toward you, origin at the middle of the band).
##
## The one kind of piece is lathe(): a surface of revolution, which makes a
## crown, a brim, a band, a cone, a ball or a leaf, bent out of round with
## `warp` and moved into place with `xf`. Each vertex gets the colour it was
## painted with (paint(), with how shiny it is in alpha) and the rig nodes it
## follows (bind(), worked out from where the vertex is), for the shaders
## (shaders/hat.gdshader, hat_skin.gdshaderinc).
##
## Normals are smoothed within a piece. The outline's copy of the mesh has
## them smoothed across pieces too, so its rim doesn't split at hard edges.

var _pos := PackedVector3Array()
var _nrm := PackedVector3Array()
var _col := PackedColorArray()
var _nodes := PackedFloat32Array()  # Four per vertex.
var _weights := PackedFloat32Array()  # Four per vertex.
var _idx := PackedInt32Array()
var _paint := Color.WHITE
var _bind: Callable = HatMesh.rigid()


## The colour (sRGB) for the pieces that follow, and how shiny they are (0..1).
func paint(c: Color, shine := 0.0) -> void:
	_paint = Color(c.r, c.g, c.b, shine)


## How the pieces that follow are tied to the rig: a binder (below) that
## gives each vertex its nodes and weights from where it is.
func bind(binder: Callable) -> void:
	_bind = binder


## A surface of revolution about y: `profile` points (radius, height) swept
## round in `segments` steps over the angles in `arc` (from +x toward +z).
## The profile goes round the solid with its outside on the right: up the
## outside of a crown and then in across its top, say. A point repeated is a
## crease (the faces either side aren't smoothed together). `warp` (a
## Callable taking and returning a Vector3) bends each point before `xf`
## places it. A part arc can have its open ends closed (`cap_ends`).
func lathe(profile: PackedVector2Array, segments: int, xf := Transform3D.IDENTITY, warp := Callable(), arc := Vector2(0.0, TAU), cap_ends := false) -> void:
	var piece := PackedVector2Array()
	for p in profile:
		if not piece.is_empty() and p.is_equal_approx(piece[piece.size() - 1]):
			_lathe_piece(piece, segments, xf, warp, arc)
			piece = PackedVector2Array()
		piece.append(p)
	_lathe_piece(piece, segments, xf, warp, arc)
	if cap_ends and arc.y - arc.x < TAU - 1.0e-4:
		var clean := PackedVector2Array()
		for p in profile:
			if clean.is_empty() or not p.is_equal_approx(clean[clean.size() - 1]):
				clean.append(p)
		_cap(clean, arc.x, xf, warp, false)
		_cap(clean, arc.y, xf, warp, true)


## A ball of radius `r` at `at`, stretched by `size` (1 = round).
func ball(at: Vector3, r: float, size := Vector3.ONE, segments := 12, warp := Callable()) -> void:
	var prof := PackedVector2Array()
	var rings := maxi(segments / 2, 3)
	for i in rings + 1:
		var a := PI * (float(i) / rings - 0.5)
		prof.append(Vector2(cos(a) * r, sin(a) * r))
	lathe(prof, segments, Transform3D(Basis.from_scale(size), at), warp)


func _lathe_piece(profile: PackedVector2Array, segments: int, xf: Transform3D, warp: Callable, arc: Vector2) -> void:
	if profile.size() < 2:
		return
	var first_v := _pos.size()
	var first_i := _idx.size()
	var full := arc.y - arc.x >= TAU - 1.0e-4
	var cols := segments if full else segments + 1
	var flip := xf.basis.determinant() < 0.0
	var rows: Array[PackedInt32Array] = []
	for pt in profile:
		var row := PackedInt32Array()
		var pole := absf(pt.x) < 1.0e-5
		for j in cols:
			if pole and j > 0 and full:
				row.append(row[0])
				continue
			var a := lerpf(arc.x, arc.y, float(j) / segments)
			var p := Vector3(pt.x * cos(a), pt.y, pt.x * sin(a))
			if warp.is_valid():
				p = warp.call(p)
			row.append(_vertex(xf * p))
		rows.append(row)
	for i in rows.size() - 1:
		for j in segments:
			var j2 := (j + 1) % cols
			_tri(rows[i][j], rows[i][j2], rows[i + 1][j], flip)
			_tri(rows[i][j2], rows[i + 1][j2], rows[i + 1][j], flip)
	_smooth(first_v, first_i)


## Closes the end of a part lathe at angle `a` (its start, or its `far`
## end): the profile's outline, as a fan facing away from the rest.
func _cap(profile: PackedVector2Array, a: float, xf: Transform3D, warp: Callable, far: bool) -> void:
	var first_v := _pos.size()
	var first_i := _idx.size()
	var ids := PackedInt32Array()
	for pt in profile:
		var p := Vector3(pt.x * cos(a), pt.y, pt.x * sin(a))
		if warp.is_valid():
			p = warp.call(p)
		ids.append(_vertex(xf * p))
	var out := xf.basis * (Vector3(-sin(a), 0.0, cos(a)) * (1.0 if far else -1.0))
	for i in range(1, ids.size() - 1):
		var n := (_pos[ids[i]] - _pos[ids[0]]).cross(_pos[ids[i + 1]] - _pos[ids[0]])
		_tri(ids[0], ids[i], ids[i + 1], n.dot(out) > 0.0)
	_smooth(first_v, first_i)


func _vertex(p: Vector3) -> int:
	_pos.append(p)
	_nrm.append(Vector3.ZERO)
	_col.append(_paint)
	var b: Array = _bind.call(p)
	var n: Vector4 = b[0]
	var w: Vector4 = b[1]
	var total := w.x + w.y + w.z + w.w
	w = w / total if total > 0.0 else Vector4(1.0, 0.0, 0.0, 0.0)
	_nodes.append_array(PackedFloat32Array([n.x, n.y, n.z, n.w]))
	_weights.append_array(PackedFloat32Array([w.x, w.y, w.z, w.w]))
	return _pos.size() - 1


## Adds triangle a, b, c (its front is the side it winds clockwise from, as
## Godot draws them), unless it has no area.
func _tri(a: int, b: int, c: int, flip: bool) -> void:
	if a == b or b == c or a == c:
		return
	if (_pos[b] - _pos[a]).cross(_pos[c] - _pos[a]).length_squared() < 1.0e-10:
		return
	if flip:
		_idx.append_array(PackedInt32Array([a, c, b]))
	else:
		_idx.append_array(PackedInt32Array([a, b, c]))


## Normals for the vertices from `first_v` on: the faces round each,
## weighted by their area.
func _smooth(first_v: int, first_i: int) -> void:
	for k in range(first_i, _idx.size(), 3):
		var a := _idx[k]
		var b := _idx[k + 1]
		var c := _idx[k + 2]
		var n := (_pos[c] - _pos[a]).cross(_pos[b] - _pos[a])
		_nrm[a] += n
		_nrm[b] += n
		_nrm[c] += n
	for v in range(first_v, _pos.size()):
		_nrm[v] = _nrm[v].normalized() if _nrm[v].length_squared() > 1.0e-12 else Vector3.UP


## The mesh, and the outline's copy of it (normals smoothed across pieces).
func build() -> Array[ArrayMesh]:
	var smooth := PackedVector3Array()
	smooth.resize(_pos.size())
	var sums := {}
	for v in _pos.size():
		var key := _pos[v].snapped(Vector3(0.01, 0.01, 0.01))
		sums[key] = sums.get(key, Vector3.ZERO) + _nrm[v]
	for v in _pos.size():
		var s: Vector3 = sums[_pos[v].snapped(Vector3(0.01, 0.01, 0.01))]
		smooth[v] = s.normalized() if s.length_squared() > 1.0e-12 else _nrm[v]
	var out: Array[ArrayMesh] = []
	for normals in [_nrm, smooth]:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _pos
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = _col
		arrays[Mesh.ARRAY_CUSTOM0] = _nodes
		arrays[Mesh.ARRAY_CUSTOM1] = _weights
		arrays[Mesh.ARRAY_INDEX] = _idx
		var flags := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		out.append(mesh)
	return out


## Points round the rigid part of the hat (vertices that follow node 0
## only): the furthest one in each of `count` directions. The hat's hit area
## is worked out from them.
func extremes(count := 48) -> PackedVector3Array:
	var dirs := PackedVector3Array()
	for i in count:
		var y := 1.0 - 2.0 * (i + 0.5) / count
		var r := sqrt(1.0 - y * y)
		var a := i * PI * (3.0 - sqrt(5.0))
		dirs.append(Vector3(cos(a) * r, y, sin(a) * r))
	var best := PackedInt32Array()
	best.resize(count)
	best.fill(-1)
	for v in _pos.size():
		if _nodes[v * 4] != 0.0 or _weights[v * 4] < 0.999:
			continue
		for d in count:
			if best[d] < 0 or _pos[v].dot(dirs[d]) > _pos[best[d]].dot(dirs[d]):
				best[d] = v
	var out := PackedVector3Array()
	for b in best:
		if b >= 0 and not out.has(_pos[b]):
			out.append(_pos[b])
	return out


func vertex_count() -> int:
	return _pos.size()


# Binders: each gives a vertex at `p` (hat space) [nodes, weights], both
# Vector4 (rig node numbers, and how much each counts).


## Rides on the hat itself (node 0).
static func rigid() -> Callable:
	return func(_p: Vector3) -> Array:
		return [Vector4.ZERO, Vector4(1.0, 0.0, 0.0, 0.0)]


## Rides on rig node `n` only.
static func on(n: int) -> Callable:
	return func(_p: Vector3) -> Array:
		return [Vector4(n, 0.0, 0.0, 0.0), Vector4(1.0, 0.0, 0.0, 0.0)]


## Follows a chain of nodes (rig numbers `nodes`, rest spots `at`): finds
## how far along the chain the vertex is (by the link nearest it) and
## blends the nodes round there, mostly the nearest, with quadratic B-spline
## weights. So where the chain bends the mesh rounds the corner instead of
## creasing at the joint.
static func along(nodes: PackedInt32Array, at: PackedVector3Array) -> Callable:
	return func(p: Vector3) -> Array:
		var best := INF
		var u := 0.0  # How far along: node i at i.
		for i in at.size() - 1:
			var seg := at[i + 1] - at[i]
			var t := clampf((p - at[i]).dot(seg) / maxf(seg.length_squared(), 1.0e-9), 0.0, 1.0)
			var d := p.distance_squared_to(at[i] + seg * t) - 1.0e-4 * i
			if d < best:
				best = d
				u = i + t
		var n := Vector4.ZERO
		var w := Vector4.ZERO
		var first := clampi(roundi(u) - 1, 0, maxi(at.size() - 3, 0))
		for k in mini(3, at.size()):
			var d := absf(u - (first + k))
			n[k] = nodes[first + k]
			w[k] = 0.75 - d * d if d <= 0.5 else (0.5 * (1.5 - d) * (1.5 - d) if d < 1.5 else 0.0)
		return [n, w]


## Follows a grid of rings and spokes round y (a brim): `node(ring, spoke)`
## gives the rig number of the node on ring `ring` (radius `radii[ring]`)
## and spoke `spoke` (of `spokes`, at angle TAU * spoke / spokes from +x
## toward +z). Blends the four round the vertex.
static func grid(spokes: int, radii: PackedFloat32Array, node: Callable) -> Callable:
	return func(p: Vector3) -> Array:
		var f := fposmod(atan2(p.z, p.x), TAU) / TAU * spokes
		var j0 := int(floor(f)) % spokes
		var j1 := (j0 + 1) % spokes
		var u: float = f - floor(f)
		var rho := Vector2(p.x, p.z).length()
		var i0 := radii.size() - 2
		var t := 1.0
		for i in radii.size() - 1:
			if rho < radii[i + 1]:
				i0 = i
				t = clampf((rho - radii[i]) / (radii[i + 1] - radii[i]), 0.0, 1.0)
				break
		var n := Vector4(node.call(i0, j0), node.call(i0, j1), node.call(i0 + 1, j0), node.call(i0 + 1, j1))
		return [n, Vector4((1.0 - u) * (1.0 - t), u * (1.0 - t), (1.0 - u) * t, u * t)]
