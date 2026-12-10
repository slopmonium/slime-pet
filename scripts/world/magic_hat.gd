class_name MagicHat
extends Toy
## A magician's top hat, upside down on the floor, and the slime's wand. The
## magic show (magic.gd) pulls tricks out of it: a dove, a bunny, a bunch of
## flowers (or, now and then, just a puff of smoke). Click the hat to ask for
## another trick (Toy.happened "encore").

const W := 46.0  # Brim width, pixels at ui 1.
const H := 32.0  # Crown height.
const GRAVITY := 1500.0
const WAND := 34.0  # Wand length.

var vel := Vector2.ZERO
## While the slime holds its wand: returns [Vector2 base, Vector2 tip].
var wand := Callable()
## Twinkles around the wand's tip (0-1).
var glow := 0.0
## You asked for another trick.
var encore := false

var _landed := false
var _ang := 0.0
var _spin := 0.0
var _jig := 0.0  # Wobble after a trick or a click (springs back to 0).
var _jig_v := 0.0


func _init() -> void:
	kind = "magic"
	grabbable = false
	lifetime = 40.0
	play_limit = 120.0


## Popped out of the slime: flies at `v`, turning over, and lands upside down.
func toss(v: Vector2) -> void:
	vel = v
	_spin = signf(v.x) * TAU * 1.5
	_landed = false


func has_landed() -> bool:
	return _landed


## The hat's opening, where tricks come out.
func mouth() -> Vector2:
	return position + Vector2(0.0, -H * 0.5 * ui)


## Something came out of it (`ok`), or only smoke.
func poof(ok: bool) -> void:
	_jig_v += 9.0
	happened.emit(&"poof", mouth(), 0.0 if ok else 1.0)
	touched()


func click(_at: Vector2) -> void:
	encore = true
	_jig_v += 6.0
	happened.emit(&"encore", mouth(), 0.0)


func reach() -> float:
	return W * 0.5 * ui


func hit(p: Vector2, slop: float) -> bool:
	var d := (p - position).abs()
	return d.x < W * 0.5 * ui + slop and d.y < H * 0.5 * ui + 6.0 * ui + slop


func is_busy() -> bool:
	return not _landed or wand.is_valid() or absf(_jig) > 0.01 or absf(_jig_v) > 0.05


func tick(delta: float) -> void:
	_jig_v += (-220.0 * _jig - 8.0 * _jig_v) * delta
	_jig += _jig_v * delta
	glow = move_toward(glow, 1.0 if wand.is_valid() else 0.0, delta * 3.0)
	if _landed:
		return
	vel.y += GRAVITY * delta
	position += vel * delta
	_ang += _spin * delta
	var half := H * 0.5 * ui
	position.x = clampf(position.x, world.position.x + reach(), world.end.x - reach())
	if position.y + half >= world.end.y and vel.y > 0.0:
		position.y = world.end.y - half
		_landed = true
		_ang = 0.0
		_jig_v += 7.0


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if _fade <= 0.0:
		return
	var box := Rect2(position - Vector2(W * 0.5 + 6.0, H * 0.5 + 12.0) * ui, Vector2(W + 12.0, H + 18.0) * ui)
	if not _landed:
		box = Rect2(position - Vector2.ONE * W * 0.6 * ui, Vector2.ONE * W * 1.2 * ui)
	if wand.is_valid():
		var w: Array = wand.call()
		box = box.expand(w[0]).expand(w[1])
		box = box.merge(Rect2(w[1] - Vector2.ONE * 12.0 * ui, Vector2.ONE * 24.0 * ui))
	out.append(Shapes.rect(Shapes.snap_rect(box.grow(4.0 * ui), 4.0)))


func _draw() -> void:
	var a := alpha()
	var k := ui
	var sq := 1.0 + _jig * 0.04
	draw_set_transform(Vector2(0.0, H * 0.5 * k), _ang, Vector2(1.0 / sq, sq))
	# Drawn from the bottom of the crown (on the floor), upward.
	var ink := Color(0.1, 0.08, 0.14, a)
	var felt := Color(0.2, 0.17, 0.28, a)
	var sheen := Color(0.36, 0.32, 0.46, a)
	var bottom := 15.0 * k  # Half-width at the floor (the crown's top, upside down)...
	var top := 13.5 * k  # ...and up at the brim.
	var hh := H * k
	var crown := PackedVector2Array([Vector2(-bottom, 0.0), Vector2(bottom, 0.0), Vector2(top, -hh), Vector2(-top, -hh)])
	var outline := PackedVector2Array([Vector2(-bottom - 1.5 * k, 1.5 * k), Vector2(bottom + 1.5 * k, 1.5 * k), Vector2(top + 1.5 * k, -hh), Vector2(-top - 1.5 * k, -hh)])
	draw_colored_polygon(outline, ink)
	draw_colored_polygon(crown, felt)
	draw_colored_polygon(Shapes.ellipse(Vector2(0.0, 0.0), bottom, 3.0 * k, 0.0, 14), felt)
	draw_line(Vector2(-bottom * 0.55, -2.0 * k), Vector2(-top * 0.55, -hh + 9.0 * k), sheen, 3.0 * k)
	# The band, just below the brim.
	var band := PackedVector2Array([Vector2(-top - 0.3 * k, -hh + 4.0 * k), Vector2(top + 0.3 * k, -hh + 4.0 * k), Vector2(top + 0.2 * k, -hh + 9.0 * k), Vector2(-top - 0.2 * k, -hh + 9.0 * k)])
	draw_colored_polygon(band, Color(0.86, 0.2, 0.3, a))
	# The brim, and the opening seen from a little above.
	var bw := W * 0.5 * k
	draw_colored_polygon(Shapes.ellipse(Vector2(0.0, -hh), bw + 1.5 * k, 6.0 * k, 0.0, 22), ink)
	draw_colored_polygon(Shapes.ellipse(Vector2(0.0, -hh), bw, 4.8 * k, 0.0, 22), felt)
	draw_colored_polygon(Shapes.ellipse(Vector2(0.0, -hh - 0.5 * k), top, 3.2 * k, 0.0, 18), Color(0.03, 0.02, 0.05, a))
	draw_arc(Vector2(0.0, -hh), bw - 1.0 * k, 0.15, PI - 0.15, 12, Color(sheen, 0.6 * a), 1.2 * k)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if wand.is_valid():
		_draw_wand(wand.call(), a)


func _draw_wand(w: Array, a: float) -> void:
	var base: Vector2 = w[0] - position
	var tip: Vector2 = w[1] - position
	var k := ui
	var white_from := base.lerp(tip, 0.75)
	draw_line(base, tip, Color(0.1, 0.08, 0.14, a), 4.2 * k, true)
	draw_line(base, white_from, Color(0.18, 0.15, 0.24, a), 2.6 * k, true)
	draw_line(white_from, tip, Color(1, 1, 1, a), 2.6 * k, true)
	if glow > 0.0:
		for i in 4:
			var ph := _age * 3.0 + i * 1.6
			var p := tip + Vector2.from_angle(ph * 1.3 + i) * (5.0 + 4.0 * sin(ph)) * k
			var size := (2.0 + 2.0 * absf(sin(ph * 2.0))) * k * glow
			draw_colored_polygon(Shapes.star(p, size, size * 0.3, 4, ph), Color(1.0, 0.95, 0.6, a * glow))
