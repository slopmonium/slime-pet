class_name Stage3D
extends Node2D
## A small 3D scene drawn into the 2D canvas, covering just the rectangle
## given to frame().
##
## The 3D nodes added with add_3d() are rendered off-screen by their own
## viewport, through an orthographic camera that looks at that rectangle
## only, and the picture is drawn there. One 3D unit is one pixel of this
## node (keep it unscaled), with y pointing up: point (x, y) is 3D (x, -y).
##
## Rendering 3D over just this rectangle instead of the whole window is what
## keeps 3D cheap here: a window-sized 3D pass (multisampled, too) costs the
## GPU far more than the few things in it.
##
## The rectangle is snapped to whole pixels, so the picture lands exactly on
## the screen's pixels (as sharp as rendering straight into the window). The
## off-screen image is sized in steps of GRID pixels with one step to spare,
## and only shrinks after it's been too big for a while, so it's rarely
## replaced while things move about.

const GRID := 32
## It shrinks once it has been this many GRID steps bigger than it needs to
## be for SHRINK_DELAY frames in a row.
const SHRINK_AFTER := 2
const SHRINK_DELAY := 60

## Multisampling (smooth edges). The picture is small, so it's cheap.
var msaa := Viewport.MSAA_2X:
	set(v):
		msaa = v
		_vp.msaa_3d = v

var _vp := SubViewport.new()
var _cam := Camera3D.new()
var _rect := Rect2i(0, 0, GRID, GRID)  # What it covers, in pixels.
var _roomy := 0  # Frames in a row it has been too big.


func _init() -> void:
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = msaa
	_vp.size = _rect.size
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_cam.near = 10.0
	_cam.far = 4000.0
	_cam.current = true
	_vp.add_child(_cam)
	add_child(_vp)
	# The picture's edges are already blended with transparency (multisampling
	# averages them with the clear colour), so it's premultiplied.
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	material = mat
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func add_3d(node: Node3D) -> void:
	_vp.add_child(node)


## Covers (at least) `r`, in pixels. The camera sits at z 1500 and sees from
## z 1490 down to z -2500.
func frame(r: Rect2) -> void:
	var size := _vp.size
	var need := Vector2i(((r.size + Vector2(2.0, 2.0)) / GRID).ceil()) * GRID + Vector2i(GRID, GRID)
	var roomy := false
	for i in 2:
		if need[i] > size[i]:
			size[i] = need[i]
		elif need[i] + SHRINK_AFTER * GRID <= size[i]:
			roomy = true
	_roomy = _roomy + 1 if roomy else 0
	if _roomy > SHRINK_DELAY:
		_roomy = 0
		size = size.min(need)
	if size != _vp.size:
		_vp.size = size
	_rect = Rect2i(Vector2i((r.get_center() - Vector2(size) * 0.5).floor()), size)
	var c := Vector2(_rect.position) + Vector2(size) * 0.5
	_cam.size = size.y
	_cam.position = Vector3(c.x, -c.y, 1500.0)
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(_vp.get_texture(), Rect2(_rect), false)
