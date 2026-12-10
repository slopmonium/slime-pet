class_name Bouquet
extends Toy
## A bunch of flowers from the magic hat. It lands on the floor; pick it up
## and drop it (or throw it) on the slime to give it to it (Toy.happened
## "gift"), and it's delighted.

const GRAVITY := 1500.0
const PETALS := [Color(1.0, 0.45, 0.55), Color(1.0, 0.8, 0.3), Color(0.6, 0.5, 1.0), Color(1.0, 0.62, 0.3), Color(1.0, 1.0, 1.0)]

var vel := Vector2.ZERO

var _ang := 0.0
var _spin := 0.0
var _rest := false
var _given := false
var _heads: Array[Color] = []


func _init() -> void:
	kind = "flowers"
	game = "magic"
	lifetime = 45.0
	play_limit = 120.0
	for i in 5:
		_heads.append(PETALS.pick_random())
	_spin = randf_range(-5.0, 5.0)


func reach() -> float:
	return 15.0 * ui


func is_busy() -> bool:
	return not _rest or held


func tick(delta: float) -> void:
	if held or _given:
		return
	if _rest:
		return
	vel.y += GRAVITY * delta
	position += vel * delta
	_ang += _spin * delta
	if vel.length() > 120.0 * ui and _touches_slime():
		_give()
		return
	var r := 10.0 * ui
	if position.y + r >= world.end.y:
		position.y = world.end.y - r
		vel = Vector2(vel.x * 0.4, 0.0)
		_spin = 0.0
		# Lies down on its side.
		_ang = lerp_angle(_ang, 1.35 * (1.0 if fmod(_ang + TAU * 8.0, TAU) < PI else -1.0), 0.5)
		if absf(vel.x) < 10.0 * ui:
			_rest = true
	position.x = clampf(position.x, world.position.x + r, world.end.x - r)


func _touches_slime() -> bool:
	var moved := [position]
	return push_out_of(slime_body()[0], position, reach(), moved) != Vector2.ZERO


func _give() -> void:
	_given = true
	happened.emit(&"gift", position, 0.0)
	queue_free()


func grab(at: Vector2) -> void:
	_rest = false
	vel = Vector2.ZERO
	super(at)


func drag_to(mouse: Vector2, mouse_vel: Vector2, delta: float) -> void:
	super(mouse, mouse_vel, delta)
	_ang = lerp_angle(_ang, clampf(mouse_vel.x * 0.0015, -0.6, 0.6), 1.0 - exp(-8.0 * delta))


func release(mouse_vel: Vector2) -> void:
	super(mouse_vel)
	if _touches_slime():
		_give()  # Here, for you!
		return
	vel = mouse_vel.limit_length(2000.0)
	_spin = clampf(mouse_vel.x * 0.01, -8.0, 8.0)
	_rest = false


func _draw() -> void:
	var a := alpha()
	var k := ui
	draw_set_transform(Vector2.ZERO, _ang, Vector2.ONE)
	var stem := Color(0.3, 0.62, 0.3, a)
	var tips := [Vector2(-9, -14), Vector2(-3, -18), Vector2(4, -17), Vector2(9, -12), Vector2(1, -11)]
	for i in tips.size():
		draw_line(Vector2(0, 6) * k, tips[i] * k, stem, 1.6 * k, true)
	draw_colored_polygon(Shapes.ellipse(Vector2(-6, -6) * k, 4.0 * k, 1.8 * k, -0.7, 8), stem)
	draw_colored_polygon(Shapes.ellipse(Vector2(6, -5) * k, 4.0 * k, 1.8 * k, 0.7, 8), stem)
	for i in tips.size():
		var c: Vector2 = tips[i] * k
		var col := _heads[i]
		col.a = a
		var edge := col.darkened(0.35)
		edge.a = a
		for j in 5:
			var p := c + Vector2.from_angle(j * TAU / 5.0 + i) * 2.8 * k
			draw_circle(p, 2.5 * k, edge)
		for j in 5:
			var p := c + Vector2.from_angle(j * TAU / 5.0 + i) * 2.8 * k
			draw_circle(p, 1.9 * k, col)
		draw_circle(c, 1.6 * k, Color(1.0, 0.85, 0.3, a))
	# The paper cone round the stems.
	var wrap := PackedVector2Array([Vector2(-8, -4) * k, Vector2(8, -4) * k, Vector2(1.5, 14) * k, Vector2(-1.5, 14) * k])
	draw_colored_polygon(wrap, Color(0.75, 0.42, 0.62, a))
	var inner := PackedVector2Array([Vector2(-6.6, -3) * k, Vector2(6.6, -3) * k, Vector2(1, 12.6) * k, Vector2(-1, 12.6) * k])
	draw_colored_polygon(inner, Color(1.0, 0.78, 0.88, a))
	draw_line(Vector2(-4, 4) * k, Vector2(4, 4) * k, Color(0.9, 0.3, 0.45, a), 2.0 * k)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
