class_name ToyModel
extends Node2D
## A toy in 3D (3D extras on): the parts it's made of (util/flat3d.gd) as
## real meshes on a small 3D stage of its own (util/stage_3d.gd), seen
## through the same VIEW and drawn with the same cartoon light and outlines
## as the flat drawing of it, so switching 3D extras on and off changes how
## solid it looks, not what it looks like.
##
## The toy puts it at the window's origin (`position = -toy.position`), so
## it draws in window pixels, and calls show_parts() each frame.

const SOLID := preload("res://shaders/toy3d.gdshader")
const EDGE := preload("res://shaders/toy3d_outline.gdshader")

var _stage := Stage3D.new()
var _root := Node3D.new()
var _solids: Array[MeshInstance3D] = []
var _edges: Array[MeshInstance3D] = []
var _kinds: Array = []  # What each instance is now ([kind, tube]).

static var _meshes := {}  # [kind, tube, outline] -> Mesh.
static var _mats := {}  # Material by colour, gloss and shade.
static var _edge_mats := {}  # By width.


func _init() -> void:
	add_child(_stage)
	_stage.add_3d(_root)


## Shows `parts` with the toy's origin at `at` (window pixels), faded to
## `a`, with outlines for `ui`.
func show_parts(parts: Array[Flat3D.Part], at: Vector2, a: float, ui: float) -> void:
	modulate = Color(a, a, a, a)  # The stage's picture is premultiplied.
	_root.transform = Transform3D(Flat3D.VIEW, Vector3(at.x, -at.y, 0.0))
	var width := snappedf(Flat3D.OUTLINE * ui, 0.1)
	var bounds := Rect2()
	for i in parts.size():
		var p := parts[i]
		var kind := [p.kind, snappedf(p.tube, 0.01) if p.kind == Flat3D.Kind.RING else 0.0]
		if i >= _solids.size():
			var s := MeshInstance3D.new()
			var e := MeshInstance3D.new()
			for mi in [s, e]:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_root.add_child(mi)
			_solids.append(s)
			_edges.append(e)
			_kinds.append(null)
		if _kinds[i] != kind:
			_kinds[i] = kind
			_solids[i].mesh = _mesh(p.kind, kind[1], false)
			_edges[i].mesh = _mesh(p.kind, kind[1], true)
		_solids[i].visible = true
		_edges[i].visible = p.outline
		_solids[i].transform = p.xf
		_edges[i].transform = p.xf
		_solids[i].material_override = _material(p)
		_edges[i].material_override = _edge(width)
		# How much of the window it covers.
		var v := Transform3D(Flat3D.VIEW, Vector3.ZERO) * p.xf
		var reach := Vector2((v.basis.x.abs() + v.basis.y.abs() + v.basis.z.abs()).x, (v.basis.x.abs() + v.basis.y.abs() + v.basis.z.abs()).y)
		var r := Rect2(Vector2(v.origin.x, -v.origin.y) - reach, reach * 2.0)
		bounds = r if i == 0 else bounds.merge(r)
	for i in range(parts.size(), _solids.size()):
		_solids[i].visible = false
		_edges[i].visible = false
	_stage.frame(Rect2(bounds.position + at, bounds.size).grow(width + 2.0))


static func _material(p: Flat3D.Part) -> ShaderMaterial:
	var c := p.color
	var key := [snappedf(c.r, 0.004), snappedf(c.g, 0.004), snappedf(c.b, 0.004), p.gloss, p.shade]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = SOLID
		m.set_shader_parameter("albedo", Color(c, 1.0))
		m.set_shader_parameter("gloss", p.gloss)
		m.set_shader_parameter("shade", p.shade)
		if _mats.size() > 300:
			_mats.clear()
		_mats[key] = m
	return _mats[key]


static func _edge(width: float) -> ShaderMaterial:
	if not _edge_mats.has(width):
		var m := ShaderMaterial.new()
		m.shader = EDGE
		m.set_shader_parameter("width", width)
		m.set_shader_parameter("ink", Flat3D.INK)
		_edge_mats[width] = m
	return _edge_mats[width]


## The unit mesh of a kind of part (see Flat3D.Part); for its outline, with
## its normals smoothed across corners.
static func _mesh(kind: Flat3D.Kind, tube: float, outline: bool) -> Mesh:
	var key := [kind, tube, outline]
	if _meshes.has(key):
		return _meshes[key]
	var mesh: Mesh
	match kind:
		Flat3D.Kind.BOX:
			var b := BoxMesh.new()
			b.size = Vector3.ONE
			mesh = b
		Flat3D.Kind.WEDGE:
			mesh = _wedge()
		Flat3D.Kind.CYLINDER, Flat3D.Kind.CONE:
			var c := CylinderMesh.new()
			c.top_radius = 1.0 if kind == Flat3D.Kind.CYLINDER else 0.0
			c.bottom_radius = 1.0
			c.height = 1.0
			c.radial_segments = 20
			c.rings = 1
			mesh = c
		Flat3D.Kind.SPHERE:
			var s := SphereMesh.new()
			s.radius = 1.0
			s.height = 2.0
			s.radial_segments = 24
			s.rings = 12
			mesh = s
		Flat3D.Kind.RING:
			var t := TorusMesh.new()
			t.inner_radius = 1.0 - tube
			t.outer_radius = 1.0 + tube
			t.rings = 32
			t.ring_segments = 10
			mesh = t
	if outline:
		mesh = _smoothed(mesh)
	_meshes[key] = mesh
	return mesh


## A triangular block: the unit WEDGE (Flat3D), flat-shaded.
static func _wedge() -> ArrayMesh:
	var tri := [Vector3(0.0, 0.5, 0.0), Vector3(0.5, -0.5, 0.0), Vector3(-0.5, -0.5, 0.0)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var back := Vector3(0.0, 0.0, -0.5)
	var front := Vector3(0.0, 0.0, 0.5)
	var faces := [[tri[0] + front, tri[2] + front, tri[1] + front], [tri[0] + back, tri[1] + back, tri[2] + back]]
	for i in 3:
		var p: Vector3 = tri[i]
		var q: Vector3 = tri[(i + 1) % 3]
		faces.append([p + back, p + front, q + front])
		faces.append([p + back, q + front, q + back])
	for f: Array in faces:
		var n: Vector3 = (f[2] - f[0]).cross(f[1] - f[0]).normalized()
		var mid: Vector3 = (f[0] + f[1] + f[2]) / 3.0
		if n.dot(mid) < 0.0:
			n = -n
			f = [f[0], f[2], f[1]]
		for v: Vector3 in f:
			st.set_normal(n)
			st.add_vertex(v)
	return st.commit()


## `mesh` with each corner's normals averaged (for outlines that don't split).
static func _smoothed(mesh: Mesh) -> ArrayMesh:
	var arr: Array = mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var sums := {}
	for i in vs.size():
		var k := vs[i].snapped(Vector3.ONE * 0.0001)
		sums[k] = sums.get(k, Vector3.ZERO) + ns[i]
	var out := PackedVector3Array()
	out.resize(vs.size())
	for i in vs.size():
		var k := vs[i].snapped(Vector3.ONE * 0.0001)
		var n: Vector3 = sums[k]
		out[i] = n.normalized() if n.length() > 1e-6 else ns[i]
	var a2 := []
	a2.resize(Mesh.ARRAY_MAX)
	a2[Mesh.ARRAY_VERTEX] = vs
	a2[Mesh.ARRAY_NORMAL] = out
	if arr[Mesh.ARRAY_INDEX] != null:
		a2[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
	return m
