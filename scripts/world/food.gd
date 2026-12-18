class_name Food
extends Node2D
## A snack. A new one hangs in the air where it appeared until you pick it
## up; after that it falls, bounces and rolls, and you can drag it around and
## throw it. The slime eats it when they touch.

signal released  # You let go of it.

enum Kind { APPLE, COOKIE, CANDY, BERRY, SUGAR_CUBE, KITTY_FRUIT }

const NAMES: PackedStringArray = ["Apple", "Cookie", "Candy", "Rainbow Berry", "Sugar Cube", "Kitty Fruit"]
## What each snack does to the slime's stats.
const EFFECTS := [
	{"full": 22.0, "happy": 4.0, "energy": 3.0},
	{"full": 16.0, "happy": 9.0, "energy": 2.0},
	{"full": 6.0, "happy": 12.0, "energy": 22.0},
	{"full": 8.0, "happy": 8.0, "energy": 5.0},
	{"full": 4.0, "happy": 10.0, "energy": 6.0},  # And it turns into a cube for a while.
	{"full": 10.0, "happy": 12.0, "energy": 5.0},  # And it turns into a cat for a while.
]
const BASE_RADIUS := 10.0
const GRAVITY := 1800.0
const LIFETIME := 90.0  # Seconds a dropped snack lies untouched before fading away.

var kind := Kind.APPLE
var ui := 1.0
var world := Rect2(0, 0, 1280, 720)
var vel := Vector2.ZERO
var spin := 0.0
var ang := 0.0
var held := false
var eaten := false
## Hangs where it appeared, bobbing gently, until you first pick it up.
var frozen := false

var _age := 0.0
var _rest := 0.0
var _fade := 1.0
var _grab_off := Vector2.ZERO

var radius: float:
	get:
		return BASE_RADIUS * ui


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_age += delta
	if not held and not frozen:  # One still hanging there waits for you as long as it takes.
		_rest += delta
		_move(delta)
	if _rest > LIFETIME:
		_fade -= delta * 0.6
		if _fade <= 0.0:
			eaten = true
			queue_free()
	queue_redraw()


func _move(delta: float) -> void:
	var r := radius
	vel.y += GRAVITY * delta
	position += vel * delta
	ang += spin * delta
	if position.y + r >= world.end.y:
		position.y = world.end.y - r
		if vel.y > 140.0:
			vel.y = -vel.y * 0.4
			vel.x *= 0.85
		else:
			vel.y = 0.0
			vel.x = move_toward(vel.x, 0.0, 500.0 * delta)
			spin = vel.x / r  # Roll along the floor.
	if position.x - r < world.position.x:
		position.x = world.position.x + r
		vel.x = absf(vel.x) * 0.6
	elif position.x + r > world.end.x:
		position.x = world.end.x - r
		vel.x = -absf(vel.x) * 0.6
	if position.y - r < world.position.y:
		position.y = world.position.y + r
		vel.y = absf(vel.y) * 0.5


## Whether it's on the move (falling, rolling, carried), rather than lying
## still or hanging where it appeared.
func is_moving() -> bool:
	if held:
		return true
	if frozen:
		return false
	return vel.length_squared() > 4.0 or position.y + radius < world.end.y - 0.5


func grab(at: Vector2) -> void:
	_grab_off = position - at
	held = true
	frozen = false
	vel = Vector2.ZERO
	_rest = 0.0
	_fade = 1.0


func drag_to(mouse: Vector2, mouse_vel: Vector2, delta: float) -> void:
	var r := Vector2.ONE * radius
	position = position.lerp(mouse + _grab_off, 1.0 - exp(-30.0 * delta)).clamp(world.position + r, world.end - r)
	ang = lerp_angle(ang, clampf(mouse_vel.x * 0.0012, -0.8, 0.8), 1.0 - exp(-10.0 * delta))


func release(mouse_vel: Vector2) -> void:
	held = false
	vel = mouse_vel.limit_length(2200.0)
	spin = clampf(mouse_vel.x * 0.01, -12.0, 12.0)
	_rest = 0.0
	released.emit()


func consume() -> void:
	eaten = true
	queue_free()


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if eaten:
		return
	var r := radius * (1.6 if kind == Kind.CANDY else 1.25) + 6.0 * ui
	out.append(Shapes.ellipse((position / 2.0).round() * 2.0, r, r, 0.0, 12))


func _draw() -> void:
	var pop := minf(_age * 5.0, 1.0)
	var s := 0.3 + 0.7 * pop + sin(pop * PI) * 0.3
	var bob := Vector2(0.0, sin(_age * 2.6) * 2.5 * ui) if frozen else Vector2.ZERO
	draw_food(self, kind, bob, radius * s, ang, Color(1, 1, 1, _fade))


