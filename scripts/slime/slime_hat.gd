class_name SlimeHat
extends RefCounted
## The hat it's wearing, if any. Finds where the hat goes on the head as the
## head is drawn right now (slime_view.gd surface_world(), so the hat rides
## every squash, tilt, turn and wobble), runs the hat's physics
## (hats/hat_rig.gd) and has the view draw it (hats/hat_model.gd) on the 3D
## stage with the body. Keeps the hat's outline on screen for clicks.

const OUTLINE := 1.7  # Outline width per pixel of size, like the body's.
## Furthest the head may tip the hat toward or away from you (radians):
## beyond that you'd be looking into it or under it.
const MAX_TIP := 0.25
const MAX_OUTLINE := 5.0
## The body, for the hat's parts to stay out of: an ellipsoid (rest units)
## round the gumdrop, centred this high above the feet...
const BODY_CENTER := 29.0
const BODY_RADII := Vector3(49.0, 39.0, 49.0)  # ...this big.

var design: HatDesign = null
var rig: HatRig = null

var _s: Slime
var _model: HatModel = null
var _rigid := PackedVector3Array()  # Round the hat's rigid part (hat space).
var _hull := PackedVector2Array()  # Round the hat on screen, window pixels.


func _init(slime: Slime) -> void:
	_s = slime


## The id of the hat it has on ("" for none).
func id() -> String:
	return design.id if design != null else ""


## Puts on the hat `hat_id` (HatCatalog), or takes it off ("").
func wear(hat_id: String) -> void:
	design = HatCatalog.make(hat_id)
	rig = null
	_model = null
	_hull = PackedVector2Array()
	if design != null:
		rig = HatRig.new()
		rig.height = design.height
		rig.rim = _rim()
		var mesh := HatMesh.new()
		design.build(rig, mesh)
		_rigid = mesh.extremes()
		_model = HatModel.new(mesh)
		_model.visible = false  # Until it's been put on the head.
	_s.view.show_hat(_model)


## Moves it by `offset` pixels (the window moved).
func shift(offset: Vector2) -> void:
	if rig != null:
		rig.shift(Vector3(offset.x, -offset.y, 0.0))
		_hull = Transform2D(0.0, offset) * _hull


## Follows the head for `delta` seconds. Call after the body has been shown
## this frame (SlimeView.show_body()).
func update(delta: float) -> void:
	if rig == null:
		return
	rig.update(delta, seat(), _body())
	_model.show_rig(rig, clampf(OUTLINE * _s.body.px, 1.4, MAX_OUTLINE))
	_model.visible = true
	_hull = Geometry2D.convex_hull(rig.screen_points(_rigid))
	if _hull.size() > 1:
		_hull.remove_at(_hull.size() - 1)  # convex_hull() repeats the first point.


## Where the hat goes: hat space -> the stage's world. Its origin is the
## middle of the band, placed among four points round the head at the
## band's height (left, right, front and back), which it turns and tips
## with, and pushed up if the top of the head stretches up further than
## that (so the head doesn't poke through). It doesn't squash with the
## head, only grows with it.
func seat() -> Transform3D:
	var body := _s.body
	var y_feet := design.seat * SlimeShape.HEIGHT
	var y := y_feet - body.rc
	var r := SlimeShape.radius_at(y_feet) * 0.9
	var view := _s.view
	var left := view.surface_world(Vector3(-r, y, 0.0))
	var right := view.surface_world(Vector3(r, y, 0.0))
	var front := view.surface_world(Vector3(0.0, y, r))
	var back := view.surface_world(Vector3(0.0, y, -r))
	var x := (right - left).normalized()
	var up := (front - back).cross(x).normalized()
	if absf(up.z) > sin(MAX_TIP):
		var flat := Vector2(up.x, up.y).normalized() * cos(MAX_TIP)
		up = Vector3(flat.x, flat.y, signf(up.z) * sin(MAX_TIP))
		x = (x - up * x.dot(up)).normalized()
	var z := x.cross(up)
	var middle := (left + right + front + back) * 0.25
	var top_y := SlimeShape.HEIGHT - body.rc
	var rise := (view.surface_world(Vector3(0.0, top_y, 0.0)) - middle).dot(up) - (top_y - y) * body.px
	middle += up * maxf(rise, 0.0)
	var lean := Basis.from_euler(design.lean)
	var on_head := Transform3D(Basis(x, up, z).scaled_local(Vector3.ONE * body.px), middle)
	return on_head * Transform3D(lean, Vector3(0.0, HatRig.rest_on_rim(lean, _rim()), 0.0))


## The radius of the band the hat rests on (hat units).
func _rim() -> float:
	return design.rim if design.rim > 0.0 else SlimeShape.radius_at(design.seat * SlimeShape.HEIGHT)


## The slime's body as the unit sphere stretched, turned and moved.
func _body() -> Transform3D:
	var soft := _s.body.soft
	var b := Basis(soft.rot)
	var at := soft.com + b * Vector3(0.0, BODY_CENTER - _s.body.rc, 0.0) * soft.scale
	return Transform3D(b.scaled_local(BODY_RADII * soft.scale), at)


## Round the hat on screen (window pixels), or nothing without one.
func rect() -> Rect2:
	if _hull.is_empty():
		return Rect2()
	var r := Rect2(_hull[0], Vector2.ZERO)
	for p in _hull:
		r = r.expand(p)
	return r.grow(MAX_OUTLINE + 2.0)


## Whether `p` (window pixels) is on the hat.
func hit(p: Vector2) -> bool:
	return _hull.size() >= 3 and Geometry2D.is_point_in_polygon(p, _hull)


## The highest point of the hat (window pixels, y), or INF without one.
func top_y() -> float:
	var y := INF
	for p in _hull:
		y = minf(y, p.y)
	return y


## The area that should catch the mouse.
func collect_regions(out: Array[PackedVector2Array]) -> void:
	if _hull.size() < 3:
		return
	var snapped := PackedVector2Array()
	for p in _hull:
		snapped.append(p.snapped(Vector2(8.0, 8.0)))
	var hull := Geometry2D.convex_hull(snapped)
	if hull.size() >= 4:
		out.append(hull)
