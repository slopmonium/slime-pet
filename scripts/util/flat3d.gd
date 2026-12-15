class_name Flat3D
extends RefCounted
## Toys built from simple 3D shapes (boxes, wedges, cylinders, cones,
## spheres and rings), described once (`Part`s) and drawn two ways: as real
## 3D on a small stage with 3D extras on (world/toy_model.gd), or flat in
## 2D (draw()), as the same shapes seen from the same angle, lit by the same
## light in the same two tones, with the same dark outline. So the flat toy
## looks like a picture of the 3D one.
##
## Parts are in the toy's own pixels: x right, y up, z toward you, the
## origin at the toy's `position`. VIEW tips them toward you (you look down
## on them a little, ELEVATION), stretched back up so that anything in the
## z = 0 plane lands exactly where it would on a flat drawing: a toy's
## heights mean what they say. Light, tones and outlines are as in
## shaders/toy3d.gdshader and toy3d_outline.gdshader.

enum Kind { BOX, WEDGE, CYLINDER, CONE, SPHERE, RING }

const ELEVATION := deg_to_rad(20.0)
const INK := Color(0.25, 0.2, 0.3)
const OUTLINE := 1.3  # Pixels at ui 1.
const SIDES := 14  # Round things' sides.
const LIGHT := Vector3(-0.35, 0.65, 0.68)  # In view space (normalised where used).

static var VIEW := Basis.from_scale(Vector3(1.0, 1.0 / cos(ELEVATION), 1.0)) * Basis(Vector3.RIGHT, ELEVATION)


## One shape. Its unit shape is moved into place by `xf`:
## BOX a cube from -0.5 to 0.5; WEDGE a triangle (0, 0.5), (0.5, -0.5),
## (-0.5, -0.5) across, from z -0.5 to 0.5; CYLINDER radius 1, y from -0.5
## to 0.5; CONE the same, coming to a point at the top; SPHERE radius 1;
## RING a ring of radius 1 round y, its tube `tube` thick (radius).
class Part:
	var kind := Kind.BOX
	var xf := Transform3D.IDENTITY
	var color := Color.WHITE
	var gloss := 0.0
	var shade := 0.68  # How dark its unlit side is.
	var tube := 0.1  # RING.
	var outline := true
	## Added to its depth when the flat drawing sorts parts back to front, for
	## a small part lying on a big one (whose middle may be nearer).
	var bias := 0.0

	func _init(kind_: Kind, xf_: Transform3D, color_: Color, gloss_ := 0.0) -> void:
		kind = kind_
		xf = xf_
		color = color_
		gloss = gloss_


# ---------------------------------------------------------------- Building parts


static func box(at: Vector3, size: Vector3, color: Color, turn := Basis.IDENTITY, gloss := 0.0) -> Part:
	return Part.new(Kind.BOX, Transform3D(turn * Basis.from_scale(size), at), color, gloss)


## A cylinder from `a` to `b`, radius `r`.
static func rod(a: Vector3, b: Vector3, r: float, color: Color, kind := Kind.CYLINDER, gloss := 0.0) -> Part:
	return Part.new(kind, Transform3D(along(b - a) * Basis.from_scale(Vector3(r, a.distance_to(b), r)), (a + b) * 0.5), color, gloss)


static func ball(at: Vector3, r: Variant, color: Color, gloss := 0.0, turn := Basis.IDENTITY) -> Part:
	var size: Vector3 = r if r is Vector3 else Vector3.ONE * float(r)
	return Part.new(Kind.SPHERE, Transform3D(turn * Basis.from_scale(size), at), color, gloss)


static func ring(at: Vector3, radius: float, tube: float, color: Color, turn := Basis.IDENTITY, squash := Vector3.ONE) -> Part:
	var p := Part.new(Kind.RING, Transform3D(turn * Basis.from_scale(squash * radius), at), color)
	p.tube = tube / radius
	return p