## Draws a snack of any kind. Also used for the snacks inside the slime's
## belly and for icons in its bubbles. `mod` tints it (alpha fades it).
static func draw_food(ci: CanvasItem, k: int, c: Vector2, r: float, rot: float, mod := Color.WHITE) -> void:
	ci.draw_set_transform(c, rot, Vector2.ONE)
	match k:
		Kind.APPLE:
			_apple(ci, r, mod)
		Kind.COOKIE:
			_cookie(ci, r, mod)
		Kind.CANDY:
			_candy(ci, r, mod)
		Kind.BERRY:
			_berry(ci, r, mod)
		Kind.SUGAR_CUBE:
			_sugar_cube(ci, r, mod)
		Kind.KITTY_FRUIT:
			_kitty_fruit(ci, r, mod)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _apple(ci: CanvasItem, r: float, m: Color) -> void:
	var o := maxf(1.2, r * 0.13)
	var lobes := [Vector2(-r * 0.32, 0.0), Vector2(r * 0.32, 0.0), Vector2(0.0, r * 0.18)]
	var sizes := [r * 0.78, r * 0.78, r * 0.8]
	ci.draw_line(Vector2(0, -r * 0.5), Vector2(r * 0.14, -r * 1.08), Color(0.36, 0.22, 0.12) * m, maxf(1.6, r * 0.2), true)
	for i in 3:
		ci.draw_circle(lobes[i], sizes[i] + o, Color(0.55, 0.1, 0.17) * m)
	for i in 3:
		ci.draw_circle(lobes[i], sizes[i], Color(0.94, 0.27, 0.32) * m)
	ci.draw_circle(Vector2(r * 0.15, r * 0.3), r * 0.5, Color(0.85, 0.2, 0.28) * m)
	ci.draw_colored_polygon(Shapes.ellipse(Vector2(r * 0.45, -r * 0.92), r * 0.36, r * 0.17, -0.45, 12), Color(0.38, 0.75, 0.33) * m)
	ci.draw_colored_polygon(Shapes.ellipse(Vector2(-r * 0.42, -r * 0.18), r * 0.15, r * 0.27, 0.35, 10), Color(1, 1, 1, 0.8) * m)


static func _cookie(ci: CanvasItem, r: float, m: Color) -> void:
	var o := maxf(1.2, r * 0.13)
	ci.draw_circle(Vector2.ZERO, r + o, Color(0.5, 0.29, 0.14) * m)
	ci.draw_circle(Vector2.ZERO, r, Color(0.84, 0.58, 0.32) * m)
	ci.draw_circle(Vector2(-r * 0.12, -r * 0.12), r * 0.76, Color(0.91, 0.68, 0.42) * m)
	var chips := [Vector2(-0.42, -0.3), Vector2(0.32, -0.45), Vector2(0.08, 0.12), Vector2(-0.36, 0.42), Vector2(0.5, 0.3)]
	for p: Vector2 in chips:
		ci.draw_circle(p * r, r * 0.15, Color(0.33, 0.19, 0.11) * m)


static func _candy(ci: CanvasItem, r: float, m: Color) -> void:
	var o := maxf(1.2, r * 0.13)
	var wrap := Color(1.0, 0.78, 0.88) * m
	var dark := Color(0.72, 0.2, 0.45) * m
	for side: float in [-1.0, 1.0]:
		var tri := PackedVector2Array([Vector2(side * r * 0.55, 0), Vector2(side * r * 1.5, -r * 0.62), Vector2(side * r * 1.5, r * 0.62)])
		var big := PackedVector2Array([Vector2(side * r * 0.45, 0), Vector2(side * (r * 1.5 + o), -r * 0.62 - o * 1.4), Vector2(side * (r * 1.5 + o), r * 0.62 + o * 1.4)])
		ci.draw_colored_polygon(big, dark)
		ci.draw_colored_polygon(tri, wrap)
	ci.draw_circle(Vector2.ZERO, r * 0.8 + o, dark)
	ci.draw_circle(Vector2.ZERO, r * 0.8, Color(1.0, 0.42, 0.66) * m)
	ci.draw_arc(Vector2.ZERO, r * 0.46, -0.4, PI * 1.1, 12, Color(1, 1, 1, 0.9) * m, maxf(1.5, r * 0.2), true)
	ci.draw_circle(Vector2(-r * 0.3, -r * 0.35), r * 0.12, Color(1, 1, 1, 0.85) * m)


static func _berry(ci: CanvasItem, r: float, m: Color) -> void:
	var o := maxf(1.2, r * 0.13)
	var hue := fmod(Time.get_ticks_msec() / 2500.0, 1.0)
	ci.draw_circle(Vector2.ZERO, r + o, Color.from_hsv(hue, 0.7, 0.55) * m)
	for i in 3:
		var c := Color.from_hsv(fmod(hue + i * 0.14, 1.0), 0.55 - i * 0.1, 1.0)
		ci.draw_circle(Vector2(-r * 0.1, -r * 0.1) * i, r * (1.0 - i * 0.27), c * m)
	for p: Vector2 in [Vector2(0.4, 0.3), Vector2(-0.3, 0.5), Vector2(0.1, -0.1), Vector2(0.5, -0.35)]:
		ci.draw_circle(p * r, r * 0.07, Color(1, 1, 1, 0.7) * m)
	ci.draw_colored_polygon(Shapes.star(Vector2(0, -r * 0.95), r * 0.45, r * 0.18, 5), Color(0.35, 0.72, 0.36) * m)
	ci.draw_colored_polygon(Shapes.star(Vector2(-r * 0.4, -r * 0.35), r * 0.3, r * 0.08, 4), Color(1, 1, 1, 0.95) * m)


