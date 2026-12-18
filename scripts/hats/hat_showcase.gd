class_name HatShowcase
extends SubViewport
## Pictures of hats for the menu's Style page: each hat on a little slime
## head, turning slowly and bobbing, so you see it all round and its soft
## parts move. One 3D stage draws them all, each at its own spot, which
## costs much less than a stage each; the menu draws the whole picture over
## its tiles.
##
## Like the slime's stage, 1 unit is 1 pixel of this viewport, y up.
##
## It also draws your slimes for the menu's Slimes page (show_slimes()):
## each a whole little slime in its own color, wearing its hat, swaying a
## little but facing you; the menu draws their faces on (face()).

const TURN := 0.45  # Radians per second.
const TIP := 0.35  # Seen from a little above.
const HEAD_DEPTH := 22.0  # How much of the head shows below the band (hat units).

var _designs: Array[HatDesign] = []
var _spots: Array[Rect2] = []
var _rigs: Array[HatRig] = []
var _hats: Array[HatModel] = []
var _heads: Array[HatModel] = []
var _sizes := PackedFloat32Array()  # Pixels per hat unit, each.
var _cam := Camera3D.new()
var _time := 0.0
var _outline := 1.5
var _whole := false  # Whole slimes (the Slimes page), not just heads.


func _init() -> void:
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_cam.near = 10.0
	_cam.far = 4000.0
	_cam.current = true
	add_child(_cam)


## Shows `designs` (a null one is no hat, just the head), each in its spot
## (`spots`, this viewport's pixels), on heads of `color`, outlined about
## `outline` pixels wide. `px` is the viewport's size.
func show_hats(designs: Array[HatDesign], spots: Array[Rect2], px: Vector2i, color: Color, outline: float) -> void:
	var colors: Array[Color] = []
	colors.resize(designs.size())
	colors.fill(color)
	_show(designs, spots, px, colors, outline, false)


## Shows whole slimes, one in each spot: of `colors`, in `designs` (null for
## no hat).
func show_slimes(designs: Array[HatDesign], spots: Array[Rect2], px: Vector2i, colors: Array[Color], outline: float) -> void:
	_show(designs, spots, px, colors, outline, true)


## Moves the pictures to new spots (the list scrolled), keeping them as they
## are.
func move_to(spots: Array[Rect2]) -> void:
	if spots.size() == _spots.size():
		_spots = spots


## Where to draw slime `i`'s face (show_slimes()), in this viewport's
## pixels: [left eye, right eye, mouth, eye size].
func face(i: int) -> Array:
	var pose := _head_pose(i)
	var band := _band(i)
	var y := SlimeShape.HEIGHT * 0.44
	var r := SlimeShape.radius_at(y)
	var out := []
	for side: float in [-1.0, 1.0]:
		var p := pose * Vector3(side * r * 0.4, y - band, r * 0.9)
		out.append(Vector2(p.x, -p.y))
	var m := pose * Vector3(0.0, y - 9.0 - band, r * 0.98)
	out.append(Vector2(m.x, -m.y))
	out.append(r * 0.16 * _sizes[i])
	return out


func _band(i: int) -> float:
	return (_designs[i].seat if _designs[i] != null else 0.9) * SlimeShape.HEIGHT


## How much shows below the band: a bit of head, or (whole) down to its feet.
func _depth(i: int) -> float:
	return _band(i) if _whole else HEAD_DEPTH


func _show(designs: Array[HatDesign], spots: Array[Rect2], px: Vector2i, colors: Array[Color], outline: float, whole: bool) -> void:
	_whole = whole
	for m in _hats + _heads:
		if m != null:
			m.queue_free()
	_designs = designs
	_spots = spots
	_rigs.clear()
	_hats.clear()
	_heads.clear()
	_sizes.clear()
	_outline = outline
	size = px
	_cam.size = px.y
	_cam.position = Vector3(px.x * 0.5, -px.y * 0.5, 1500.0)
	for i in designs.size():
		var d := designs[i]
		var seat := d.seat if d != null else 0.9
		var height := d.height if d != null else 0.0
		var depth := seat * SlimeShape.HEIGHT if whole else HEAD_DEPTH
		var half := maxf(d.width if d != null else 0.0, SlimeShape.radius_at(maxf(seat * SlimeShape.HEIGHT - depth, SlimeShape.HEIGHT * 0.3)))
		var room := spots[i].size
		_sizes.append(minf(room.y * 0.86 / (height + depth + 8.0), room.x * 0.9 / (2.0 * half + 4.0)))
		var head := HatModel.new(_head_mesh(seat, colors[i], depth))
		add_child(head)
		_heads.append(head)
		if d == null:
			_rigs.append(null)
			_hats.append(null)
			continue
		var rig := HatRig.new()
		rig.height = d.height
		rig.rim = d.rim if d.rim > 0.0 else SlimeShape.radius_at(d.seat * SlimeShape.HEIGHT)
		var mesh := HatMesh.new()
		d.build(rig, mesh)
		var hat := HatModel.new(mesh)
		add_child(hat)
		_rigs.append(rig)
		_hats.append(hat)
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	for i in _designs.size():
		var head := _head_pose(i)
		_heads[i].show_pose(head, _outline)
		var d := _designs[i]
		if d == null:
			continue
		var lean := Basis.from_euler(d.lean)
		var seat := head * Transform3D(lean, Vector3(0.0, HatRig.rest_on_rim(lean, _rigs[i].rim), 0.0))
		var feet := head * Transform3D(Basis.IDENTITY, Vector3(0.0, -d.seat * SlimeShape.HEIGHT, 0.0))
		_rigs[i].update(delta, seat, HatBody.new(feet * SlimeShape.dome()))
		_hats[i].show_rig(_rigs[i], _outline)


## Where card `i`'s head goes: turning, tipped toward you, bobbing a little
## (each out of step with the others), its band in the middle of the spot.
func _head_pose(i: int) -> Transform3D:
	var d := _designs[i]
	var px := _sizes[i]
	var height := d.height if d != null else 0.0
	var spot := _spots[i]
	var band_y := spot.get_center().y + (height - _depth(i)) * 0.5 * px
	var bob := sin(_time * 2.2 + i * 1.7) * 1.2 * px
	var b := Basis(Vector3.RIGHT, TIP) * Basis(Vector3.UP, _time * TURN + i * 0.8)
	if _whole:
		# Facing you, swaying a little (the menu draws its face on).
		bob *= 0.5
		b = Basis(Vector3.RIGHT, 0.12) * Basis(Vector3.UP, sin(_time * 0.9 + i * 1.3) * 0.3)
	return Transform3D(b.scaled_local(Vector3.ONE * px), Vector3(spot.get_center().x, -band_y + bob, 0.0))


## The top of a slime's head, from `depth` below a band at `seat` (all of
## it, down to its feet, for a depth of the band's height).
static func _head_mesh(seat: float, color: Color, depth: float) -> HatMesh:
	var mesh := HatMesh.new()
	mesh.paint(color, 0.6)
	var band := seat * SlimeShape.HEIGHT
	var prof := PackedVector2Array([Vector2(0.0, -depth)])
	for k in 13:
		var y := lerpf(band - depth, SlimeShape.HEIGHT, float(k) / 12.0)
		prof.append(Vector2(SlimeShape.radius_at(y), y - band))
	prof[13] = Vector2(0.0, SlimeShape.HEIGHT - band)
	mesh.lathe(prof, 32)
	return mesh
