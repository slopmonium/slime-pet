class_name HatModel
extends Node3D
## A hat as it's drawn: its mesh (hat_mesh.gd), bent by its rig's nodes in
## the shaders, and its outline. It goes on a 3D stage with the slime, so
## the two hide each other where they should.

const BODY_SHADER := preload("res://shaders/hat.gdshader")
const OUTLINE_SHADER := preload("res://shaders/hat_outline.gdshader")

var _mats: Array[ShaderMaterial] = []


func _init(mesh: HatMesh) -> void:
	var meshes := mesh.build()
	# The shaders place the vertices in world space themselves, so the mesh
	# instances stay at the origin and must never be culled.
	var huge := AABB(Vector3(-1.0e5, -1.0e5, -1.0e5), Vector3(2.0e5, 2.0e5, 2.0e5))
	for k in 2:
		var mat := ShaderMaterial.new()
		mat.shader = BODY_SHADER if k == 0 else OUTLINE_SHADER
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[k]
		mi.material_override = mat
		mi.custom_aabb = huge
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_mats.append(mat)


## Shows the hat as `rig` has it now, outlined `outline` pixels wide.
func show_rig(rig: HatRig, outline: float) -> void:
	for mat in _mats:
		mat.set_shader_parameter("node_t", rig.node_t)
		mat.set_shader_parameter("node_q", rig.node_q)
		mat.set_shader_parameter("node_s", rig.scale)
		mat.set_shader_parameter("hat_origin", rig.pose.origin)
		mat.set_shader_parameter("hat_basis", rig.pose.basis)
		mat.set_shader_parameter("hat_inverse", rig.pose.basis.inverse())
		mat.set_shader_parameter("jelly", rig.jelly)
	_mats[1].set_shader_parameter("width", outline)


## Shows it rigid, placed by `pose` (hat space -> world, scale included),
## for meshes tied to node 0 only.
func show_pose(pose: Transform3D, outline: float) -> void:
	var q := pose.basis.get_rotation_quaternion()
	var t := PackedVector3Array([pose.origin])
	var r := PackedVector4Array([Vector4(q.x, q.y, q.z, q.w)])
	t.resize(HatRig.MAX_NODES)
	r.resize(HatRig.MAX_NODES)
	for mat in _mats:
		mat.set_shader_parameter("node_t", t)
		mat.set_shader_parameter("node_q", r)
		mat.set_shader_parameter("node_s", pose.basis.x.length())
		mat.set_shader_parameter("jelly", Vector4(0.0, 0.0, 0.0, 1.0))
	_mats[1].set_shader_parameter("width", outline)
