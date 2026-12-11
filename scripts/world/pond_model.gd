class_name PondModel
extends Node2D
## The fishing pond in 3D (3D extras on): a grassy bank of earth sitting on
## the floor, a hollow of water in it, rocks in clumps round the edge, tufts
## of grass, two lily pads and reeds at one end, on a small 3D stage of its
## own (util/stage_3d.gd), like the slime's. It's tilted toward you
## (ELEVATION) so you look down onto the water, about as the flat pond is
## drawn, and drawn in the same cartoon style as the slime and its hats:
## two-tone shading and dark outlines. The water is a shader
## (shaders/pond3d_water.gdshader): waves that catch the light, ripples and
## fish shadows. The rod, line and float stay flat, drawn over it (pond.gd).
##
## Built in its own units (UNIT pixels each at ui 1, depth stretched by
## DEEP), then turned and scaled into window pixels. Pond.gd puts it at the
## window's origin, so it draws in window pixels.

const SOLID_SHADER := preload("res://shaders/pond3d.gdshader")
const OUTLINE_SHADER := preload("res://shaders/pond3d_outline.gdshader")
const WATER_SHADER := preload("res://shaders/pond3d_water.gdshader")
const UNIT := 50.0  # Pixels per unit, at ui 1.
const DEEP := 4.0 / 3.0  # How much deeper than wide it's built (front to back).
const ELEVATION := deg_to_rad(22.0)  # How far it's tipped toward you.
const WATER := Vector2(2.0, 0.9)  # The water's half width and depth (units).
const WATER_Y := -0.05  # The water's level (the grass is at 0).
const FLOOR_Y := -0.26  # Where the bank meets the floor.
const FLOOR_Z := 1.49  # How far out in front the bank reaches the floor.
const INK := Color(0.25, 0.2, 0.3)
const EARTH := Color(0.6, 0.42, 0.27)
const EARTH_LOW := Color(0.42, 0.28, 0.18)
const TURF := Color(0.47, 0.74, 0.36)
const TURF_DARK := Color(0.33, 0.58, 0.28)
const MUD := Color(0.36, 0.28, 0.2)
const LILY := Color(0.38, 0.68, 0.32)
const REED := Color(0.34, 0.62, 0.3)
const CATTAIL := Color(0.5, 0.32, 0.18)

var _stage := Stage3D.new()
var _root := Node3D.new()
var _water_mat := ShaderMaterial.new()
var _rng := RandomNumberGenerator.new()
var _rocks: Array = []  # [middle, radius] (units), to keep the grass off them.


## `reeds_side`: which end the reeds grow at (-1 left, 1 right).
func _init(reeds_side := 1.0) -> void:
	_rng.randomize()
	add_child(_stage)
	_stage.add_3d(_root)
	var end := 0.0 if reeds_side > 0.0 else PI
	_bank()
	_water()
	_rocks_round(end)
	_reeds(end)
	_grass(end)
	_pads(reeds_side)


## How far above the floor the middle of the water is drawn (pixels at ui 1).
static func water_above_floor() -> float:
	return (_drop(Vector3(0.0, FLOOR_Y, FLOOR_Z)) - _drop(Vector3(0.0, WATER_Y, 0.0))) * UNIT


## How far below its middle a point of the model is drawn (units).
static func _drop(p: Vector3) -> float:
	return -(Basis(Vector3.RIGHT, ELEVATION) * (p * Vector3(1.0, 1.0, DEEP))).y


