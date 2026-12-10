class_name PaperPlaneModel
extends Node2D
## The paper plane in 3D (3D extras on): a folded paper dart, wings and keel,
## with dark lines along its edges, on a small 3D stage of its own just round
## it (util/stage_3d.gd), like the slime's. It's seen from a little above,
## so you see the top of its wings, and when it turns round it rolls over
## onto its other side instead of flipping.
##
## Draws in window pixels wherever the plane is (it's top level).

const PAPER_SHADER := preload("res://shaders/paper.gdshader")
const EDGE_SHADER := preload("res://shaders/paper_edges.gdshader")
## How far it's rolled toward you, so you see the tops of its wings (radians).
const TILT := 0.75
const ROLL_SPEED := 7.0  # How fast it rolls over when it turns round.

const WHITE := Color(1.0, 1.0, 0.99)
const BLUE := Color(0.78, 0.84, 0.95)
const STRIPE := Color(1.0, 0.45, 0.5)
const INK := Color(0.3, 0.33, 0.45)

var _stage := Stage3D.new()
var _paper := MeshInstance3D.new()
var _edges := MeshInstance3D.new()
var _edge_mat := ShaderMaterial.new()
var _paper_mat := ShaderMaterial.new()
var _roll := TILT
var _sway := 0.0


func _init() -> void:
	top_level = true
	add_child(_stage)
	_paper_mat.shader = PAPER_SHADER
	_edge_mat.shader = EDGE_SHADER
	_paper.material_override = _paper_mat
	_edges.material_override = _edge_mat
	_build()
	var root := Node3D.new()
	for mi: MeshInstance3D in [_paper, _edges]:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	_stage.add_3d(root)


## Shows it at `at` (window pixels) with its nose pointing at `angle`
## (radians, screen y down) and facing right (`facing` 1) or left (-1),
## `length` pixels long, its edge lines `line` pixels wide. `gliding`: it
## sways a little in the air. `wet`: 0-1, how soaked (it goes darker).
func show_plane(at: Vector2, angle: float, facing: float, length: float, line: float, gliding: bool, wet: float, delta: float) -> void:
	# Facing left is the same plane rolled over onto its other side (and
	# still tilted toward you).
	var want := TILT if facing > 0.0 else PI - TILT
	_roll = lerpf(_roll, want, 1.0 - exp(-ROLL_SPEED * delta))
	_sway = _sway + delta * 3.1 if gliding else 0.0
	var roll := _roll + 0.12 * sin(_sway) * (1.0 if gliding else 0.0)
	var b := Basis(Vector3.BACK, -angle) * Basis(Vector3.RIGHT, roll)
	var node := _paper.get_parent() as Node3D
	node.transform = Transform3D(b.scaled(Vector3.ONE * length), Vector3(at.x, -at.y, 0.0))
	_edge_mat.set_shader_parameter("width", line)
	_paper_mat.set_shader_parameter("wet", wet)
	var r := length * 0.62 + line + 2.0
	_stage.frame(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0))


## The folded dart, nose along +x, 1 unit long, the fold along the top (y 0)
## and the keel hanging under it.
func _build() -> void:
	var nose := Vector3(0.5, 0.0, 0.0)
	var tail := Vector3(-0.5, 0.0, 0.0)
	var keel := Vector3(-0.42, -0.17, 0.0)
	var span := 0.3
	var tips: Array[Vector3] = [Vector3(-0.5, 0.05, span), Vector3(-0.5, 0.05, -span)]
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var nrm := PackedVector3Array()
	var tri := func(p: Vector3, q: Vector3, r: Vector3, col: Color) -> void:
		var n := (q - p).cross(r - p).normalized()
		for x: Vector3 in [p, q, r]:
			v.append(x)
			c.append(col)
			nrm.append(n)
	tri.call(nose, tail, keel, BLUE)
	for tip in tips:
		tri.call(nose, tail, tip, WHITE)
		# A stripe along each wing near its tail, a hair above the paper.
		var a := tail.lerp(tip, 0.55) + Vector3(0.1, 0.004, 0.0)
		var b := a + Vector3(0.17, 0.0, 0.0)
		var across := Vector3(0.0, 0.0, 0.05 * signf(tip.z))
		tri.call(a, b, b + across, STRIPE)
		tri.call(a, b + across, a + across, STRIPE)
	var paper := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = nrm
	arrays[Mesh.ARRAY_COLOR] = c
	paper.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_paper.mesh = paper

	# The edges: round each wing, round the keel, and the centre fold.
	var ev := PackedVector3Array()
	var ec := PackedColorArray()
	var eo := PackedFloat32Array()
	var edge := func(p: Vector3, q: Vector3, col: Color) -> void:
		# A quad of two triangles: p and q, each on both sides of the line.
		# (Seen from q the line runs the other way, so its sides swap.)
		for corner: Array in [[p, q, 1.0], [p, q, -1.0], [q, p, -1.0], [p, q, -1.0], [q, p, 1.0], [q, p, -1.0]]:
			var at: Vector3 = corner[0]
			var other: Vector3 = corner[1]
			ev.append(at)
			ec.append(col)
			eo.append_array([other.x, other.y, other.z, corner[2]])
	for tip in tips:
		edge.call(nose, tip, INK)
		edge.call(tip, tail, INK)
	edge.call(nose, keel, INK)
	edge.call(keel, tail, INK)
	edge.call(nose, tail, INK.lerp(WHITE, 0.45))
	var lines := ArrayMesh.new()
	var la := []
	la.resize(Mesh.ARRAY_MAX)
	la[Mesh.ARRAY_VERTEX] = ev
	la[Mesh.ARRAY_COLOR] = ec
	la[Mesh.ARRAY_CUSTOM0] = eo
	lines.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, la, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	_edges.mesh = lines
	# The vertices move in the shader: never cull the lines.
	_edges.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