## A turn taking y to `dir`.
static func along(dir: Vector3) -> Basis:
	var y := dir.normalized()
	if y.is_zero_approx():
		return Basis.IDENTITY
	var x := Vector3.FORWARD.cross(y) if absf(y.z) < 0.9 else Vector3.RIGHT
	x = (x - y * x.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


# ---------------------------------------------------------------- Shading


## The colour of a surface facing `n` (view space): two tones, a soft edge,
## a touch of rim light, a glint on shiny things.
static func tone(color: Color, n: Vector3, shade := 0.68, gloss := 0.0) -> Color:
	var l := LIGHT.normalized()
	var lit := smoothstep(-0.08, 0.14, n.dot(l))
	var c := color * lerpf(shade, 0.86 + 0.14 * clampf(n.dot(l), 0.0, 1.0), lit)
	var rim := pow(1.0 - maxf(n.z, 0.0), 3.0) * 0.06
	c = Color(c.r + rim, c.g + rim, c.b + rim)
	if gloss > 0.0:
		var s := pow(maxf(n.dot((l + Vector3(0.0, 0.0, 1.0)).normalized()), 0.0), 50.0)
		c = c.lerp(Color.WHITE, smoothstep(0.45, 0.55, s) * gloss)
	return Color(clampf(c.r, 0.0, 1.0), clampf(c.g, 0.0, 1.0), clampf(c.b, 0.0, 1.0), color.a)


# ---------------------------------------------------------------- Drawing flat


## Draws `parts` on `ci` (whose origin is the toy's), seen through VIEW,
## faded to `a`. `ui` sets the outline's width.
static func draw(ci: CanvasItem, parts: Array[Part], a: float, ui: float) -> void:
	var items: Array = []  # [depth, part, view transform, which half (rings)]
	# Back to front, by their middles (parts level with each other in the
	# order they're listed).
	for i in parts.size():
		var p := parts[i]
		var v := Transform3D(VIEW, Vector3.ZERO) * p.xf
		var tie := i * 1e-4 + p.bias
		if p.kind == Kind.RING:
			var depth := v.origin.z
			var reach := (v.basis * Vector3(1.0, 0.0, 0.0)).length() * 0.5
			items.append([depth - reach + tie, p, v, -1])
			items.append([depth + reach + tie, p, v, 1])
		else:
			items.append([v.origin.z + tie, p, v, 0])
	items.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var w := OUTLINE * ui
	for it: Array in items:
		var p: Part = it[1]
		var v: Transform3D = it[2]
		match p.kind:
			Kind.SPHERE:
				_sphere(ci, p, v, a, w)
			Kind.RING:
				_ring(ci, p, v, a, w, it[3])
			_:
				_solid(ci, p, v, a, w)


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, -v.y)


## A solid with flat faces: the outline round its shape, then the faces
## turned toward you, each in its own tone.
static func _solid(ci: CanvasItem, p: Part, v: Transform3D, a: float, w: float) -> void:
	var shape := _shape(p.kind)
	var pts: Array[Vector3] = []
	for q: Vector3 in shape[0]:
		pts.append(v * q)
	var flat := PackedVector2Array()
	for q in pts:
		flat.append(_flat(q))
	if p.outline:
		var hull := Geometry2D.convex_hull(flat)  # (Closed: it ends where it starts.)
		if hull.size() >= 3:
			ci.draw_polyline(hull, Color(INK, a), w * 2.0, true)
			ci.draw_colored_polygon(hull, Color(INK, a))
	for f: PackedInt32Array in shape[1]:
		var n := (pts[f[1]] - pts[f[0]]).cross(pts[f[2]] - pts[f[0]])
		if n.z <= 1e-6:
			continue
		var poly := PackedVector2Array()
		for i in f:
			poly.append(flat[i])
		var c := tone(p.color, n.normalized(), p.shade, p.gloss)
		ci.draw_colored_polygon(poly, Color(c, a * p.color.a))


