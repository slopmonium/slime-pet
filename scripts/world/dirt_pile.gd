class_name DirtPile
extends Toy
## The little heap of dirt the slime kicks up digging for treasure. You
## can't pick it up; it just sits there for a while and fades.

var size := 0.0  # 0-1: grows as the slime digs.


func _init() -> void:
	kind = "dirt"
	z_index = -1  # Behind the slime.
	grabbable = false
	lifetime = 14.0


func is_busy() -> bool:
	return false


func hit(_p: Vector2, _slop: float) -> bool:
	return false


func collect_regions(_out: Array[PackedVector2Array]) -> void:
	pass


func _draw() -> void:
	var a := alpha()
	var w := 34.0 * ui * (0.3 + 0.7 * size)
	var h := 13.0 * ui * size
	if h < 0.5:
		return
	var pts := PackedVector2Array()
	for i in 17:
		var x := -1.0 + i / 8.0
		pts.append(Vector2(x * w, -h * (1.0 - x * x) * (1.0 + 0.12 * sin(x * 9.0))))
	draw_colored_polygon(pts, Color(0.45, 0.3, 0.18, a))
	draw_polyline(pts, Color(0.28, 0.18, 0.1, 0.9 * a), maxf(1.0, 1.5 * ui), true)
	for i in 5:
		var p := Vector2((i - 2) * w * 0.3, -h * (0.35 + 0.1 * (i % 2)))
		draw_circle(p, 1.6 * ui, Color(0.62, 0.45, 0.28, a))