## Shows it with its front resting on the floor at `floor_at` (window
## pixels), `k` pixels to each of its pixels (it pops up as it comes out).
## `ripples`: up to 8, as the flat pond's shader takes them (in the water's
## own coordinates: x -1 to 1 across, y -1 to 1 back to front); `fish`: 1,
## or less to make the fish dart about.
func show_pond(floor_at: Vector2, k: float, t: float, ripples: PackedVector4Array, fish: float) -> void:
	var s := UNIT * k
	var o := Vector2(floor_at.x, floor_at.y - _drop(Vector3(0.0, FLOOR_Y, FLOOR_Z)) * s)
	var b := Basis(Vector3.RIGHT, ELEVATION) * Basis.from_scale(Vector3(s, s, s * DEEP))
	_root.transform = Transform3D(b, Vector3(o.x, -o.y, 0.0))
	_water_mat.set_shader_parameter("t", t)
	_water_mat.set_shader_parameter("ripples", ripples)
	_water_mat.set_shader_parameter("fish", fish)
	var top := 64.0 * k
	_stage.frame(Rect2(o.x - 150.0 * k, o.y - top, 300.0 * k, top + floor_at.y - o.y + 4.0 * k))


func _material(gloss: float, outline: float, shade := 0.68) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SOLID_SHADER
	m.set_shader_parameter("gloss", gloss)
	m.set_shader_parameter("shade", shade)
	if outline > 0.0:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE_SHADER
		o.set_shader_parameter("width", outline)
		o.set_shader_parameter("ink", INK)
		m.next_pass = o
	return m


func _add(mesh: Mesh, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(mi)


## Adds `mesh` to `st`, moved by `xf` and coloured `col`.
static func _put(st: SurfaceTool, mesh: Mesh, xf: Transform3D, col: Color) -> void:
	var arr: Array = mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var nb := xf.basis.inverse().transposed()
	var idx := PackedInt32Array(range(vs.size()))
	if arr[Mesh.ARRAY_INDEX] != null:
		idx = arr[Mesh.ARRAY_INDEX]
	for i in idx:
		st.set_color(col)
		st.set_normal((nb * ns[i]).normalized())
		st.add_vertex(xf * vs[i])


## The bank: one shape turned round an ellipse, from under the water up over
## the rim and the grassy top, then down its earth sides to the floor.
func _bank() -> void:
	var prof := [
		[1.93, 0.84, -0.16, MUD.darkened(0.25)],
		[1.99, 0.895, -0.04, MUD],
		[2.05, 0.945, 0.025, MUD.lightened(0.15)],
		[2.11, 0.99, 0.05, TURF],
		[2.33, 1.14, 0.075, TURF.lightened(0.08)],
		[2.56, 1.31, 0.045, TURF],
		[2.65, 1.37, -0.005, TURF_DARK],
		[2.70, 1.41, -0.05, EARTH],
		[2.76, 1.46, -0.15, EARTH.darkened(0.06)],
		[2.80, FLOOR_Z, FLOOR_Y, EARTH_LOW],
	]
	var n := 128
	var m := prof.size()
	var ph := [_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		var a := TAU * i / n
		# A wobbly edge, so it isn't a perfect oval (but flat on the floor).
		var wob := 0.022 * sin(3.0 * a + ph[0]) + 0.016 * sin(5.0 * a + ph[1]) + 0.008 * sin(11.0 * a + ph[2])
		for j in m:
			var pr: Array = prof[j]
			var w := 0.0 if j == m - 1 else (wob if j >= 3 else wob * 0.3)
			var y: float = pr[2] + (wob * 0.5 if j >= 3 and j <= 5 else 0.0)
			st.set_color(pr[3])
			st.add_vertex(Vector3(cos(a) * pr[0] * (1.0 + w), y, sin(a) * pr[1] * (1.0 + w)))
	for i in n:
		var i2 := (i + 1) % n
		for j in m - 1:
			var a0 := i * m + j
			var b0 := i2 * m + j
			for v in [a0, a0 + 1, b0, b0, a0 + 1, b0 + 1]:
				st.add_index(v)
	st.generate_normals()
	_add(st.commit(), _material(0.0, 0.035, 0.74))


## The water: a disk whose UV is the ellipse's own coordinates.
func _water() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 64
	var rings := 8
	for rr in rings + 1:
		var s := float(rr) / rings
		for i in n:
			var a := TAU * i / n
			st.set_uv(Vector2(cos(a), sin(a)) * s)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(cos(a) * WATER.x * s, WATER_Y, sin(a) * WATER.y * s))
	for rr in rings:
		for i in n:
			var a0 := rr * n + i
			var a1 := rr * n + (i + 1) % n
			for v in [a0, a1, a0 + n, a1, a1 + n, a0 + n]:
				st.add_index(v)
	_water_mat.shader = WATER_SHADER
	_water_mat.set_shader_parameter("radii", WATER)
	_add(st.commit(), _water_mat)


## Rocks round the water's edge, in clumps with gaps; none at `end` (an
## angle round the water), where the reeds grow.
func _rocks_round(end: float) -> void:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 10
	sphere.rings = 6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := Vector2(2.07, 0.965)
	var a := _rng.randf() * TAU
	var stop := a + TAU - 0.1
	while a < stop:
		for _j in _rng.randi_range(1, 4):
			var size := _rng.randf()
			var r := _rng.randf_range(0.07, 0.1) if size < 0.3 else (_rng.randf_range(0.17, 0.21) if size > 0.85 else _rng.randf_range(0.11, 0.15))
			# Step by distance round the rim, not by angle.
			var step := r * _rng.randf_range(1.3, 1.8) / Vector2(cos(a) * rim.y, sin(a) * rim.x).length() * rim.y
			a += step * 0.5
			if absf(angle_difference(a, end)) > 0.5:
				var out := _rng.randf_range(-0.02, 0.05)
				var sc := Vector3(r, r * _rng.randf_range(0.5, 0.72), r * _rng.randf_range(0.6, 0.8))
				var p := Vector3(cos(a) * (rim.x + out), 0.03 + sc.y * 0.5, sin(a) * (rim.y + out * 0.6))
				var b := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.2, 0.2))
				var shade := _rng.randf_range(0.62, 0.8)
				var tint: Color = [Color(1.0, 0.97, 0.92), Color(0.95, 0.98, 1.03), Color(1.0, 1.0, 0.93)][_rng.randi() % 3]
				_put(st, sphere, Transform3D(b * Basis.from_scale(sc), p), Color(shade * tint.r, shade * tint.g, shade * tint.b))
				_rocks.append([p, r])
			a += step * 0.5
		a += _rng.randf_range(0.12, 0.55)
	_add(st.commit(), _material(0.5, 0.03))


