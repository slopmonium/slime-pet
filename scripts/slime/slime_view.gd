class_name SlimeView
extends Node2D
## Draws the slime: its jelly body in 3D (the mesh bent to follow the soft
## body, with a dark outline around it), a soft shadow under it, and two
## "skin" textures painted onto its front: the belly contents (under the
## glossy highlights) and the face (over them).
##
## The 3D is drawn on a small stage just around the body (util/stage_3d.gd),
## not over the whole window, and the stage is drawn into the window like
## any other 2D picture, behind everything else. The shadow is 2D.
##
## The skins are drawn with ordinary 2D drawing calls (skin_painter.gd,
## through `belly_canvas.draw` and `face_canvas.draw`) into small off-screen
## textures, which the body shader projects onto the front of the rest shape.
## That way the face squashes, stretches and turns along with the body.
##
## It draws in window pixels wherever the slime is (it's top level).

const BODY_SHADER := preload("res://shaders/slime_body.gdshader")
const OUTLINE_SHADER := preload("res://shaders/slime_outline.gdshader")

## The part of the rest shape the skins cover, in rest units around the
## centre of mass, y up: x, y (bottom), width, height.
const SKIN_RECT := Rect2(-56.0, -32.0, 112.0, 76.0)
## Room the stage leaves around the body's bounds for the mesh and its
## outline, in the body's pixels per rest unit. (The smoothed mesh bulges up
## to about 6.5 of them past the soft body's particles, outline included.)
const PAD := 10.0
const MAX_OUTLINE := 5.0  # Pixels.
const PRESS_ROUND := 6.0  # How round the edge comes out where another slime presses on it (rest units).
const SIGMA := 20.0  # Blend radius of the mesh bending, rest units (`sigma` in the shader).

var belly_canvas: Node2D
var face_canvas: Node2D
var skin_scale := 2.0  # Skin pixels per rest unit.
## How finely it's drawn: the stage's multisampling and the mesh's detail.
var quality := RenderQuality.preset(RenderQuality.DEFAULT):
	set(v):
		quality = v
		_stage.msaa = v.msaa
		_build_mesh()

var _belly_skin: SubViewport
var _face_skin: SubViewport
var _shadow := BlobShadow.new()
var _stage := Stage3D.new()

var _worn := {}  # What it's wearing, by slot (&"hat", &"scarf"): HatModel.
var _arm := SlimeArm.new()
var _body_rect := Rect2()  # The body's bounds as last shown.
var _around := Rect2()  # Round the body, for the stage (show_body()).
var _body := MeshInstance3D.new()
var _outline := MeshInstance3D.new()
var _body_mat := ShaderMaterial.new()
var _outline_mat := ShaderMaterial.new()
var _mesh_origin: Variant = null  # The rest shape's centre of mass (null until setup()).
var _mesh_detail := -1  # Subdivisions of the mesh built so far (-1: none yet).
# What the shaders were last given, for surface_world().
var _rest := PackedVector3Array()
var _disp := PackedVector3Array()
var _basis := Basis.IDENTITY
var _origin := Vector3.ZERO
var _morph := 0.0
var _cube_offset := Vector3.ZERO
var _lobes := Vector3.ZERO  # set_lobes(): count, spread, rc.
var _lobe_offset := Vector3.ZERO


func _init() -> void:
	top_level = true
	z_index = -1  # Behind snacks, the ball, particles and bubbles.
	# The skins are drawn before the stage that shows them (viewports render
	# in tree order), so the face is never a frame behind.
	_belly_skin = _make_skin()
	_face_skin = _make_skin()
	belly_canvas = _belly_skin.get_child(0)
	face_canvas = _face_skin.get_child(0)
	add_child(_shadow)
	add_child(_stage)
	_stage.add_3d(_arm)

	_body_mat.shader = BODY_SHADER
	_outline_mat.shader = OUTLINE_SHADER
	_body_mat.set_shader_parameter("skin_rect", Vector4(SKIN_RECT.position.x, SKIN_RECT.position.y, SKIN_RECT.size.x, SKIN_RECT.size.y))

	# The shaders place the vertices in world space themselves, so the mesh
	# instances stay at the origin and must never be culled.
	var huge := AABB(Vector3(-1.0e5, -1.0e5, -1.0e5), Vector3(2.0e5, 2.0e5, 2.0e5))
	for mi: MeshInstance3D in [_body, _outline]:
		mi.custom_aabb = huge
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stage.add_3d(mi)
	_body.material_override = _body_mat
	_outline.material_override = _outline_mat
	_stage.msaa = quality.msaa


