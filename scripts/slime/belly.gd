class_name SlimeBelly
extends RefCounted
## Snacks being digested (seen through the jelly) and the little bubbles that
## rise while it digests. Positions are on the rest shape (rest units, y up,
## around the centre of mass). skin_painter.gd draws them.

const DIGEST_TIME := 4.0

## Each: {"kind": Food.Kind, "t": seconds inside, "from": where it went in, "rot": angle}.
var items: Array[Dictionary] = []
## Each: {"x": -1..1 across, "y": 0 (bottom) .. 1 (top), "r": radius, "v": rising speed}.
var bubbles: Array[Dictionary] = []


func add(kind: int, from: Vector2, rot: float) -> void:
	items.append({"kind": kind, "t": 0.0, "from": from, "rot": rot})


func clear() -> void:
	items.clear()
	bubbles.clear()


func tick(delta: float) -> void:
	for b in items:
		b.t += delta
	items = items.filter(func(b: Dictionary) -> bool: return b.t < DIGEST_TIME)
	if not items.is_empty() and randf() < delta * 5.0:
		bubbles.append({"x": randf_range(-0.45, 0.45), "y": 0.12, "r": randf_range(1.2, 2.4), "v": randf_range(0.2, 0.4)})
	for bb in bubbles:
		bb.y += bb.v * delta
	bubbles = bubbles.filter(func(bb: Dictionary) -> bool: return bb.y < 0.8)