## A sphere (or a squashed one): its outline, the shaded colour, then the
## lit part (the points of its front that face the light; with the light
## toward you that's always a convex shape), and a glint.
static func _sphere(ci: CanvasItem, p: Part, v: Transform3D, a: float, w: float) -> void:
	var c := _flat(v.origin)
	var m := v.basis
	var shape := _sphere_shape(m)
	var edge: PackedVector2Array = shape[0]
	var lit: PackedVector2Array = shape[1]
	var t := Transform2D(0.0, c)
	if p.outline:
		ci.draw_polyline(t * (edge + PackedVector2Array([edge[0]])), Color(INK, a), w * 2.0, true)
	var light := LIGHT.normalized()
	ci.draw_colored_polygon(t * edge, Color(tone(p.color, Vector3(0.45, -0.75, 0.5).normalized(), p.shade), a * p.color.a))
	if lit.size() >= 3:
		ci.draw_colored_polygon(t * lit, Color(tone(p.color, Vector3(-0.2, 0.3, 0.93).normalized(), p.shade), a * p.color.a))
	if p.gloss > 0.0:
		var u := (m.transposed() * (light + Vector3(0.0, 0.0, 1.0)).normalized()).normalized()
		var r := minf((m * Vector3(1, 0, 0)).length(), (m * Vector3(0, 1, 0)).length()) * 0.16
		ci.draw_circle(c + _flat(m * u), r, Color(1.0, 1.0, 1.0, 0.85 * a * p.gloss))


static var _sphere_cache := {}


## [outline, lit part] of an ellipsoid M u (|u| = 1), round its middle.
static func _sphere_shape(m: Basis) -> Array:
	var key := []
	for k in 3:
		var col := m[k]
		key.append_array([snappedf(col.x, 0.05), snappedf(col.y, 0.05), snappedf(col.z, 0.05)])
	if _sphere_cache.has(key):
		return _sphere_cache[key]
	# The outline: points whose normal (M^-T u) has no z, i.e. u at right
	# angles to M^-1 z.
	var mz := (m.inverse() * Vector3(0.0, 0.0, 1.0)).normalized()
	var e1 := mz.cross(Vector3.UP if absf(mz.y) < 0.9 else Vector3.RIGHT).normalized()
	var e2 := mz.cross(e1).normalized()
	var edge := PackedVector2Array()
	for i in 28:
		var ang := TAU * i / 28.0
		edge.append(_flat(m * (e1 * cos(ang) + e2 * sin(ang))))
	# The lit part: sample the front, keep what faces the light.
	var inv_t := m.inverse().transposed()
	var light := LIGHT.normalized()
	var pts := PackedVector2Array()
	for i in 9:
		var t := float(i) / 8.0
		for j in 24:
			var ang := TAU * j / 24.0
			var u := (mz * sqrt(maxf(1.0 - t * t, 0.0)) + (e1 * cos(ang) + e2 * sin(ang)) * t).normalized()
			if (inv_t * u).normalized().dot(light) >= 0.03:
				pts.append(_flat(m * u))
			if i == 0:
				break
	var lit := Geometry2D.convex_hull(pts) if pts.size() >= 3 else PackedVector2Array()
	if _sphere_cache.size() > 400:
		_sphere_cache.clear()
	_sphere_cache[key] = [edge, lit]
	return _sphere_cache[key]


## Half a ring (`half`: -1 the back, 1 the front): a tube along a circle.
static func _ring(ci: CanvasItem, p: Part, v: Transform3D, a: float, w: float, half: int) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var n := 32
	var tube := p.tube * ((v.basis * Vector3(1, 0, 0)).length() + (v.basis * Vector3(0, 0, 1)).length()) * 0.5
	var col := Color(1, 1, 1, a * p.color.a)
	for i in n + 1:
		var ang := TAU * i / n
		var q := v * Vector3(cos(ang), 0.0, sin(ang))
		var out := q - v.origin
		if (half > 0) == (out.z >= 0.0):
			pts.append(_flat(q))
			# Lit as the outside of the tube there faces: out from the
			# ring's middle, tipped toward you.
			var facing := (out.normalized() + Vector3(0.0, 0.35, 0.6 * half)).normalized()
			col = tone(p.color, facing, p.shade)
			col.a = a * p.color.a
			cols.append(col)
		elif pts.size() >= 2:
			_tube(ci, pts, cols, p, tube, w, a)
			pts = PackedVector2Array()
			cols = PackedColorArray()
		else:
			pts = PackedVector2Array()
			cols = PackedColorArray()
	if pts.size() >= 2:
		_tube(ci, pts, cols, p, tube, w, a)


