class_name Treasure
extends Toy
## A coin or a gem the slime dug up. It's flung out of the ground, bounces
## and settles, twinkling now and then. Click it to collect it: it's added
## to your total on the slime's stats card (Toy.happened "treasure").

enum Kind { COIN, RUBY, SAPPHIRE, EMERALD, DIAMOND }

const VALUES := [1, 5, 5, 5, 10]
const GEM_COLORS := [Color(1.0, 0.8, 0.25), Color(0.95, 0.22, 0.35), Color(0.25, 0.5, 1.0), Color(0.2, 0.78, 0.45), Color(0.82, 0.95, 1.0)]
const GRAVITY := 1700.0
const BOUNCE := 0.45
const RADIUS := 9.0

var type := Kind.COIN
var vel := Vector2.ZERO

var _turn := 0.0  # A coin spins as it flies.
var _rest := false
var _twinkle := 0.0  # Counts down while it twinkles.
var _twinkle_t := 0.0  # Seconds to the next twinkle.
var _collected := -1.0  # Seconds since it was collected (< 0: it wasn't).
var _start := Vector2.ZERO


func _init() -> void:
	kind = "treasure"
	grabbable = false
	lifetime = 45.0
	_twinkle_t = randf_range(0.5, 3.0)
	_turn = randf() * TAU


## A random find: mostly coins, sometimes a gem, rarely a diamond.
static func random_kind() -> Kind:
	var r := randf()
	if r < 0.68:
		return Kind.COIN
	if r < 0.95:
		return [Kind.RUBY, Kind.SAPPHIRE, Kind.EMERALD].pick_random()
	return Kind.DIAMOND


func tick(delta: float) -> void:
	if _collected >= 0.0:
		# Up it goes, into your pocket.
		_collected += delta
		position = _start + Vector2(0.0, -70.0 * ui * ease(minf(_collected / 0.45, 1.0), 0.4))
		if _collected > 0.45:
			queue_free()
		return
	_twinkle = maxf(0.0, _twinkle - delta)
	_twinkle_t -= delta
	if _twinkle_t <= 0.0:
		_twinkle = 0.5
		_twinkle_t = randf_range(1.5, 4.0)
	if _rest:
		_turn = lerp_angle(_turn, 0.0, 1.0 - exp(-8.0 * delta))
		return
	var r := RADIUS * ui
	vel.y += GRAVITY * delta
	position += vel * delta
	_turn += vel.length() * 0.03 * delta * TAU
	if position.y + r >= world.end.y:
		position.y = world.end.y - r
		if vel.y > 140.0 * ui:
			vel.y = -vel.y * BOUNCE
			vel.x *= 0.7
		else:
			vel = Vector2.ZERO
			_rest = true
	if position.x - r < world.position.x:
		position.x = world.position.x + r
		vel.x = absf(vel.x) * BOUNCE
	elif position.x + r > world.end.x:
		position.x = world.end.x - r
		vel.x = -absf(vel.x) * BOUNCE


func is_busy() -> bool:
	return not _rest or _collected >= 0.0


func reach() -> float:
	return RADIUS * ui


func shifted(_offset: Vector2) -> void:
	_start = position


func click(_at: Vector2) -> void:
	if _collected >= 0.0:
		return
	_collected = 0.0
	_start = position
	gone = true  # No more clicks.
	happened.emit(&"treasure", position, VALUES[type])


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if _collected < 0.0:
		super(out)


func _draw() -> void:
	var a := alpha()
	if _collected >= 0.0:
		a *= 1.0 - _collected / 0.45
	var pop := minf(_age * 6.0, 1.0)
	var r := RADIUS * ui * (0.3 + 0.7 * pop + sin(pop * PI) * 0.25)
	if _collected >= 0.0:
		r *= 1.0 + _collected
	if type == Kind.COIN:
		draw_coin(self, Vector2.ZERO, r, _turn, a)
	else:
		_draw_gem(r * 1.1, GEM_COLORS[type], a)
	if _twinkle > 0.0 and _collected < 0.0:
		var k := sin(_twinkle / 0.5 * PI)
		var at := Vector2(r * 0.45, -r * 0.5)
		draw_colored_polygon(Shapes.star(at, r * 0.75 * k + 0.5, r * 0.12 * k + 0.2, 4, 0.0), Color(1, 1, 1, 0.95 * a))


## A gold coin of radius `r` at `at`, turned `turn` radians about its
## upright axis (it's edge-on at PI/2).
static func draw_coin(ci: CanvasItem, at: Vector2, r: float, turn: float, a: float) -> void:
	var sx := maxf(absf(cos(turn)), 0.12)
	var edge := Color(0.55, 0.36, 0.08, 0.9 * a)
	ci.draw_set_transform(at, 0.0, Vector2(sx, 1.0))
	ci.draw_circle(Vector2.ZERO, r + maxf(1.0, r * 0.12), edge)
	ci.draw_circle(Vector2.ZERO, r, Color(1.0, 0.78, 0.22, a))
	ci.draw_circle(Vector2.ZERO, r * 0.74, Color(0.93, 0.64, 0.12, a))
	ci.draw_colored_polygon(Shapes.star(Vector2.ZERO, r * 0.5, r * 0.22, 5, -PI * 0.5), Color(1.0, 0.86, 0.38, a))
	ci.draw_circle(Vector2(-r * 0.4, -r * 0.42), r * 0.17, Color(1, 1, 1, 0.75 * a))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A cut gem: a flat top, slanted crown and a pointed bottom, with facets.
func _draw_gem(r: float, c: Color, a: float) -> void:
	var top := -r * 0.55
	var girdle := -r * 0.1
	var pts := PackedVector2Array([
		Vector2(-r * 0.45, top), Vector2(r * 0.45, top), Vector2(r, girdle), Vector2(0.0, r * 0.95), Vector2(-r, girdle)])
	var outline := pts.duplicate()
	for i in outline.size():
		outline[i] = outline[i] * (1.0 + 2.0 / maxf(r, 1.0))
	draw_colored_polygon(outline, Color(c.darkened(0.6), 0.9 * a))
	draw_colored_polygon(pts, Color(c, a))
	# Facets: a light crown, darker sides below.
	draw_colored_polygon(PackedVector2Array([pts[0], pts[1], Vector2(r * 0.55, girdle), Vector2(-r * 0.55, girdle)]), Color(c.lightened(0.35), a))
	draw_colored_polygon(PackedVector2Array([Vector2(-r, girdle), Vector2(-r * 0.3, girdle), pts[3]]), Color(c.darkened(0.2), a))
	draw_colored_polygon(PackedVector2Array([Vector2(r, girdle), Vector2(r * 0.3, girdle), pts[3]]), Color(c.darkened(0.35), a))
	draw_line(Vector2(-r * 0.25, top + r * 0.12), Vector2(-r * 0.05, top + r * 0.12), Color(1, 1, 1, 0.85 * a), maxf(1.0, r * 0.12), true)
