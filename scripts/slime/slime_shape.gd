class_name SlimeShape
extends RefCounted
## The slime's rest shape: the 2D gumdrop (round dome on top, flatter bottom
## with rounded edges) spun around its vertical axis. Sizes are in "rest units",
## which are pixels at scale 1. Here the feet (bottom centre) are at y = 0;
## callers shift everything so the centre of mass is at the origin.

const HALF_W := 50.0
const HEIGHT := 68.0
const BOTTOM := 0.34  # Fraction of the height below the widest point.
const BOTTOM_ROUNDNESS := 0.6  # 1 = round; lower = flatter bottom with tighter edges.
const PARTICLES := 72  # Must match PARTICLES in shaders/slime_common.gdshaderinc.

# Face layout, as heights above the feet (same as the 2D version).
const EYE_HEIGHT := 0.5 * HEIGHT
const MOUTH_HEIGHT := 0.33 * HEIGHT
const BELLY_HEIGHT := 0.25 * HEIGHT


## The point on the surface in direction `dir` from the widest point's centre.
static func surface(dir: Vector3) -> Vector3:
	var d := dir.normalized()
	var rho := Vector2(d.x, d.z).length()
	var hb := HEIGHT * BOTTOM
	var ht := HEIGHT - hb
	var r: float
	var y: float
	if d.y < 0.0:
		r = HALF_W * pow(rho, BOTTOM_ROUNDNESS)
		y = hb - hb * pow(-d.y, BOTTOM_ROUNDNESS)
	else:
		r = HALF_W * rho
		y = hb + ht * d.y
	if rho < 1.0e-6:
		return Vector3(0.0, y, 0.0)
	return Vector3(d.x / rho * r, y, d.z / rho * r)


## Radius of the body's horizontal slice at height `y` above the feet.
static func radius_at(y: float) -> float:
	var hb := HEIGHT * BOTTOM
	var ht := HEIGHT - hb
	var s: float
	if y >= hb:
		s = clampf((y - hb) / ht, 0.0, 1.0)
		return HALF_W * sqrt(1.0 - s * s)
	s = -pow(clampf((hb - y) / hb, 0.0, 1.0), 1.0 / BOTTOM_ROUNDNESS)
	return HALF_W * pow(sqrt(1.0 - s * s), BOTTOM_ROUNDNESS)


## Particle rest positions, spread evenly over the surface (feet at y = 0).
static func particle_points() -> PackedVector3Array:
	var pts := PackedVector3Array()
	var golden := PI * (3.0 - sqrt(5.0))
	for i in PARTICLES:
		var y := 1.0 - (i + 0.5) / PARTICLES * 2.0
		var r := sqrt(1.0 - y * y)
		var a := golden * i
		pts.append(surface(Vector3(cos(a) * r, y, sin(a) * r)))
	return pts


static func centroid(pts: PackedVector3Array) -> Vector3:
	var c := Vector3.ZERO
	for p in pts:
		c += p
	return c / pts.size()


## A smooth mesh of the rest shape: a subdivided icosahedron pushed onto the
## gumdrop. `offset` is subtracted from every vertex (the centre of mass).
static func build_mesh(offset: Vector3, subdivisions := 4) -> ArrayMesh:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var dirs: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]
	for i in dirs.size():
		dirs[i] = dirs[i].normalized()
	var faces := PackedInt32Array([
		0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1,
	])
	for s in subdivisions:
		var cache := {}
		var split := PackedInt32Array()
		for f in range(0, faces.size(), 3):
			var a := faces[f]
			var b := faces[f + 1]
			var c := faces[f + 2]
			var ab := _midpoint(a, b, dirs, cache)
			var bc := _midpoint(b, c, dirs, cache)
			var ca := _midpoint(c, a, dirs, cache)
			split.append_array(PackedInt32Array([a, ab, ca, b, bc, ab, c, ca, bc, ab, bc, ca]))
		faces = split

	var verts := PackedVector3Array()
	verts.resize(dirs.size())
	for i in dirs.size():
		verts[i] = surface(dirs[i]) - offset
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.ZERO)
	for f in range(0, faces.size(), 3):
		var a := faces[f]
		var b := faces[f + 1]
		var c := faces[f + 2]
		var nrm := (verts[b] - verts[a]).cross(verts[c] - verts[a])
		if nrm.dot(dirs[a] + dirs[b] + dirs[c]) > 0.0:
			# Godot treats clockwise triangles as front faces, so flip these.
			faces[f + 1] = c
			faces[f + 2] = b
		else:
			nrm = -nrm
		normals[a] += nrm
		normals[b] += nrm
		normals[c] += nrm
	for i in normals.size():
		normals[i] = normals[i].normalized()

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _midpoint(a: int, b: int, dirs: Array[Vector3], cache: Dictionary) -> int:
	var key := Vector2i(mini(a, b), maxi(a, b))
	if cache.has(key):
		return cache[key]
	dirs.append((dirs[a] + dirs[b]).normalized())
	cache[key] = dirs.size() - 1
	return dirs.size() - 1