func _ready() -> void:
	_body_mat.set_shader_parameter("belly", _belly_skin.get_texture())
	_body_mat.set_shader_parameter("face", _face_skin.get_texture())


func setup(soft: SoftBody) -> void:
	_mesh_origin = soft.rest_center
	_mesh_detail = -1
	_build_mesh()
	var top := -INF
	var bottom := INF
	for p in soft.rest:
		top = maxf(top, p.y)
		bottom = minf(bottom, p.y)
	_body_mat.set_shader_parameter("rest_span", Vector2(top, bottom))
	_rest = soft.rest
	_disp.resize(_rest.size())
	_disp.fill(Vector3.ZERO)
	_cube_offset = SlimeShape.cube_offset(soft.rest)
	for mat in [_body_mat, _outline_mat]:
		mat.set_shader_parameter("rest_pts", soft.rest)
		mat.set_shader_parameter("cube_basis", SlimeShape.cube_basis())
		mat.set_shader_parameter("cube_half", SlimeShape.CUBE_HALF)
		mat.set_shader_parameter("cube_round", SlimeShape.CUBE_ROUND)
		mat.set_shader_parameter("cube_offset", _cube_offset)
		mat.set_shader_parameter("lobe_size", Vector2(SlimeShape.HALF_W, SlimeShape.HEIGHT))


## Draws it as `count` gumdrops melted together side by side, `spread` lobe
## widths apart (SlimeShape.to_lobes(); a slimeling merged with others), its
## feet `rc` below its centre in rest units. While it's lobed, its other
## shape (SoftBody.morph) is the lobes (SlimeShape.lobe_points()), not the
## cube. A count under 2 is just itself again.
func set_lobes(count: int, spread: float, rc: float) -> void:
	_lobes = Vector3(count, spread, rc) if count > 1 else Vector3.ZERO
	_lobe_offset = SlimeShape.lobe_offset(_rest, count, spread, rc) if count > 1 else Vector3.ZERO
	for mat in [_body_mat, _outline_mat]:
		mat.set_shader_parameter("lobes", _lobes)
		mat.set_shader_parameter("lobe_offset", _lobe_offset)


## (Re)builds the mesh at the quality's detail, once there's a rest shape.
func _build_mesh() -> void:
	if _mesh_origin == null or quality.mesh_detail == _mesh_detail:
		return
	_mesh_detail = quality.mesh_detail
	var mesh := SlimeShape.build_mesh(_mesh_origin, _mesh_detail)
	_body.mesh = mesh
	_outline.mesh = mesh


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


## Leaves the belly skin empty and stops redrawing it (a slimeling has
## nothing in its belly), which saves an off-screen pass every frame.
func no_belly() -> void:
	_belly_skin.render_target_update_mode = SubViewport.UPDATE_ONCE


## Shows the body as it is now, in `color`, with its shadow on the floor
## (darker the closer it is).
func show_body(body: SlimeBody, color: Color) -> void:
	var w := body.world
	var b := body.bounds()
	sync(body.soft, color, Vector4(b.position.x, b.end.x, -b.end.y, -b.position.y))
	# The shaders keep the mesh inside the bounds (its outline can poke out).
	_around = body.rect.grow(PAD * body.px + 2.0).intersection(b.grow(MAX_OUTLINE + 2.0))
	_body_rect = body.rect
	_stage.frame(_around)
	var d := w.end.y - body.rect.end.y
	var k := clampf(1.0 - d / (260.0 * body.px), 0.0, 1.0)
	_shadow.show_at(Vector2(body.soft.com.x, w.end.y - 1.0), Vector2(body.rect.size.x * 0.5 * (0.55 + 0.45 * k), 4.5 * body.px), 0.16 * k)


## Puts `model` (a hat, or in `slot` &"scarf" a scarf) on the stage with
## the body, in place of any other there; null takes it off.
func show_hat(model: HatModel, slot := &"hat") -> void:
	var old: HatModel = _worn.get(slot)
	if is_instance_valid(old):
		old.queue_free()
	_worn[slot] = model
	if model != null:
		_stage.add_3d(model)


