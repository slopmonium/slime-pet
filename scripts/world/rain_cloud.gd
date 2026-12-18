class_name RainCloud
extends Toy
## A little rain cloud. It floats where you leave it, drifting gently, and
## rains: the drops splash on the floor and gather into puddles, which dry
## up once the rain stops. Moving it brings on more rain.
##
## Rain falling on the slime gives it a shower (Toy.happened "rain"), and
## the slime landing in a puddle splashes it about (landed_on()). The drops
## stop on any toy that catches rain, which gets wet (Toy.rained_on(): a
## paper plane goes soggy and sinks), and rain reaching the floor washes
## away chalk (Toy.rain_on_floor()). Toys landing in puddles splash too.
## Slimelings sit under it catching drops (their game, KidPlay).

const RAIN_TIME := 22.0  # Seconds of rain.
const MORE_RAIN := 8.0  # At least this much more after you move it.
const DROP_RATE := 40.0  # Drops a second.
const DROP_SPEED := 540.0
const MAX_PUDDLES := 4
const DRY_TIME := 14.0  # Seconds for a full puddle to dry up.
const WATER := Color(0.45, 0.65, 0.98)

var vel := Vector2.ZERO

var _rain_left := RAIN_TIME
var _drops := PackedVector2Array()
var _splashes: Array[Dictionary] = []  # {p, v, life}: droplets thrown up.
var _puddles: Array[Dictionary] = []  # {x, size 0-1, fed: seconds since rain fell on it}
var _drop_acc := 0.0
var _rain_sent := 0.0  # Seconds since it last told the slime it's raining on it.
var _seed := randf() * TAU
var _puddle_layer := Node2D.new()


func _init() -> void:
	kind = "cloud"
	lifetime = RAIN_TIME + 12.0
	play_limit = 120.0
	# Puddles lie on the floor behind the slime (it stands in them), so they
	# have a layer of their own, drawn in window pixels.
	_puddle_layer.top_level = true
	_puddle_layer.z_index = -1
	_puddle_layer.draw.connect(_draw_puddles)
	add_child(_puddle_layer)


func is_raining() -> bool:
	return _rain_left > 0.0


## Where the puddles are (x on the floor), the biggest first.
func puddles() -> Array[float]:
	var out: Array[float] = []
	var sorted := _puddles.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.size > b.size)
	for p in sorted:
		if p.size > 0.15:
			out.append(p.x)
	return out


func tick(delta: float) -> void:
	if not held:
		# Floats: eases to a stop and bobs, with a lazy drift.
		vel = vel * exp(-2.2 * delta)
		vel.x += sin(_age * 0.37 + _seed) * 6.0 * ui * delta
		position += vel * delta
	var lo := world.position + Vector2(60.0, 50.0) * ui
	var hi := world.end - Vector2(60.0, 110.0) * ui
	position = position.clamp(lo, hi.max(lo))
	if is_raining():
		_rain_left -= delta
		touched()
		_drop_acc += delta * DROP_RATE
		while _drop_acc >= 1.0:
			_drop_acc -= 1.0
			_drops.append(position + Vector2(randf_range(-38.0, 38.0) * ui, 16.0 * ui))
	_rain_sent += delta
	_fall(delta)
	_dry(delta)
	_puddle_layer.queue_redraw()


## Whether a raindrop at `p` is on one of the slimes' `bodies`.
static func _on_a_slime(bodies: Array, p: Vector2) -> bool:
	var moved := [p]
	for info: Array in bodies:
		if push_out_of(info[0], p, 0.0, moved) != Vector2.ZERO:
			return true
	return false


func _fall(delta: float) -> void:
	var bodies := slime_bodies()
	var floor_y := world.end.y - 1.0
	var toys := get_parent() as Toybox
	var keep := PackedVector2Array()
	for p in _drops:
		p += Vector2(vel.x * 0.15, DROP_SPEED * ui) * delta
		var on: Toy = toys.rain_hit(p, self) if toys != null else null
		if _on_a_slime(bodies, p):
			_splash(p, 2, 120.0)  # Pitter-patter on a slime.
			if _rain_sent > 0.15:
				_rain_sent = 0.0
				happened.emit(&"rain", p, 1.0)
		elif on != null:
			_splash(p, 2, 100.0)  # Pitter-patter on a toy.
			on.rained_on(p, self)
		elif p.y >= floor_y:
			_splash(Vector2(p.x, floor_y), 2, 140.0)
			_feed_puddle(p.x)
			if toys != null:
				toys.rain_on_floor(p.x, self)
		else:
			keep.append(p)
	_drops = keep
	for sp in _splashes:
		sp.life -= delta
		sp.v.y += 1400.0 * ui * delta
		sp.p += sp.v * delta
	_splashes = _splashes.filter(func(sp: Dictionary) -> bool: return sp.life > 0.0 and sp.p.y < world.end.y + 4.0)


