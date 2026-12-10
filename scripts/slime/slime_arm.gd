class_name SlimeArm
extends Node3D
## The slime's stretchy jelly arm (when it holds the chalk): a tube through
## some points, drawn on the slime's 3D stage with the body's own shading and
## an outline like the body's. It starts inside the body, so the body hides
## its base and the two outlines meet where the arm comes out: it looks
## pulled out of the slime rather than stuck on.
##
## World space, as on the stage: 1 unit = 1 pixel, y up (window point (x, y)
## is (x, -y)).

const ARM_SHADER := preload("res://shaders/slime_arm.gdshader")
const OUTLINE_SHADER := preload("res://shaders/slime_arm_outline.gdshader")
const SIDES := 12
const CAP_RINGS := 3  # Rings rounding off each end.

var _mesh := ArrayMesh.new()
var _arm := MeshInstance3D.new()
var _outline := MeshInstance3D.new()
var _arm_mat := ShaderMaterial.new()
var _outline_mat := ShaderMaterial.new()
var _indices := PackedInt32Array()
var _rings := 0  # Rings the indices were made for.


func _init() -> void:
	_arm_mat.shader = ARM_SHADER
	_outline_mat.shader = OUTLINE_SHADER
	for mi: MeshInstance3D in [_arm, _outline]:
		mi.mesh = _mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_arm.material_override = _arm_mat
	_outline.material_override = _outline_mat
	visible = false


## Shows it through `points` (window pixels, shoulder first) with a radius
## for each, at depth `z`, in `color`, shaded for a body from `top` to
## `bottom` (window y), with an outline `outline_width` wide.
func show_tube(points: PackedVector2Array, radii: PackedFloat32Array, z: float, color: Color, top: float, bottom: float, outline_width: float) -> void:
	var n := points.size()
	if n < 2:
		visible = false
		return
	var centres := PackedVector3Array()
	var tangents := PackedVector3Array()
	for i in n:
		centres.append(Vector3(points[i].x, -points[i].y, z))
	for i in n:
		tangents.append((centres[mini(i + 1, n - 1)] - centres[maxi(i - 1, 0)]).normalized())

	# Rings along the tube, plus a rounded cap at each end.
	var ring_c := PackedVector3Array()
	var ring_t := PackedVector3Array()
	var ring_r := PackedFloat32Array()
	var ring_lean := PackedFloat32Array()  # How far the normals tip along the tube (caps).
	for k in range(CAP_RINGS, 0, -1):
		var a := k / float(CAP_RINGS + 1) * PI * 0.5
		ring_c.append(centres[0] - tangents[0] * radii[0] * sin(a))
		ring_t.append(tangents[0])
		ring_r.append(radii[0] * cos(a))
		ring_lean.append(-sin(a))
	for i in n:
		ring_c.append(centres[i])
		ring_t.append(tangents[i])
		ring_r.append(radii[i])
		ring_lean.append(0.0)
	for k in range(1, CAP_RINGS + 1):
		var a := k / float(CAP_RINGS + 1) * PI * 0.5
		ring_c.append(centres[n - 1] + tangents[n - 1] * radii[n - 1] * sin(a))
		ring_t.append(tangents[n - 1])
		ring_r.append(radii[n - 1] * cos(a))
		ring_lean.append(sin(a))

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	for j in ring_c.size():
		var t := ring_t[j]
		var u := Vector3(-t.y, t.x, 0.0).normalized()  # Across, in the screen's plane.
		var v := Vector3(0, 0, 1)  # Toward you.
		var lean := ring_lean[j]
		for s in SIDES:
			var ang := TAU * s / SIDES
			var out := u * cos(ang) + v * sin(ang)
			verts.append(ring_c[j] + out * ring_r[j])
			normals.append((out * sqrt(1.0 - lean * lean) + t * lean).normalized())

	var rings := ring_c.size()
	if rings != _rings:
		_rings = rings
		_indices = PackedInt32Array()
		for j in rings - 1:
			for s in SIDES:
				var a := j * SIDES + s
				var b := j * SIDES + (s + 1) % SIDES
				var c := a + SIDES
				var d := b + SIDES
				_indices.append_array([a, c, b, b, c, d])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = _indices
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	_arm_mat.set_shader_parameter("color", Vector3(color.r, color.g, color.b))
	_arm_mat.set_shader_parameter("body_span", Vector2(-top, -bottom))
	var dark := color.darkened(0.5)
	_outline_mat.set_shader_parameter("color", Vector3(dark.r, dark.g, dark.b))
	_outline_mat.set_shader_parameter("width", outline_width)
	visible = true


func hide_tube() -> void:
	visible = false
