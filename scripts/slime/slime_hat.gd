class_name SlimeHat
extends RefCounted
## The hat it's wearing, if any (or, in its scarf slot, its scarf: worn the
## same way, round its body). Finds where the hat goes on the head as the
## head is drawn right now (slime_view.gd surface_world(), so the hat rides
## every squash, tilt, turn and wobble), runs the hat's physics
## (hats/hat_rig.gd) and has the view draw it (hats/hat_model.gd) on the 3D
## stage with the body. Keeps the hat's outline on screen for clicks.

const OUTLINE := 1.7  # Outline width per pixel of size, like the body's.
## Furthest the head may tip the hat toward or away from you (radians):
## beyond that you'd be looking into it or under it.
const MAX_TIP := 0.25
const MAX_OUTLINE := 5.0
const BAND_CHECKS := 12  # Points round the band kept out of the body.

var design: HatDesign = null
var rig: HatRig = null
## What its pure white parts are drawn as (HatModel.set_tint()): the
## slime's colour, for cat ears.
var tint := Color.WHITE

var _s: Slime
var _slot := &"hat"
var _model: HatModel = null
var _rigid := PackedVector3Array()  # Round the hat's rigid part (hat space).
var _hull := PackedVector2Array()  # Round the hat on screen, window pixels.


func _init(slime: Slime, slot := &"hat") -> void:
	_s = slime
	_slot = slot


## The id of the hat it has on ("" for none).
func id() -> String:
	return design.id if design != null else ""


## Puts on the hat `hat_id` (HatCatalog), or takes it off ("").
func wear(hat_id: String) -> void:
	wear_design(HatCatalog.make(hat_id))


## Puts on `d` (a scarf, say), or takes it off (null).
func wear_design(d: HatDesign) -> void:
	design = d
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
	_s.view.show_hat(_model, _slot)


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
	var shape := _body()
	rig.update(delta, seat(shape), shape)
	_model.show_rig(rig, clampf(OUTLINE * _s.body.px, 1.4, MAX_OUTLINE))
	_model.set_tint(tint)
	_model.visible = true
	_hull = Geometry2D.convex_hull(rig.screen_points(_rigid))
	if _hull.size() > 1:
		_hull.remove_at(_hull.size() - 1)  # convex_hull() repeats the first point.


## Where the hat goes: hat space -> the stage's world. Its origin is the
## middle of the band, placed among four points round the head at the
## band's height (left, right, front and back), which it turns and tips
## with, and pushed up if the top of the head stretches up further than
## that, or the band would sink into the body's `shape` (a head squashed
## wide, or a cube's flat top), so the head doesn't poke through. It
## doesn't squash with the head, only grows with it.
func seat(shape: HatBody) -> Transform3D:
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
	if design.round_body:
		# Round the body: right where it is, as it turns and tips, and as wide
		# as it is there now (it bulges as it squashes), so it never sinks in.
		var wide := maxf(left.distance_to(right), front.distance_to(back)) / (2.0 * r * body.px)
		return Transform3D(Basis(x, up, z).scaled_local(Vector3.ONE * body.px * clampf(wide, 0.85, 1.8)), middle)
	var top_y := SlimeShape.HEIGHT - body.rc
	var rise := (view.surface_world(Vector3(0.0, top_y, 0.0)) - middle).dot(up) - (top_y - y) * body.px
	middle += up * maxf(rise, 0.0)
	var lean := Basis.from_euler(design.lean)
	var on_head := Transform3D(Basis(x, up, z).scaled_local(Vector3.ONE * body.px), middle)
	var placed := on_head * Transform3D(lean, Vector3(0.0, HatRig.rest_on_rim(lean, _rim()), 0.0))
	# Where the hat meets the head at rest (which a narrow base, like the
	# sprout's, sits inside), kept out of the head as it is now.
	var meet := SlimeShape.radius_at(y_feet)
	var clear := 0.0
	for k in BAND_CHECKS:
		var a := TAU * k / BAND_CHECKS
		clear = maxf(clear, shape.clearance(placed * (Vector3(cos(a), 0.0, sin(a)) * meet), up))
	placed.origin += up * clear
	return placed


## The radius of the band the hat rests on (hat units).
func _rim() -> float:
	return design.rim if design.rim > 0.0 else SlimeShape.radius_at(design.seat * SlimeShape.HEIGHT)


## The slime's body as it's drawn right now, for the hat's soft parts to
## stay out of. At rest its top is an ellipsoid (SlimeShape.dome()); this
## fits one through the middle of its four sides and the top of its head as
## they are now, so it squashes, stretches and tips with the body, and
## squares it off as the slime turns into a cube (whose corners a brim must
## clear too).
func _body() -> HatBody:
	var view := _s.view
	var dome := SlimeShape.dome()
	var y := dome.origin.y - _s.body.rc
	var r := SlimeShape.HALF_W
	var left := view.surface_world(Vector3(-r, y, 0.0))
	var right := view.surface_world(Vector3(r, y, 0.0))
	var front := view.surface_world(Vector3(0.0, y, r))
	var back := view.surface_world(Vector3(0.0, y, -r))
	var middle := (left + right + front + back) * 0.25
	var top := view.surface_world(Vector3(0.0, SlimeShape.HEIGHT - _s.body.rc, 0.0))
	var fit := Basis((right - left) * 0.5, top - middle, (front - back) * 0.5)
	return HatBody.new(Transform3D(fit, middle), lerpf(2.0, SlimeShape.CUBE_ROUND, _s.body.soft.morph))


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


## How near a soft part of the hat (a brim, a pom-pom) its hold spot must be
## to ride along with it (hat units).
const HOLD_REACH := 12.0


## Where it holds things the slime carries on its head (the design's `hold`),
## in window pixels as the hat is now; Vector2.INF without a hat. Near a soft
## part it moves with that part's nearest node (as the mesh does), so a bird
## on a brim bobs with the brim; anywhere else, with the hat itself.
func hold_point() -> Vector2:
	if rig == null or _model == null or not _model.visible:
		return Vector2.INF
	var h := design.hold if design.hold != Vector3.INF else Vector3(0.0, design.height, 0.0)
	var w := rig.pose * h
	var best := HOLD_REACH
	for part in rig.parts:
		for i in mini(part.rest.size(), part.x.size()):
			var d := part.rest[i].distance_to(h)
			if d < best:
				best = d
				w = part.x[i] + part.rot[i] * ((h - part.rest[i]) * rig.scale)
	return Vector2(w.x, -w.y)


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
	if hull.size() < 4:
		return
	# Grown by as much as snapping can pull it in, plus the outline: on
	# Windows the region also clips what's drawn (passthrough.gd), so a tight
	# one shaves the tip off a pompom or the end off a scarf.
	var grown := Geometry2D.offset_polygon(hull, 4.0 + MAX_OUTLINE + 1.0, Geometry2D.JOIN_MITER)
	out.append(grown[0] if grown.size() == 1 else hull)
