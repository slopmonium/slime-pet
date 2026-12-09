class_name SlimeView
extends Node3D
## Draws the slime in 3D: the jelly mesh bent to follow the soft body, a dark
## outline around it, a soft shadow under it, and two "skin" textures painted
## onto its front: the belly contents (under the glossy highlights) and the
## face (over them).
##
## Both are still drawn with ordinary 2D drawing calls (skin_painter.gd,
## through `belly_canvas.draw` and `face_canvas.draw`) into small off-screen textures,
## which the body shader projects onto the front of the rest shape. That way
## the face squashes, stretches and turns along with the body.

const BODY_SHADER := preload("res://shaders/slime_body.gdshader")
const OUTLINE_SHADER := preload("res://shaders/slime_outline.gdshader")
const SHADOW_SHADER := preload("res://shaders/blob_shadow.gdshader")

## The part of the rest shape the skins cover, in rest units around the
## centre of mass, y up: x, y (bottom), width, height.
const SKIN_RECT := Rect2(-56.0, -32.0, 112.0, 76.0)

var belly_canvas: Node2D
var face_canvas: Node2D
var skin_scale := 2.0  # Skin pixels per rest unit.

var _belly_skin: SubViewport
var _face_skin: SubViewport

var _body := MeshInstance3D.new()
var _outline := MeshInstance3D.new()
var _shadow := MeshInstance3D.new()
var _body_mat := ShaderMaterial.new()
var _outline_mat := ShaderMaterial.new()
var _shadow_mat := ShaderMaterial.new()


func _init() -> void:
	_belly_skin = _make_skin()
	_face_skin = _make_skin()
	belly_canvas = _belly_skin.get_child(0)
	face_canvas = _face_skin.get_child(0)

	_body_mat.shader = BODY_SHADER
	_outline_mat.shader = OUTLINE_SHADER
	_shadow_mat.shader = SHADOW_SHADER
	_body_mat.set_shader_parameter("skin_rect", Vector4(SKIN_RECT.position.x, SKIN_RECT.position.y, SKIN_RECT.size.x, SKIN_RECT.size.y))

	# The shaders place the vertices in world space themselves, so the mesh
	# instances stay at the origin and must never be culled.
	var huge := AABB(Vector3(-1.0e5, -1.0e5, -1.0e5), Vector3(2.0e5, 2.0e5, 2.0e5))
	for mi: MeshInstance3D in [_body, _outline]:
		mi.custom_aabb = huge
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_body.material_override = _body_mat
	_outline.material_override = _outline_mat

	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_shadow.mesh = quad
	_shadow.material_override = _shadow_mat
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)


func _ready() -> void:
	_body_mat.set_shader_parameter("belly", _belly_skin.get_texture())
	_body_mat.set_shader_parameter("face", _face_skin.get_texture())


func setup(soft: SoftBody) -> void:
	var mesh := SlimeShape.build_mesh(soft.rest_center)
	_body.mesh = mesh
	_outline.mesh = mesh
	var top := -INF
	var bottom := INF
	for p in soft.rest:
		top = maxf(top, p.y)
		bottom = minf(bottom, p.y)
	_body_mat.set_shader_parameter("rest_span", Vector2(top, bottom))
	for mat in [_body_mat, _outline_mat]:
		mat.set_shader_parameter("rest_pts", soft.rest)


## An off-screen, transparent 2D canvas the size of the skin.
func _make_skin() -> SubViewport:
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.size = Vector2i(SKIN_RECT.size * skin_scale)
	vp.add_child(Node2D.new())
	add_child(vp)
	return vp


## Shows the body as it is now, in `color`, with its shadow on the floor
## (darker the closer it is).
func show_body(body: SlimeBody, color: Color) -> void:
	var w := body.world
	var b := body.bounds()
	sync(body.soft, color, Vector4(b.position.x, b.end.x, -b.end.y, -b.position.y))
	var d := w.end.y - body.rect.end.y
	var k := clampf(1.0 - d / (260.0 * body.px), 0.0, 1.0)
	set_shadow(body.soft.com.x, -w.end.y, body.rect.size.x * 0.5 * (0.55 + 0.45 * k), 4.5 * body.px, 0.16 * k)


## Copies the soft body's current shape into the shaders. `bounds` is the
## play area in world space: left x, right x, floor y, ceiling y.
func sync(soft: SoftBody, col: Color, bounds: Vector4) -> void:
	var basis := Basis(soft.rot).scaled(Vector3.ONE * soft.scale)
	var disp := soft.displacements()
	var rgb := Vector3(col.r, col.g, col.b)
	var dark := col.darkened(0.5)
	for mat in [_body_mat, _outline_mat]:
		mat.set_shader_parameter("disp", disp)
		mat.set_shader_parameter("body_basis", basis)
		mat.set_shader_parameter("body_origin", soft.com)
		mat.set_shader_parameter("bounds", bounds)
	_body_mat.set_shader_parameter("color", rgb)
	_outline_mat.set_shader_parameter("color", Vector3(dark.r, dark.g, dark.b))
	_outline_mat.set_shader_parameter("width", clampf(1.7 * soft.scale, 1.4, 5.0))

	var want := clampf(snappedf(soft.scale * 2.0, 0.5), 1.5, 8.0)  # 2 texels per pixel up to 4x.
	if want != skin_scale:
		skin_scale = want
		for vp in [_belly_skin, _face_skin]:
			vp.size = Vector2i((SKIN_RECT.size * skin_scale).ceil())

	belly_canvas.queue_redraw()
	face_canvas.queue_redraw()


## The soft shadow on the floor: centre x and floor y (world space), radius x
## and y in pixels, and opacity (0 hides it).
func set_shadow(x: float, floor_y: float, rx: float, ry: float, alpha: float) -> void:
	_shadow.visible = alpha > 0.002
	_shadow.transform = Transform3D(Basis.from_scale(Vector3(rx * 2.0, ry * 2.0, 1.0)), Vector3(x, floor_y + 1.0, -800.0))
	_shadow_mat.set_shader_parameter("strength", alpha)


## Where a point on the rest shape (rest units around the centre, y up) lands
## in the skin texture, in skin pixels.
func skin_point(rest_xy: Vector2) -> Vector2:
	return Vector2(rest_xy.x - SKIN_RECT.position.x, SKIN_RECT.end.y - rest_xy.y) * skin_scale