static func _tube(ci: CanvasItem, pts: PackedVector2Array, cols: PackedColorArray, p: Part, tube: float, w: float, a: float) -> void:
	if p.outline:
		ci.draw_polyline(pts, Color(INK, a), tube * 2.0 + w * 2.0, true)
	ci.draw_polyline_colors(pts, cols, tube * 2.0, true)


# ---------------------------------------------------------------- Unit shapes


static var _shapes := {}


## [points, faces (each wound so its normal faces out)] of a unit shape.
static func _shape(kind: Kind) -> Array:
	if _shapes.has(kind):
		return _shapes[kind]
	var pts: Array[Vector3] = []
	var faces: Array[PackedInt32Array] = []
	match kind:
		Kind.BOX:
			for i in 8:
				pts.append(Vector3(0.5 if i & 1 else -0.5, 0.5 if i & 2 else -0.5, 0.5 if i & 4 else -0.5))
			faces = [PackedInt32Array([0, 2, 3, 1]), PackedInt32Array([4, 5, 7, 6]), PackedInt32Array([0, 1, 5, 4]),
					PackedInt32Array([2, 6, 7, 3]), PackedInt32Array([0, 4, 6, 2]), PackedInt32Array([1, 3, 7, 5])]
		Kind.WEDGE:
			var tri := [Vector2(0.0, 0.5), Vector2(0.5, -0.5), Vector2(-0.5, -0.5)]
			for z in [-0.5, 0.5]:
				for q: Vector2 in tri:
					pts.append(Vector3(q.x, q.y, z))
			faces = [PackedInt32Array([0, 1, 2]), PackedInt32Array([3, 5, 4]), PackedInt32Array([0, 3, 4, 1]),
					PackedInt32Array([1, 4, 5, 2]), PackedInt32Array([2, 5, 3, 0])]
		Kind.CYLINDER, Kind.CONE:
			var top := 1.0 if kind == Kind.CYLINDER else 0.0
			for i in SIDES:
				var ang := TAU * i / SIDES
				pts.append(Vector3(cos(ang), -0.5, sin(ang)))
			for i in SIDES:
				var ang := TAU * i / SIDES
				pts.append(Vector3(cos(ang) * top, 0.5, sin(ang) * top))
			var bottom := PackedInt32Array()
			var cap := PackedInt32Array()
			for i in SIDES:
				bottom.append(i)
				cap.append(2 * SIDES - 1 - i)
				var j := (i + 1) % SIDES
				if kind == Kind.CYLINDER:
					faces.append(PackedInt32Array([i, SIDES + i, SIDES + j, j]))
				else:
					faces.append(PackedInt32Array([i, SIDES + i, j]))
			faces.append(bottom)
			if kind == Kind.CYLINDER:
				faces.append(cap)
	# Wind every face outward (away from the middle).
	var mid := Vector3.ZERO
	for q in pts:
		mid += q
	mid /= maxf(pts.size(), 1.0)
	for i in faces.size():
		var f := faces[i]
		var n := (pts[f[1]] - pts[f[0]]).cross(pts[f[2]] - pts[f[0]])
		var fc := Vector3.ZERO
		for k in f:
			fc += pts[k]
		fc /= f.size()
		if n.dot(fc - mid) < 0.0:
			f.reverse()
			faces[i] = f
	_shapes[kind] = [pts, faces]
	return _shapes[kind]
