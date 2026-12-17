class_name SlimeShape
extends RefCounted
## The slime's rest shape: the 2D gumdrop (round dome on top, flatter bottom
## with rounded edges) spun around its vertical axis. Sizes are in "rest units",
## which are pixels at scale 1. Here the feet (bottom centre) are at y = 0;
## callers shift everything so the centre of mass is at the origin.
##
## Also the cube it turns into after a sugar cube: every point of the gumdrop
## goes straight out from the centre onto the cube's surface, so the face ends
## up on the front of the cube. Its edges and corners are rounded off a little
## (it's a superellipsoid), which keeps them smooth on screen. The cube is
## turned a little and tipped toward you, so you see its top and a side as well
## (the camera looks straight on, and a cube seen square-on would be a flat
## square).

const HALF_W := 50.0
const HEIGHT := 68.0
const BOTTOM := 0.34  # Fraction of the height below the widest point.
const BOTTOM_ROUNDNESS := 0.6  # 1 = round; lower = flatter bottom with tighter edges.
const PARTICLES := 72  # Must match PARTICLES in shaders/slime_common.gdshaderinc.

# Face layout, as heights above the feet (same as the 2D version).
const EYE_HEIGHT := 0.5 * HEIGHT
const MOUTH_HEIGHT := 0.33 * HEIGHT
const BELLY_HEIGHT := 0.25 * HEIGHT

const CUBE_HALF := 37.0  # Half the cube's side, about the gumdrop's volume.
const CUBE_YAW := 0.42  # Turned this far (radians)...
const CUBE_TIP := 0.3  # ...and tipped toward you this far.
const CUBE_ROUND := 10.0  # Higher = sharper edges and corners (6 = soft, 20 = nearly sharp).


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


## The top of the gumdrop (above its widest point) is exactly an ellipsoid:
## this maps the unit sphere onto it, in rest units with the feet at y = 0.
static func dome() -> Transform3D:
	var widest := HEIGHT * BOTTOM
	return Transform3D(Basis.from_scale(Vector3(HALF_W, HEIGHT - widest, HALF_W)), Vector3(0.0, widest, 0.0))


## How the cube is turned.
static func cube_basis() -> Basis:
	return Basis(Vector3.RIGHT, CUBE_TIP) * Basis(Vector3.UP, CUBE_YAW)


## Where point `p` of the rest shape (relative to its centre of mass, its
## feet `rc` below) goes when the body is `count` gumdrops melted together
## side by side, `spread` lobe widths apart (1: just touching), as a
## slimeling merged with others is: stretched out sideways, then raised or
## lowered so the top follows the lobes (melted()) instead of one stretched
## dome, and thinned front to back where it dips between them. Before it's
## re-centred (lobe_offset()). Mirrored in shaders/slime_deform.gdshaderinc.
static func to_lobes(p: Vector3, count: int, spread: float, rc: float) -> Vector3:
	var wide := 1.0 + (count - 1) * spread
	var xs := PackedFloat32Array()
	var hs := PackedFloat32Array()
	for i in count:
		xs.append((i - (count - 1) * 0.5) * 2.0 * spread * HALF_W)
		hs.append(HEIGHT)
	var x := p.x * wide
	var e := 0.12 * HEIGHT  # Keeps the ratio steady near the edges, where both are 0.
	var k := (melted(x, xs, hs, HALF_W) + e) / (melted(p.x, PackedFloat32Array([0.0]), PackedFloat32Array([HEIGHT]), HALF_W) + e)
	return Vector3(x, (p.y + rc) * k - rc, p.z * sqrt(k))


## What to add to to_lobes() so `rest` turned into the lobes is centred on
## its centre of mass, like `rest`.
static func lobe_offset(rest: PackedVector3Array, count: int, spread: float, rc: float) -> Vector3:
	var c := Vector3.ZERO
	for p in rest:
		c += to_lobes(p, count, spread, rc)
	return -c / maxf(rest.size(), 1.0)


## `rest` turned into the lobes (to_lobes()), centred: the soft body's
## other shape for a merged slimeling (SoftBody.set_morph_shape()).
static func lobe_points(rest: PackedVector3Array, count: int, spread: float, rc: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var c := Vector3.ZERO
	for p in rest:
		var q := to_lobes(p, count, spread, rc)
		out.append(q)
		c += q
	c /= maxf(out.size(), 1.0)
	for i in out.size():
		out[i] -= c
	return out


## How tall gumdrops (lobes) melted together side by side are at `x`: one
## at each of `xs`, `hs` tall and `rx` wide either side (the profile of the
## flat slimeling's dome), blended where they meet like blobs of jelly
## running together. Mirrored in shaders/slime_deform.gdshaderinc.
static func melted(x: float, xs: PackedFloat32Array, hs: PackedFloat32Array, rx: float) -> float:
	var top := 0.0
	for i in xs.size():
		var u := absf(x - xs[i]) / rx
		var f := hs[i] * pow(1.0 - pow(u, 2.5), 0.6) if u < 1.0 else 0.0
		if top > 0.0 and f > 0.0:
			# A smooth union of the two (a polynomial smooth max), fading in
			# so it doesn't swell where one of them is just starting.
			var kk := 0.3 * hs[i] * smoothstep(0.0, 0.15 * hs[i], minf(top, f))
			var hh := maxf(kk - absf(top - f), 0.0) / maxf(kk, 0.001)
			top = maxf(top, f) + hh * hh * kk * 0.25
		else:
			top = maxf(top, f)
	return top


## Where point `p` (relative to the rest shape's centre of mass) lands on the
## cube, before the whole cube is re-centred (cube_offset()). Mirrored in
## shaders/slime_deform.gdshaderinc.
static func to_cube(p: Vector3) -> Vector3:
	var a := p.abs()
	var q := p / maxf(maxf(a.x, maxf(a.y, a.z)), 1.0e-6)  # On a sharp cube, -1..1.
	var k := CUBE_ROUND
	var s := pow(pow(absf(q.x), k) + pow(absf(q.y), k) + pow(absf(q.z), k), 1.0 / k)
	return cube_basis() * (q / s * CUBE_HALF)


## What to add to to_cube() so that `rest` (the particles' rest points)
## turned into the cube are centred on their centre of mass, like `rest`.
static func cube_offset(rest: PackedVector3Array) -> Vector3:
	var c := Vector3.ZERO
	for p in rest:
		c += to_cube(p)
	return -c / rest.size()


## The particles' rest points turned into the cube (centred).
static func cube_points(rest: PackedVector3Array) -> PackedVector3Array:
	var off := cube_offset(rest)
	var out := PackedVector3Array()
	for p in rest:
		out.append(to_cube(p) + off)
	return out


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