func _feed_puddle(x: float) -> void:
	var near: Dictionary = {}
	var best := INF
	for p in _puddles:
		var d := absf(p.x - x)
		if d < best:
			best = d
			near = p
	if near.is_empty() or (best > _puddle_w(near.size) * 0.9 and _puddles.size() < MAX_PUDDLES):
		_puddles.append({"x": x, "size": 0.08, "fed": 0.0})
		return
	near.size = minf(1.0, near.size + 0.018)
	near.x = lerpf(near.x, x, 0.02)  # It spreads toward where the rain falls.
	near.fed = 0.0


func _dry(delta: float) -> void:
	for p in _puddles:
		p.fed += delta
		if p.fed > 1.0:
			p.size -= delta / DRY_TIME
	_puddles = _puddles.filter(func(p: Dictionary) -> bool: return p.size > 0.0)


func _puddle_w(size: float) -> float:
	return (14.0 + 46.0 * size) * ui


## Something landed on the floor at `at`, `impact` pixels/second: if that's
## in a puddle, splash! (Water flies and the puddle shrinks a little.)
func landed_on(at: Vector2, impact: float, by: Toy) -> Vector2:
	if by != null and impact < 150.0:
		return Vector2.ZERO  # A slimeling's little hop: no splash.
	for p in _puddles:
		if absf(p.x - at.x) < _puddle_w(p.size) + 24.0 * ui and p.size > 0.1:
			var n := int(clampf(impact / 120.0, 4.0, 14.0) * (0.5 + p.size))
			for i in n:
				var side := -1.0 if i % 2 == 0 else 1.0
				var v := Vector2(side * randf_range(60.0, 260.0), -randf_range(220.0, 520.0)) * ui * clampf(impact / 900.0, 0.6, 1.4)
				_splashes.append({"p": Vector2(at.x + side * randf_range(10.0, 40.0) * ui, world.end.y - 2.0), "v": v, "life": 1.0})
			p.size = maxf(0.12, p.size - 0.06)
			touched()
	return Vector2.ZERO


func kid_game(kid: Slimeling) -> KidGame:
	return KidPlay.new(self, kid)


## A slimeling's game (kid_game.gd): while it rains, it sits under the cloud
## looking up with its mouth open, catching drops (it shakes itself dry
## afterwards by itself: slimeling.gd).
class KidPlay extends KidGame:
	var off := 0.0  # Where under the cloud it sits.

	func _init(t: Toy, k: Slimeling) -> void:
		super(t, k)
		off = randf_range(-22.0, 22.0) * t.ui

	func weight() -> float:
		return 4.0 if (toy as RainCloud).is_raining() else 0.0

	func ok() -> bool:
		return super() and (toy as RainCloud).is_raining()

	func tick(_delta: float) -> void:
		kid.mouth_open = kid.near(toy.position.x + off, 24.0 * toy.ui) and kid.dry_for() < 0.6

	func next_move() -> void:
		var x := toy.position.x + off
		if not kid.near(x, 14.0 * toy.ui):
			kid.hop_to(x)
			return
		if randf() < 0.3:
			kid.look(-1.0 if randf() < 0.5 else 1.0)
		if randf() < 0.35:
			kid.launch(Vector2(0.0, -260.0 * sqrt(toy.ui)))  # Splish.
		else:
			kid.squash(0.12)
		kid.wait(randf_range(0.6, 1.3))


func _splash(at: Vector2, n: int, speed: float) -> void:
	for i in n:
		var v := Vector2(randf_range(-1.0, 1.0) * speed * 0.6, -randf_range(0.5, 1.0) * speed) * ui
		_splashes.append({"p": at, "v": v, "life": 0.25})
	if _splashes.size() > 160:
		_splashes = _splashes.slice(_splashes.size() - 160)


func is_busy() -> bool:
	return is_raining() or held or not _drops.is_empty() or not _splashes.is_empty() or vel.length() > 4.0


func reach() -> float:
	return 40.0 * ui


func hit(p: Vector2, slop: float) -> bool:
	var d := p - position
	return pow(d.x / (55.0 * ui + slop), 2.0) + pow(d.y / (34.0 * ui + slop), 2.0) <= 1.0