## Shows its jelly arm through `points` (window pixels, from inside the body
## out to its hand) with a radius for each, in `color`; no points hides it.
## Returns the rectangle it covers (empty if none), for make_room().
func show_arm(points: PackedVector2Array, radii: PackedFloat32Array, color: Color) -> Rect2:
	if points.size() < 2:
		_arm.hide_tube()
		return Rect2()
	_arm.show_tube(points, radii, _origin.z, color, _body_rect.position.y, _body_rect.end.y, clampf(1.7 * _basis.get_scale().x, 1.4, MAX_OUTLINE))
	var r := Rect2(points[0], Vector2.ZERO)
	var most := 0.0
	for i in points.size():
		r = r.expand(points[i])
		most = maxf(most, radii[i])
	return r.grow(most + MAX_OUTLINE + 2.0)


## Makes room on the stage for things drawn with the body (its hat), round
## `r` (window pixels) as well. Call after show_body().
func make_room(r: Rect2) -> void:
	if r.has_area():
		_stage.frame(_around.merge(r))


## Copies the soft body's current shape into the shaders. `bounds` is the
## play area in world space: left x, right x, floor y, ceiling y.
func sync(soft: SoftBody, col: Color, bounds: Vector4) -> void:
	var basis := Basis(soft.rot).scaled(Vector3.ONE * soft.scale)
	var disp := soft.displacements()
	var morph := soft.morph if _lobes.x < 2.0 else 0.0  # Lobed, the morph isn't the cube.
	var rgb := Vector3(col.r, col.g, col.b)
	var dark := col.darkened(0.5)
	var press := Vector4.ZERO
	if not soft.surfaces.is_empty():
		var s := soft.surfaces[0]
		press = Vector4(s.normal.x, s.normal.y, s.offset, minf(s.depth * 0.5, PRESS_ROUND * soft.scale))
	for mat in [_body_mat, _outline_mat]:
		mat.set_shader_parameter("disp", disp)
		mat.set_shader_parameter("body_basis", basis)
		mat.set_shader_parameter("body_origin", soft.com)
		mat.set_shader_parameter("bounds", bounds)
		mat.set_shader_parameter("cube", morph)
		mat.set_shader_parameter("press", press)
	_body_mat.set_shader_parameter("color", rgb)
	_outline_mat.set_shader_parameter("color", Vector3(dark.r, dark.g, dark.b))
	_outline_mat.set_shader_parameter("width", clampf(1.7 * soft.scale, 1.4, MAX_OUTLINE))
	_disp = disp
	_basis = basis
	_origin = soft.com
	_morph = morph

	var want := clampf(snappedf(soft.scale * 2.0, 0.5), 1.5, 8.0)  # 2 texels per pixel up to 4x.
	if want != skin_scale:
		skin_scale = want
		for vp in [_belly_skin, _face_skin]:
			vp.size = Vector2i((SKIN_RECT.size * skin_scale).ceil())

	belly_canvas.queue_redraw()
	face_canvas.queue_redraw()


## Where a point of the rest shape (rest units around the centre of mass, y
## up) is drawn right now, in the stage's world (pixels, y up): the same
## bending the vertex shader gives the mesh (shaders/slime_deform.gdshaderinc),
## for one point. Things that sit on the body (its hat) use it.
func surface_world(p: Vector3) -> Vector3:
	var k := 1.0 / (SIGMA * SIGMA)
	var w_sum := 0.0
	var d_sum := Vector3.ZERO
	for i in _rest.size():
		var w := exp(-(p - _rest[i]).length_squared() * k)
		w_sum += w
		d_sum += _disp[i] * w
	var base := p
	if _lobes.x >= 2.0:
		base = SlimeShape.to_lobes(p, int(_lobes.x), _lobes.y, _lobes.z) + _lobe_offset
	elif _morph > 0.0:
		base = p.lerp(SlimeShape.to_cube(p) + _cube_offset, _morph)
	return _origin + _basis * (base + d_sum / maxf(w_sum, 1.0e-20))


## Where a point on the rest shape (rest units around the centre, y up) lands
## in the skin texture, in skin pixels.
func skin_point(rest_xy: Vector2) -> Vector2:
	return Vector2(rest_xy.x - SKIN_RECT.position.x, SKIN_RECT.end.y - rest_xy.y) * skin_scale