## Reeds in the shallows at `end`, some with cattails, and a few flat leaves.
func _reeds(end: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := 1.0 if end == 0.0 else -1.0
	for i in 7:
		var a := end + (lerpf(-0.42, 0.42, i / 6.0) + _rng.randf_range(-0.04, 0.04)) * side
		var foot := Vector3(cos(a) * (WATER.x - 0.03), WATER_Y - 0.01, sin(a) * (WATER.y - 0.03))
		var h := _rng.randf_range(0.65, 1.05)
		var stem := CylinderMesh.new()
		stem.top_radius = 0.016
		stem.bottom_radius = 0.028
		stem.height = h
		stem.radial_segments = 6
		stem.rings = 1
		var b := Basis(Vector3.FORWARD, -_rng.randf_range(0.02, 0.18) * side) * Basis(Vector3.RIGHT, _rng.randf_range(-0.12, 0.12))
		_put(st, stem, Transform3D(b, foot + b.y * h * 0.5), REED)
		if _rng.randf() < 0.6:
			var cap := CapsuleMesh.new()
			cap.radius = 0.05
			cap.height = 0.24
			cap.radial_segments = 8
			cap.rings = 2
			_put(st, cap, Transform3D(b, foot + b.y * h * 0.8), CATTAIL)
		for _l in 2:
			var leaf := CylinderMesh.new()
			leaf.top_radius = 0.0
			leaf.bottom_radius = 0.026
			leaf.height = h * _rng.randf_range(0.4, 0.6)
			leaf.radial_segments = 4
			leaf.rings = 1
			var lb := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.FORWARD, _rng.randf_range(-0.45, 0.45))
			_put(st, leaf, Transform3D(lb, foot + lb.y * leaf.height * 0.5), REED)
	_add(st.commit(), _material(0.25, 0.022))


