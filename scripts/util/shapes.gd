class_name Shapes
extends RefCounted
## Small polygon helpers shared by the drawing code and the click-through region.


static func ellipse(c: Vector2, rx: float, ry: float, rot := 0.0, n := 20) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(n)
	var cr := cos(rot)
	var sr := sin(rot)
	for i in n:
		var a := TAU * i / n
		var x := cos(a) * rx
		var y := sin(a) * ry
		pts[i] = c + Vector2(x * cr - y * sr, x * sr + y * cr)
	return pts


## Lower half of an ellipse, closed along its flat top edge.
static func half_ellipse(c: Vector2, rx: float, ry: float, n := 12) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		var a := PI * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func heart(c: Vector2, size: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var k := size / 16.0
	for i in 28:
		var a := TAU * i / 28.0
		var x := 16.0 * pow(sin(a), 3)
		var y := -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))
		pts.append(c + Vector2(x, y + 2.0) * k)
	return pts


static func star(c: Vector2, r_out: float, r_in: float, points := 4, rot := 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in points * 2:
		var a := rot + PI * i / points - PI * 0.5
		var r := r_out if i % 2 == 0 else r_in
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


static func rect(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


## A rectangle with its corners cut off (an octagon): a cheap rounded box.
static func chamfer_rect(r: Rect2, k: float) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	k = minf(k, minf(r.size.x, r.size.y) * 0.5)
	return PackedVector2Array([
		Vector2(a.x + k, a.y), Vector2(b.x - k, a.y), Vector2(b.x, a.y + k), Vector2(b.x, b.y - k),
		Vector2(b.x - k, b.y), Vector2(a.x + k, b.y), Vector2(a.x, b.y - k), Vector2(a.x, a.y + k),
	])


## A rect with each corner cut off by its own amount: `k` is [top left,
## top right, bottom right, bottom left], each along both edges.
static func chamfer_corners(r: Rect2, k: PackedFloat32Array) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	var most := minf(r.size.x, r.size.y) * 0.5
	var tl := clampf(k[0], 0.0, most)
	var tr := clampf(k[1], 0.0, most)
	var br := clampf(k[2], 0.0, most)
	var bl := clampf(k[3], 0.0, most)
	return PackedVector2Array([
		Vector2(a.x + tl, a.y), Vector2(b.x - tr, a.y), Vector2(b.x, a.y + tr), Vector2(b.x, b.y - br),
		Vector2(b.x - br, b.y), Vector2(a.x + bl, b.y), Vector2(a.x, b.y - bl), Vector2(a.x, a.y + tl),
	])


## Grows a rect outward to a grid, so tiny movements don't change it.
static func snap_rect(r: Rect2, q: float) -> Rect2:
	var a := (r.position / q).floor() * q
	var b := (r.end / q).ceil() * q
	return Rect2(a, b - a)
