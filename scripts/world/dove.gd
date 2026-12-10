class_name Dove
extends Toy
## A white dove from the magic hat. It bursts out, flaps, and flies away up
## and off the screen.

const WING: Array[Vector2] = [Vector2(2.0, 0.0), Vector2(-4.0, -3.0), Vector2(-12.0, -3.5), Vector2(-10.0, -0.5), Vector2(-5.0, 2.0)]

var vel := Vector2.ZERO
var facing := 1.0  # Which way it flies: 1 right, -1 left.

var _flap := 0.0


func _init() -> void:
	kind = "dove"
	game = "magic"
	grabbable = false
	lifetime = 12.0


func reach() -> float:
	return 14.0 * ui


func tick(delta: float) -> void:
	_flap += delta * TAU * 4.5
	var cruise := Vector2(facing * 190.0, -130.0) * ui
	vel = vel.lerp(cruise, 1.0 - exp(-1.4 * delta))
	position += (vel + Vector2(0.0, -sin(_flap) * 60.0 * ui)) * delta
	if not world.grow(40.0 * ui).has_point(position):
		queue_free()  # Flown away.


func _draw() -> void:
	var a := alpha()
	var k := ui
	draw_set_transform(Vector2.ZERO, clampf(vel.y / 600.0, -0.5, 0.5) * facing, Vector2(facing, 1.0))
	var ink := Color(0.42, 0.45, 0.55, a)
	var white := Color(1, 1, 1, a)
	var shade := Color(0.86, 0.89, 0.96, a)
	# Tail fan, body, head.
	var tail := PackedVector2Array([Vector2(-8.0, 0.0) * k, Vector2(-17.0, -3.5) * k, Vector2(-17.0, 4.0) * k])
	draw_colored_polygon(tail, ink)
	draw_colored_polygon(PackedVector2Array([Vector2(-8.0, 0.5) * k, Vector2(-15.5, -2.2) * k, Vector2(-15.5, 3.0) * k]), shade)
	draw_colored_polygon(Shapes.ellipse(Vector2.ZERO, 10.5 * k, 6.5 * k, 0.0, 16), ink)
	draw_colored_polygon(Shapes.ellipse(Vector2.ZERO, 9.3 * k, 5.4 * k, 0.0, 16), white)
	draw_circle(Vector2(8.5, -4.5) * k, 5.0 * k, ink)
	draw_circle(Vector2(8.5, -4.5) * k, 4.0 * k, white)
	draw_colored_polygon(PackedVector2Array([Vector2(12.0, -5.5) * k, Vector2(16.0, -4.0) * k, Vector2(12.0, -3.0) * k]), Color(1.0, 0.72, 0.3, a))
	draw_circle(Vector2(9.8, -5.6) * k, 1.0 * k, Color(0.1, 0.08, 0.14, a))
	# The wing, beating: one feathery shape swung about the shoulder (a
	# rigid turn never folds the outline over itself).
	var turn := -0.2 + sin(_flap) * 0.95
	var shoulder := Vector2(2.0, -2.0)
	var wing := PackedVector2Array()
	for p: Vector2 in WING:
		wing.append((shoulder + p.rotated(turn)) * k)
	draw_colored_polygon(wing, shade)
	draw_polyline(wing + PackedVector2Array([wing[0]]), ink, maxf(1.0, 1.1 * k), true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
