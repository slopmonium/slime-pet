class_name Catch
extends Toy
## Something the slime fished out of its pond (fishing.gd in activities/): a
## fish (a minnow, a goldfish, a trout, or now and then a golden one), an old
## boot or a tin can. It flies out of the water, lands with a flop and lies
## there (a fish flips about). The slime holds a fish up to show you
## (`carrier`), then throws it back. Pick one up and throw it into the pond
## yourself: splash, and it's gone.

enum What { MINNOW, GOLDFISH, TROUT, GOLDEN, BOOT, CAN }

const GRAVITY := 1700.0
const NAMES := ["minnow", "goldfish", "trout", "golden fish", "old boot", "tin can"]
const COLORS := [Color(0.6, 0.68, 0.75), Color(1.0, 0.55, 0.2), Color(0.55, 0.7, 0.5), Color(1.0, 0.82, 0.25), Color(0.48, 0.32, 0.2), Color(0.7, 0.72, 0.76)]
## Lengths in centimetres (fish only): [shortest, longest].
const LENGTHS := [[5, 10], [9, 22], [20, 48], [25, 55], [0, 0], [0, 0]]

var what := What.MINNOW
var cm := 0  # How long a fish is.
var vel := Vector2.ZERO
## While the slime holds it up: returns where its middle goes.
var carrier := Callable()
## Thrown back: it goes into the pond when it comes down on the water.
var going_home := false

var _ang := 0.0
var _spin := 0.0
var _rest := false
var _flop := 0.0  # Seconds of flopping about left (a fish on the floor).
var _flop_t := 0.0
var _gone_in := false


func _init() -> void:
	kind = "catch"
	game = "fishing"
	lifetime = 20.0


## A random catch: mostly fish, sometimes junk; `luck` (0-1, from practice)
## brings bigger fish.
static func random_what(luck: float) -> What:
	var r := randf()
	if r < 0.12:
		return What.BOOT
	if r < 0.22:
		return What.CAN
	if r < 0.22 + lerpf(0.03, 0.08, luck):
		return What.GOLDEN
	var f := randf()
	if f < lerpf(0.4, 0.2, luck):
		return What.MINNOW
	if f < lerpf(0.75, 0.55, luck):
		return What.GOLDFISH
	return What.TROUT


func is_fish() -> bool:
	return what <= What.GOLDEN


## Sets what it is, and a fish's length.
func set_what(w: What, luck: float) -> void:
	what = w
	if is_fish():
		var l: Array = LENGTHS[w]
		cm = int(round(lerpf(l[0], l[1], pow(randf(), lerpf(1.6, 0.8, luck)))))


## How big it's drawn (pixels at ui 1): a fish grows with its length.
func size() -> float:
	if what == What.BOOT:
		return 22.0
	if what == What.CAN:
		return 16.0
	return clampf(12.0 + cm * 0.55, 14.0, 40.0)


func reach() -> float:
	return size() * 0.6 * ui


func tick(delta: float) -> void:
	if held:
		return
	if carrier.is_valid():
		position = position.lerp(carrier.call(), 1.0 - exp(-20.0 * delta))
		vel = Vector2.ZERO
		_ang = lerp_angle(_ang, sin(_age * 9.0) * 0.25 if is_fish() else 0.0, 1.0 - exp(-10.0 * delta))
		touched()
		return
	if _gone_in:
		return
	var floor_y := world.end.y - size() * 0.25 * ui
	if going_home and vel.y > 0.0:
		var pond := _pond()
		if pond != null and pond.is_over(position.x) and position.y >= pond.water().y - 4.0 * ui:
			# Splash: back in the pond.
			_gone_in = true
			pond.splash_at(position, 1.3)
			happened.emit(&"splash", position, 4.0)
			queue_free()
			return
	if _rest:
		if _flop > 0.0:
			_flop -= delta
			_flop_t -= delta
			if _flop_t <= 0.0:
				_flop_t = randf_range(0.25, 0.7)
				vel = Vector2(randf_range(-60.0, 60.0), -randf_range(120.0, 220.0)) * ui
				_spin = randf_range(-9.0, 9.0)
				_rest = false
		return
	vel.y += GRAVITY * delta
	position += vel * delta
	_ang += _spin * delta
	if position.y >= floor_y:
		position.y = floor_y
		if vel.y > 260.0:
			vel = Vector2(vel.x * 0.5, -vel.y * 0.3)
			_spin *= 0.5
		else:
			vel = Vector2.ZERO
			_rest = true
			_spin = 0.0
			_ang = 0.0
			if is_fish() and _flop <= 0.0 and _age < 6.0:
				_flop = 3.0
	var r := reach()
	position.x = clampf(position.x, world.position.x + r, world.end.x - r)


## Throws it, spinning.
func toss(v: Vector2) -> void:
	vel = v
	_spin = randf_range(-6.0, 6.0)
	_rest = false
	carrier = Callable()