## Tufts of grass on the bank, kept clear of the rocks and the reeds.
func _grass(end: float) -> void:
	var blade := CylinderMesh.new()
	blade.top_radius = 0.0
	blade.bottom_radius = 0.03
	blade.height = 1.0
	blade.radial_segments = 4
	blade.rings = 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var placed := 0
	var tries := 0
	while placed < 40 and tries < 2000:
		tries += 1
		var a := _rng.randf() * TAU
		var s := _rng.randf()
		var c := Vector3(cos(a) * lerpf(2.18, 2.58, s), 0.0, sin(a) * lerpf(1.04, 1.33, s))
		var clear := not (absf(angle_difference(a, end)) < 0.5 and s < 0.3)
		for rk: Array in _rocks:
			if (rk[0] as Vector3).distance_to(c) < rk[1] + 0.1:
				clear = false
		if not clear:
			continue
		placed += 1
		c.y = 0.065 - absf(s - 0.4) * 0.05
		var tall := _rng.randf_range(0.08, 0.14)
		for k in _rng.randi_range(5, 9):
			var off := Vector3(_rng.randf_range(-0.02, 0.02), 0.0, _rng.randf_range(-0.014, 0.014))
			var hh := tall * _rng.randf_range(0.6, 1.1)
			var lean := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.FORWARD, _rng.randf_range(0.03, 0.22))
			_put(st, blade, Transform3D(lean * Basis.from_scale(Vector3(1.0, hh, 1.0)), c + off + lean.y * hh * 0.5), TURF_DARK.lerp(TURF, 0.4 * (k % 2)))
	_add(st.commit(), _material(0.0, 0.0, 0.78))


## Two lily pads (thin round leaves with a notch), one with a flower: where
## the flat pond has them.
func _pads(side: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 2:
		var plane := Vector2(-0.58 * side, 0.32) if i == 0 else Vector2(0.62 * side, -0.42)
		var at := Vector3(plane.x * WATER.x, WATER_Y + 0.01, plane.y * WATER.y)
		_put(st, _pad(0.24 - i * 0.04, 0.6 + i * 2.2), Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.75)), at), LILY)
		if i == 1:
			var petal := SphereMesh.new()
			petal.radial_segments = 8
			petal.rings = 4
			var c := at + Vector3(-0.03, 0.03, 0.0)
			for p in 7:
				var a := TAU * p / 7.0
				var pb := Basis(Vector3.UP, -a) * Basis(Vector3.FORWARD, 0.6)
				_put(st, petal, Transform3D(pb * Basis.from_scale(Vector3(0.05, 0.02, 0.025)), c + Vector3(cos(a), 0.4, sin(a)) * 0.04), Color(1.0, 0.8, 0.88))
			var mid := SphereMesh.new()
			mid.radius = 0.02
			mid.height = 0.034
			_put(st, mid, Transform3D(Basis.IDENTITY, c + Vector3(0.0, 0.028, 0.0)), Color(1.0, 0.85, 0.3))
	_add(st.commit(), _material(0.4, 0.02, 0.8))


## A lily pad's leaf: radius `r`, its notch at angle `notch`.
static func _pad(r: float, notch: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 20
	var th := 0.012
	var up := Vector3(0.0, th, 0.0)
	var pts: Array[Vector3] = [Vector3.ZERO]
	for i in n + 1:
		var a := notch + 0.35 + (TAU - 0.7) * i / n
		pts.append(Vector3(cos(a), 0.0, sin(a)) * r)
	pts.append(Vector3.ZERO)
	for i in range(1, n + 1):
		st.add_vertex(up)
		st.add_vertex(pts[i] + up)
		st.add_vertex(pts[i + 1] + up)
	for i in pts.size() - 1:
		var p := pts[i]
		var q := pts[i + 1]
		for v: Vector3 in [p, q + up, p + up, p, q, q + up]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()