func shifted(offset: Vector2) -> void:
	for i in _drops.size():
		_drops[i] += offset
	for sp in _splashes:
		sp.p += offset
	for p in _puddles:
		p.x += offset.x


func release(mouse_vel: Vector2) -> void:
	vel = mouse_vel.limit_length(900.0)
	_rain_left = maxf(_rain_left, MORE_RAIN)  # All that shaking about.
	super(mouse_vel)


func grab(at: Vector2) -> void:
	vel = Vector2.ZERO
	_rain_left = maxf(_rain_left, MORE_RAIN)
	super(at)


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if _fade > 0.0:
		out.append(Shapes.ellipse((position / 2.0).round() * 2.0, 60.0 * ui, 38.0 * ui, 0.0, 16))


# ---------------------------------------------------------------- Drawing


func _draw() -> void:
	var a := alpha()
	# Rain and splashes (in window pixels, so take the cloud's position off).
	var streak := Vector2(vel.x * 0.15 / (DROP_SPEED * ui), 1.0) * 9.0 * ui
	var rain_col := Color(WATER, 0.75 * a)
	for p in _drops:
		draw_line(p - position - streak, p - position, rain_col, maxf(1.0, 2.0 * ui), true)
	for sp in _splashes:
		draw_circle(sp.p - position, (1.2 + sp.life) * ui, Color(WATER, minf(1.0, sp.life * 4.0) * 0.85 * a))
	# The cloud: puffs on a flat bottom, darker underneath while it rains.
	var pop := minf(_age * 4.0, 1.0)
	var k := ui * (0.3 + 0.7 * pop + sin(pop * PI) * 0.2)
	var bob := Vector2(0.0, sin(_age * 1.6 + _seed) * 2.5 * ui)
	var wet := clampf(_rain_left / 3.0, 0.0, 1.0)
	var top := Color(0.97, 0.98, 1.0).lerp(Color(0.86, 0.89, 0.96), wet)
	var under := Color(0.9, 0.93, 0.99).lerp(Color(0.66, 0.72, 0.86), wet)
	var edge := Color(0.36, 0.42, 0.58, 0.9 * a)
	var puffs := [Vector2(-30, 4), Vector2(-12, -10), Vector2(10, -14), Vector2(30, 0), Vector2(0, 6)]
	var radii := [18.0, 22.0, 24.0, 19.0, 20.0]
	for i in puffs.size():
		draw_circle(bob + puffs[i] * k, (radii[i] + 2.0) * k, edge)
	draw_rect(Rect2(bob + Vector2(-32, 4) * k, Vector2(64, 18) * k).grow(2.0 * k), edge)
	for i in puffs.size():
		draw_circle(bob + puffs[i] * k, radii[i] * k, Color(under, a))
	draw_rect(Rect2(bob + Vector2(-32, 4) * k, Vector2(64, 18) * k), Color(under, a))
	for i in puffs.size():
		draw_circle(bob + puffs[i] * k + Vector2(-2, -4) * k, radii[i] * 0.8 * k, Color(top, a))
	draw_circle(bob + Vector2(-16, -18) * k, 6.0 * k, Color(1, 1, 1, 0.8 * a))
	# A sleepy little face.
	var face := bob + Vector2(0, 4) * k
	var ink := Color(0.3, 0.33, 0.48, 0.9 * a)
	for side: float in [-1.0, 1.0]:
		draw_arc(face + Vector2(side * 9.0, -2.0) * k, 3.2 * k, PI * 0.15, PI * 0.85, 8, ink, maxf(1.0, 1.6 * k), true)
		draw_circle(face + Vector2(side * 15.0, 3.0) * k, 3.0 * k, Color(1.0, 0.6, 0.7, 0.45 * a))
	draw_arc(face + Vector2(0, 3.0) * k, 2.2 * k, 0.0, PI, 8, ink, maxf(1.0, 1.4 * k), true)


func _draw_puddles() -> void:
	var a := alpha()
	var y := world.end.y - 1.0
	for p in _puddles:
		var w := _puddle_w(p.size)
		var h: float = (2.5 + 4.0 * p.size) * ui
		_puddle_layer.draw_colored_polygon(Shapes.ellipse(Vector2(p.x, y - h * 0.3), w, h, 0.0, 20), Color(WATER, 0.55 * a))
		_puddle_layer.draw_polyline(Shapes.half_ellipse(Vector2(p.x - w * 0.15, y - h * 0.45), w * 0.5, -h * 0.4), Color(1, 1, 1, 0.6 * a), maxf(1.0, 1.2 * ui), true)