## Throws it back into `pond`: an arc that comes down on the water.
func throw_home(pond: Pond) -> void:
	var to := pond.water() + Vector2(randf_range(-0.3, 0.3) * pond.half_width(), 0.0)
	var time := 0.7
	toss(Vector2((to.x - position.x) / time, (to.y - position.y - 0.5 * GRAVITY * time * time) / time))
	going_home = true


func _pond() -> Pond:
	var box := get_parent() as Toybox
	return box.first("fishing") as Pond if box != null else null


func is_busy() -> bool:
	return not _rest or held or carrier.is_valid() or _flop > 0.0


func grab(at: Vector2) -> void:
	carrier = Callable()
	vel = Vector2.ZERO
	_rest = false
	super(at)


func release(mouse_vel: Vector2) -> void:
	vel = mouse_vel.limit_length(2200.0)
	_spin = randf_range(-6.0, 6.0)
	_rest = false
	going_home = true  # If it comes down on the pond, in it goes.
	super(mouse_vel)


func _draw() -> void:
	var a := alpha()
	var pop := minf(_age * 6.0, 1.0)
	var k := ui * (0.4 + 0.6 * pop)
	var s := size() * k
	var ink := Color(0.25, 0.2, 0.3, 0.9 * a)
	var col: Color = COLORS[what]
	draw_set_transform(Vector2.ZERO, _ang, Vector2.ONE)
	match what:
		What.BOOT:
			var boot := PackedVector2Array([Vector2(-0.35, -0.6), Vector2(0.05, -0.6), Vector2(0.08, 0.05), Vector2(0.55, 0.15), Vector2(0.6, 0.45), Vector2(-0.4, 0.45)])
			for i in boot.size():
				boot[i] *= s
			draw_colored_polygon(_grown(boot, 1.5 * k), ink)
			draw_colored_polygon(boot, Color(col, a))
			draw_line(Vector2(-0.42, 0.38) * s, Vector2(0.58, 0.38) * s, Color(0.2, 0.15, 0.1, a), 3.0 * k)
			for i in 3:
				draw_line(Vector2(-0.3, -0.45 + i * 0.15) * s, Vector2(0.0, -0.45 + i * 0.15) * s, Color(0.85, 0.8, 0.7, a), 1.2 * k)
		What.CAN:
			var r := Rect2(Vector2(-0.35, -0.5) * s, Vector2(0.7, 1.0) * s)
			draw_rect(r.grow(1.5 * k), ink)
			draw_rect(r, Color(col, a))
			draw_rect(Rect2(r.position + Vector2(0.0, r.size.y * 0.3), Vector2(r.size.x, r.size.y * 0.4)), Color(0.9, 0.3, 0.3, a))
			draw_line(r.position + Vector2(r.size.x * 0.25, 2.0 * k), r.position + Vector2(r.size.x * 0.25, r.size.y - 2.0 * k), Color(1, 1, 1, 0.4 * a), 1.5 * k)
		_:
			# A fish, facing right: body, tail, fin, eye.
			var body := Shapes.ellipse(Vector2(0.05, 0.0) * s, s * 0.45, s * 0.22, 0.0, 18)
			var tail := PackedVector2Array([Vector2(-0.35, 0.0) * s, Vector2(-0.62, -0.22) * s, Vector2(-0.55, 0.0) * s, Vector2(-0.62, 0.22) * s])
			draw_colored_polygon(_grown(tail, 1.4 * k), ink)
			draw_colored_polygon(Shapes.ellipse(Vector2(0.05, 0.0) * s, s * 0.45 + 1.4 * k, s * 0.22 + 1.4 * k, 0.0, 18), ink)
			draw_colored_polygon(tail, Color(col.darkened(0.15), a))
			draw_colored_polygon(body, Color(col, a))
			draw_colored_polygon(Shapes.ellipse(Vector2(0.05, 0.08) * s, s * 0.36, s * 0.1, 0.0, 14), Color(col.lightened(0.35), a))
			if what == What.TROUT:
				for i in 4:
					draw_circle(Vector2(-0.15 + i * 0.12, -0.06 + 0.03 * (i % 2)) * s, 0.025 * s + 0.5 * k, Color(0.35, 0.3, 0.3, a))
			if what == What.GOLDEN:
				draw_circle(Vector2(0.1, -0.08) * s, 0.05 * s, Color(1, 1, 1, 0.7 * a))
			draw_colored_polygon(PackedVector2Array([Vector2(-0.05, -0.18) * s, Vector2(0.15, -0.3) * s, Vector2(0.2, -0.17) * s]), Color(col.darkened(0.2), a))
			draw_circle(Vector2(0.32, -0.04) * s, 0.06 * s + 0.6 * k, Color(1, 1, 1, a))
			draw_circle(Vector2(0.33, -0.04) * s, 0.035 * s + 0.4 * k, ink)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A polygon pushed out from its middle by `d` pixels.
static func _grown(poly: PackedVector2Array, d: float) -> PackedVector2Array:
	var c := Vector2.ZERO
	for p in poly:
		c += p
	c /= poly.size()
	var out := PackedVector2Array()
	for p in poly:
		out.append(p + (p - c).normalized() * d)
	return out