## A little sugar cube, seen from above a corner: three faces, sparkly grains.
static func _sugar_cube(ci: CanvasItem, r: float, m: Color) -> void:
	var o := maxf(1.2, r * 0.13)
	var w := r * 0.9  # Half the width of the outline hexagon.
	var top := Vector2(0.0, -r)
	var mid := Vector2.ZERO
	var bottom := Vector2(0.0, r)
	var tl := Vector2(-w, -r * 0.5)
	var tr := Vector2(w, -r * 0.5)
	var bl := Vector2(-w, r * 0.5)
	var br := Vector2(w, r * 0.5)
	var hexagon := PackedVector2Array([top, tr, br, bottom, bl, tl])
	var grown := PackedVector2Array()
	for p in hexagon:
		grown.append(p * (1.0 + o / r))
	ci.draw_colored_polygon(grown, Color(0.52, 0.55, 0.7) * m)
	ci.draw_colored_polygon(PackedVector2Array([top, tr, mid, tl]), Color(1.0, 1.0, 1.0) * m)
	ci.draw_colored_polygon(PackedVector2Array([tl, mid, bottom, bl]), Color(0.88, 0.9, 0.97) * m)
	ci.draw_colored_polygon(PackedVector2Array([mid, tr, br, bottom]), Color(0.77, 0.8, 0.92) * m)
	for g: Vector2 in [Vector2(-0.3, -0.55), Vector2(0.25, -0.62), Vector2(-0.55, 0.15), Vector2(-0.3, 0.55), Vector2(0.45, 0.1), Vector2(0.3, 0.5)]:
		ci.draw_rect(Rect2(g * r - Vector2.ONE * r * 0.06, Vector2.ONE * r * 0.12), Color(0.68, 0.72, 0.86) * m)
	ci.draw_colored_polygon(Shapes.star(Vector2(r * 0.55, -r * 0.8), r * 0.32, r * 0.08, 4), Color(1, 1, 1, 0.95) * m)


## A round orange fruit shaped like a cat's head: pointed ears, pink
## inside, tabby stripes on top, a leaf on its stem, a little pink nose and
## whisker dots.
static func _kitty_fruit(ci: CanvasItem, r: float, m: Color) -> void:
	var o := maxf(1.2, r * 0.13)
	var dark := Color(0.6, 0.28, 0.1) * m
	var peel := Color(1.0, 0.64, 0.3) * m
	for side: float in [-1.0, 1.0]:
		var ear := PackedVector2Array([Vector2(side * 0.12, -0.8) * r, Vector2(side * 0.78, -1.34) * r, Vector2(side * 0.96, -0.3) * r])
		var mid := (ear[0] + ear[1] + ear[2]) / 3.0
		var grown := PackedVector2Array()
		var inner := PackedVector2Array()
		for p in ear:
			grown.append(mid + (p - mid) * (1.0 + 2.4 * o / r))
			inner.append(mid + (p - mid) * 0.5 + Vector2(side * 0.04, -0.06) * r)
		ci.draw_colored_polygon(grown, dark)
		ci.draw_colored_polygon(ear, peel)
		ci.draw_colored_polygon(inner, Color(1.0, 0.62, 0.72) * m)
	ci.draw_line(Vector2(0.0, -r * 0.8), Vector2(r * 0.1, -r * 1.22), Color(0.36, 0.22, 0.12) * m, maxf(1.4, r * 0.16), true)
	ci.draw_colored_polygon(Shapes.ellipse(Vector2(r * 0.36, -r * 1.22), r * 0.3, r * 0.14, -0.3, 12), Color(0.38, 0.75, 0.33) * m)
	ci.draw_circle(Vector2.ZERO, r + o, dark)
	ci.draw_circle(Vector2.ZERO, r, peel)
	ci.draw_circle(Vector2(-r * 0.1, -r * 0.12), r * 0.74, Color(1.0, 0.72, 0.4) * m)
	var stripe := Color(0.88, 0.44, 0.16) * m
	for x: float in [-0.3, 0.0, 0.3]:
		ci.draw_line(Vector2(x, -0.94) * r, Vector2(x * 0.75, -0.6) * r, stripe, maxf(1.2, r * 0.13), true)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-0.14, 0.12) * r, Vector2(0.14, 0.12) * r, Vector2(0.0, 0.3) * r]), Color(1.0, 0.45, 0.6) * m)
	for side: float in [-1.0, 1.0]:
		for y: float in [0.14, 0.34]:
			ci.draw_circle(Vector2(side * 0.48, y) * r, maxf(0.5, r * 0.06), Color(0.72, 0.34, 0.14) * m)
	ci.draw_colored_polygon(Shapes.ellipse(Vector2(-r * 0.48, -r * 0.3), r * 0.13, r * 0.24, 0.4, 10), Color(1, 1, 1, 0.75) * m)
