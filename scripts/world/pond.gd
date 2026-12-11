class_name Pond
extends Toy
## A little pond in a grassy bank, seen from just above: the bank sits on the
## floor (earth in front, grass on top), with rocks in clumps round the
## water, two lily pads and reeds in the shallows at the far end. Each pond
## lays its rocks and grass out afresh, so no two look quite alike. The water is drawn by a
## shader (shaders/pond_water.gdshader): waves that catch the light, ripples
## and fish shadows circling underneath. The slime fishes in it (fishing.gd
## in activities/): it holds a rod (drawn here, from `rod`), casts its float
## out onto the water and waits. Nibbles dip the float; a bite pulls it right
## under. Click the float during a bite to strike for it (Toy.happened
## "strike"); click it too early and the fish swims off. The pond itself
## can't be picked up; click the water for a ripple.
##
## With 3D extras on (`Toy.in_3d`) the bank, water, rocks, lily pads and
## reeds are a 3D model instead (pond_model.gd); the rod, line and float
## stay flat, drawn over it.

enum Float { NONE, CAST, FLOAT, NIBBLE, BITE, REEL }

const WATER_SHADER := preload("res://shaders/pond_water.gdshader")
const UVS: PackedVector2Array = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
const WIDTH := 200.0  # Across the water (pixels at ui 1).
const DEPTH := 22.0  # The water's half height, seen from above (pixels at ui 1).
const RIM := Vector2(4.0, 2.5)  # Where the rocks sit, beyond the water's edge.
const GRASS := Vector2(24.0, 13.0)  # The grass on top of the bank, beyond the water.
const BANK := 10.0  # How much of the bank's earth shows in front, below the grass.
const SHOULDER := 18.0  # How far the bank slopes out at each end.
const MAX_RIPPLES := 8  # As many as the shader takes.
const REEDS := 6
const ARC_STEPS := 240  # For spacing things evenly by distance round an ellipse.
const ROD := Color(0.55, 0.36, 0.2)
const LINE := Color(0.95, 0.95, 0.95, 0.75)
const INK := Color(0.25, 0.2, 0.3)
const EARTH := Color(0.6, 0.42, 0.27)
const EARTH_LOW := Color(0.42, 0.28, 0.18)
const TURF := Color(0.47, 0.74, 0.36)
const TURF_DARK := Color(0.33, 0.58, 0.28)
const MUD := Color(0.36, 0.28, 0.2)
const LILY := Color(0.38, 0.68, 0.32)
const CAST_TIME := 0.6
const REEL_TIME := 0.9

## While the slime holds its rod: returns [hand, tip] (window pixels).
var rod := Callable()
## Which end the reeds grow at (-1 left, 1 right): away from the slime.
var reeds_side := 1.0

var state := Float.NONE
var bob := Vector2.ZERO  # The float (window pixels).
## You clicked the float during a bite: strike! (The fishing game reads it.)
var struck := false
## You clicked the float too early: the fish swam off.
var spooked := false

var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _t := 0.0
var _dip := 0.0  # How far under the float is (0-1).
var _ripples: Array = []  # [middle (local), age, size]
var _k := 1.0  # Its scale this frame (it pops up as it comes out).
## The water is drawn by its own node, with the shader; then the rocks in
## front, the lily pads, the reeds and the fishing tackle on top of it.
var _water := Node2D.new()
var _front := Node2D.new()
var _water_mat := ShaderMaterial.new()
var _model: PondModel = null  # The 3D pond (null: drawn flat).
## Its own layout, made up when it's put out (sizes in pixels at ui 1):
var _rocks: Array = []  # [angle round the water, radius, out, spin, colour, lumps]; back to front
var _blades: Array = []  # [angle round the grass, inset, height, lean, shade]
var _tufts: Array = []  # [x (fraction of the grass's half width), width, length, lean, blades]
var _stones: Array = []  # [x (fraction), depth (fraction), radius, spin, shade]
var _reeds: Array = []  # [height, sway phase, cattail?, lean]


func _init() -> void:
	kind = "fishing"
	grabbable = false
	z_index = -1  # Set into the floor, behind the slime.
	lifetime = 60.0
	play_limit = 180.0
	_water_mat.shader = WATER_SHADER
	_water.material = _water_mat
	_water.draw.connect(_draw_water)
	_front.draw.connect(_draw_front)
	add_child(_water)
	add_child(_front)
	_layout()


## Makes up where the rocks, grass and stones go.
func _layout() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	# Rocks round the water, in clumps of one to four with gaps between, spaced
	# by distance round the ring (by angle they'd bunch up at the ends). Big
	# ones, middling ones and little ones, each a bit further out or in.
	var arc := _arc_table(Vector2(WIDTH * 0.5 + RIM.x * 0.6, DEPTH + RIM.y * 0.6))
	var total: float = arc[ARC_STEPS]
	var d := rng.randf() * total
	var stop := d + total - 6.0
	while d < stop:
		for _j in rng.randi_range(1, 4):
			var size := rng.randf()
			var rx := rng.randf_range(2.6, 3.6) if size < 0.3 else (rng.randf_range(5.2, 6.4) if size > 0.85 else rng.randf_range(3.8, 5.0))
			d += rx * rng.randf_range(0.6, 0.9)
			if d >= stop:
				break
			var tint: Color = [Color(1.0, 0.97, 0.92), Color(0.95, 0.98, 1.03), Color(1.0, 1.0, 0.93)][rng.randi() % 3]
			var shade := rng.randf_range(0.6, 0.8)
			_rocks.append([
				_arc_angle(arc, fmod(d, total)),
				Vector2(rx, rx * rng.randf_range(0.56, 0.7)),
				rng.randf_range(-0.6, 1.4),
				rng.randf_range(-0.2, 0.2),
				Color(shade * tint.r, shade * tint.g, shade * tint.b),
				Vector3(rng.randf_range(0.0, TAU), rng.randf_range(0.0, TAU), rng.randf_range(0.04, 0.1)),
			])
			d += rx * rng.randf_range(0.6, 0.9)
		d += rng.randf_range(7.0, 32.0)
	_rocks.sort_custom(func(p: Array, q: Array) -> bool: return sin(p[0]) < sin(q[0]))
	# Grass along the back edge, in tufts of two to five blades.
	arc = _arc_table(Vector2(WIDTH * 0.5 + GRASS.x, DEPTH + GRASS.y))
	total = arc[ARC_STEPS]
	d = total * 0.5 + rng.randf_range(1.0, 12.0)
	while d < total - 1.0:
		var n := rng.randi_range(2, 5)
		var tall := rng.randf_range(3.0, 6.5)
		var inset := rng.randf_range(0.0, 2.0)
		for j in n:
			var off := j - (n - 1) * 0.5
			_blades.append([_arc_angle(arc, d + off * rng.randf_range(1.4, 2.4)), inset, tall * rng.randf_range(0.65, 1.1), off * 0.9 + rng.randf_range(-0.6, 0.6), rng.randf()])
		d += rng.randf_range(8.0, 34.0)
	# Stones set in the earth in front, then tufts hanging over its top edge
	# (but not over a stone).
	var x := rng.randf_range(-0.85, -0.6)
	while x < 0.85:
		_stones.append([x, rng.randf_range(0.5, 0.72), Vector2(rng.randf_range(3.6, 6.2), rng.randf_range(2.6, 3.7)), rng.randf_range(-0.4, 0.4), rng.randf_range(0.56, 0.74)])
		x += rng.randf_range(0.24, 0.55)
	var gx := WIDTH * 0.5 + GRASS.x
	x = rng.randf_range(-0.95, -0.82)
	while x < 0.95:
		var w := rng.randf_range(2.0, 3.4)
		var clear := true
		for st: Array in _stones:
			var sx: float = st[0] * (gx + SHOULDER * 0.5)
			if absf(x * gx - sx) < st[2].x + w * 1.5 + 2.0:
				clear = false
		if clear:
			_tufts.append([x, w, rng.randf_range(2.5, 5.5), rng.randf_range(-1.0, 1.0), rng.randi_range(1, 3)])
		x += rng.randf_range(0.06, 0.26)
	for i in REEDS:
		_reeds.append([rng.randf_range(28.0, 46.0), rng.randf_range(0.0, TAU), rng.randf() < 0.55, rng.randf_range(-1.5, 1.5)])


## Distances round an ellipse of radii `r`, at ARC_STEPS + 1 even angles.
static func _arc_table(r: Vector2) -> PackedFloat32Array:
	var arc := PackedFloat32Array([0.0])
	var prev := Vector2(r.x, 0.0)
	for i in range(1, ARC_STEPS + 1):
		var ang := TAU * i / ARC_STEPS
		var p := Vector2(cos(ang) * r.x, sin(ang) * r.y)
		arc.append(arc[i - 1] + p.distance_to(prev))
		prev = p
	return arc


## The angle at distance `d` round the ellipse of `arc` (from _arc_table).
static func _arc_angle(arc: PackedFloat32Array, d: float) -> float:
	d = fmod(d, arc[ARC_STEPS])
	var i := clampi(arc.bsearch(d), 1, ARC_STEPS)
	return TAU * (i - 1 + inverse_lerp(arc[i - 1], arc[i], d)) / ARC_STEPS


func half_width() -> float:
	return WIDTH * 0.5 * ui


## Half the whole bank's width, from end to end (pixels).
func bank_half_width() -> float:
	return (WIDTH * 0.5 + GRASS.x + SHOULDER) * ui


## The water's middle (window pixels).
func water() -> Vector2:
	if in_3d:
		return Vector2(position.x, world.end.y - PondModel.water_above_floor() * ui)
	return Vector2(position.x, world.end.y - (BANK + GRASS.y + DEPTH) * ui)


## Something went into the water at `at` (window pixels): a ripple.
func splash_at(at: Vector2, size := 1.0) -> void:
	_ripple(at, size)


## Whether `x` is over the water (with `margin` to spare).
func is_over(x: float, margin := 0.0) -> bool:
	return absf(x - position.x) < half_width() - margin


## Casts the float from `from` to land on the water at `x`.
func cast(from: Vector2, x: float) -> void:
	_from = from
	_to = Vector2(clampf(x, position.x - half_width() * 0.8, position.x + half_width() * 0.8), water().y + randf_range(-0.3, 0.4) * DEPTH * ui)
	bob = from
	_t = 0.0
	state = Float.CAST
	struck = false
	spooked = false
	touched()


## A nibble: the float dips and bobs back.
func nibble() -> void:
	if state == Float.FLOAT or state == Float.NIBBLE:
		state = Float.NIBBLE
		_dip = 0.55
		_ripple(bob, 0.6)


## A bite: the float is pulled right under (until it's let go or reeled).
func bite() -> void:
	if state == Float.FLOAT or state == Float.NIBBLE:
		state = Float.BITE
		_t = 0.0
		_ripple(bob, 1.0)
		happened.emit(&"splash", bob, 2.0)


## The fish got away: the float pops back up.
func let_go() -> void:
	if state == Float.BITE:
		state = Float.FLOAT
		_ripple(bob, 0.8)


## Reels the float in toward the near shore (`toward`: the slime's side).
func reel(toward: float) -> void:
	_from = bob
	_to = Vector2(position.x + toward * half_width() * 0.85, water().y)
	_t = 0.0
	state = Float.REEL
	_ripple(bob, 1.0)
	happened.emit(&"splash", bob, 4.0)


## Takes the float out of the water.
func wind_in() -> void:
	state = Float.NONE


func is_reeled() -> bool:
	return state == Float.REEL and _t >= REEL_TIME


func tick(delta: float) -> void:
	_t += delta
	for r: Array in _ripples:
		r[1] += delta
	while not _ripples.is_empty() and _ripples[0][1] > 1.4:
		_ripples.pop_front()
	var pop := minf(_age * 4.0, 1.0)
	_k = ui * (0.3 + 0.7 * ease(pop, -2.0))
	_water.queue_redraw()
	_front.queue_redraw()
	var calm := 0.0
	match state:
		Float.CAST:
			var k := minf(_t / CAST_TIME, 1.0)
			var arc := -sin(k * PI) * 70.0 * ui
			bob = _from.lerp(_to, k) + Vector2(0.0, arc)
			if k >= 1.0:
				state = Float.FLOAT
				_ripple(_to, 1.0)
				happened.emit(&"splash", _to, 3.0)
		Float.FLOAT, Float.NIBBLE:
			_dip = maxf(0.0, _dip - delta * 2.2)
			calm = sin(_age * 2.6) * 1.2 * ui
			bob = Vector2(_to.x, _to.y + calm + _dip * 6.0 * ui)
			if _dip <= 0.0 and state == Float.NIBBLE:
				state = Float.FLOAT
		Float.BITE:
			_dip = 1.0
			bob = Vector2(_to.x + sin(_t * 17.0) * 2.5 * ui, _to.y + 8.0 * ui)
			if fmod(_t, 0.35) < delta:
				_ripple(bob, 0.7)
		Float.REEL:
			var k := minf(_t / REEL_TIME, 1.0)
			bob = _from.lerp(_to, ease(k, 0.6)) + Vector2(sin(_t * 22.0) * 2.0 * ui, 4.0 * ui * (1.0 - k))
			if fmod(_t, 0.2) < delta:
				_ripple(bob, 0.5)


func is_busy() -> bool:
	return state != Float.NONE or not _ripples.is_empty()


func _process(delta: float) -> void:
	super(delta)
	if in_3d != (_model != null):
		if _model != null:
			_model.queue_free()
			_model = null
		else:
			_model = PondModel.new(reeds_side)
			add_child(_model)
			move_child(_model, 0)  # Under the rod, line and float.
	if _model != null:
		var a := alpha()
		_model.modulate = Color(a, a, a, a)  # The stage's picture is premultiplied.
		_model.position = -position  # It draws in window pixels.
		_model.show_pond(Vector2(position.x, world.end.y), _k, _age, _plane_ripples(), 0.5 if state == Float.BITE else 1.0)


## The ripples, in the water's own coordinates (-1 to 1 across and back to
## front), for the water shaders.
func _plane_ripples() -> PackedVector4Array:
	var mid := water() - position
	var size := Vector2(WIDTH * 0.5, DEPTH) * _k
	var rip := PackedVector4Array()
	for r: Array in _ripples:
		var at: Vector2 = r[0]
		rip.append(Vector4((at.x - mid.x) / size.x, (at.y - mid.y) / size.y, r[1], r[2]))
	while rip.size() < MAX_RIPPLES:
		rip.append(Vector4.ZERO)
	return rip


func _ripple(at: Vector2, size: float) -> void:
	_ripples.append([at - position, 0.0, size])
	if _ripples.size() > MAX_RIPPLES:
		_ripples.pop_front()


func hit(p: Vector2, slop: float) -> bool:
	if state != Float.NONE and p.distance_to(bob) < 18.0 * ui + slop:
		return true
	var w := water()
	var d := (p - w) / Vector2(half_width() + slop, DEPTH * ui + 8.0 * ui + slop)
	return d.length() <= 1.0


func click(at: Vector2) -> void:
	if state != Float.NONE and at.distance_to(bob) < 26.0 * ui:
		if state == Float.BITE:
			struck = true
			happened.emit(&"strike", bob, 0.0)
		elif state == Float.FLOAT or state == Float.NIBBLE:
			spooked = true
			_ripple(bob, 1.0)
		return
	_ripple(at, 0.8)


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if alpha() <= 0.0:
		return
	out.append(Shapes.ellipse((water() / 2.0).round() * 2.0, half_width() + 10.0 * ui, DEPTH * ui + 9.0 * ui, 0.0, 20))
	if state != Float.NONE:
		out.append(Shapes.ellipse((bob / 2.0).round() * 2.0, 18.0 * ui, 18.0 * ui, 0.0, 10))


func _draw() -> void:
	var a := alpha()
	if a <= 0.0:
		return
	var k := _k
	var mid := water() - position
	var floor_y := world.end.y - position.y
	var hw := WIDTH * 0.5 * k
	var ry := DEPTH * k
	var gx := hw + GRASS.x * k
	var gy := ry + GRASS.y * k
	var sh := SHOULDER * k
	var ink := Color(INK, 0.85 * a)
	# A soft shadow on the floor under the bank.
	for i in 3:
		draw_colored_polygon(Shapes.ellipse(Vector2(0.0, floor_y), gx + sh + (10.0 - i * 4.0) * k, (6.0 - i * 1.5) * k, 0.0, 28), Color(0, 0, 0, 0.07 * a))
	if _model != null:
		return  # The rest is the 3D model.
	# The bank's earth in front: lighter up by the grass, darker at the floor.
	var n := 40
	var top := PackedVector2Array()
	for i in n + 1:
		var x := lerpf(-gx - sh, gx + sh, float(i) / n)
		top.append(Vector2(x, _face_top(x, mid.y, gx, gy, sh, floor_y)))
	var face := top.duplicate()
	var cols := PackedColorArray()
	for i in n + 1:
		cols.append(Color(EARTH, a))
	for i in range(n, -1, -1):
		face.append(Vector2(top[i].x, floor_y))
		cols.append(Color(EARTH_LOW, a))
	draw_polygon(face, cols)
	draw_polyline(top, ink, 2.0 * k, true)
	# Layers in the earth, and stones set in it.
	for layer in 2:
		var line := PackedVector2Array()
		for i in n + 1:
			var x := top[i].x
			var f := 0.4 + 0.3 * layer
			line.append(Vector2(x, lerpf(top[i].y, floor_y, f) + sin(x * 0.07 / k + layer * 2.0) * 1.2 * k))
		draw_polyline(line, Color(EARTH_LOW.darkened(0.1), 0.45 * a), maxf(1.0, 1.2 * k), true)
	for st: Array in _stones:
		var fx: float = st[0] * (gx + sh * 0.5)
		var ty := _face_top(fx, mid.y, gx, gy, sh, floor_y)
		var r: Vector2 = st[2] * k
		if floor_y - ty < r.y * 2.0 + 4.0 * k:
			continue
		var at := Vector2(fx, clampf(lerpf(ty, floor_y, st[1]), ty + r.y + 2.0 * k, floor_y - r.y - 1.5 * k))
		var spin: float = st[3]
		var shade: float = st[4]
		draw_colored_polygon(Shapes.ellipse(at, r.x + 1.2 * k, r.y + 1.2 * k, spin, 12), ink)
		draw_colored_polygon(Shapes.ellipse(at, r.x, r.y, spin, 12), Color(shade, shade * 0.97, shade * 0.92, a))
		draw_colored_polygon(Shapes.ellipse(at + Vector2(-r.x * 0.3, -r.y * 0.35), r.x * 0.35, r.y * 0.3, spin, 8), Color(1, 1, 1, 0.35 * a))
	# The grass on top, with tufts of blades poking up along the back.
	draw_colored_polygon(Shapes.ellipse(mid, gx + 1.6 * k, gy + 1.6 * k, 0.0, 48), ink)
	draw_colored_polygon(Shapes.ellipse(mid, gx, gy, 0.0, 48), Color(TURF, a))
	draw_colored_polygon(Shapes.ellipse(mid + Vector2(0.0, -gy * 0.15), gx * 0.97, gy * 0.8, 0.0, 48), Color(TURF.lightened(0.12), a))
	for b: Array in _blades:
		var ang: float = b[0]
		var inset: float = b[1] * k
		var base := mid + Vector2(cos(ang) * (gx - inset), sin(ang) * (gy - inset))
		var lean: float = (b[3] + sin(_age * 1.1 + ang * 9.0) * 0.5) * k
		var h: float = b[2] * k
		var blade := PackedVector2Array([base + Vector2(0.0, 1.2 * k), base + Vector2(lean * 0.3, -h * 0.55), base + Vector2(lean, -h)])
		draw_polyline(blade, Color(TURF_DARK.lerp(TURF, b[4] * 0.45), a), maxf(1.0, 1.4 * k), true)
	# Tufts of grass hanging over the front of the bank.
	for t: Array in _tufts:
		var count: int = t[4]
		var w: float = t[1] * k
		for j in count:
			var off := j - (count - 1) * 0.5
			var x: float = t[0] * gx + off * w * 0.9
			var base := Vector2(x, _face_top(x, mid.y, gx, gy, sh, floor_y))
			var length: float = t[2] * k * (1.0 - absf(off) * 0.3)
			var tip := base + Vector2((t[3] + off * 0.8) * k, length)
			draw_colored_polygon(PackedVector2Array([base + Vector2(-w * 0.55, -1.6 * k), base + Vector2(w * 0.55, -1.6 * k), tip]), Color(TURF_DARK, a))
	# The far bank, inside: a crescent of mud above the water.
	draw_colored_polygon(Shapes.ellipse(mid + Vector2(0.0, -1.5 * k), hw + RIM.x * k, ry + RIM.y * k, 0.0, 40), Color(MUD, a))
	_draw_rocks(self, mid, hw, ry, k, a, false)


## The front of the bank's earth at `x` (local): the grass's front edge, then
## sloping down to the floor at each end.
static func _face_top(x: float, mid_y: float, gx: float, gy: float, sh: float, floor_y: float) -> float:
	var ax := absf(x)
	if ax <= gx:
		return mid_y + gy * sqrt(maxf(0.0, 1.0 - (ax / gx) * (ax / gx)))
	var u := minf((ax - gx) / sh, 1.0)
	return floor_y - (floor_y - mid_y) * sqrt(maxf(0.0, 1.0 - u * u))


## The rocks round the water: the far ones (behind the water) or the near
## ones (in front of it, and a little bigger). None where the reeds grow.
func _draw_rocks(c: CanvasItem, mid: Vector2, hw: float, ry: float, k: float, a: float, near: bool) -> void:
	var ink := Color(INK, 0.8 * a)
	var reeds := 0.0 if reeds_side > 0.0 else PI
	for rock: Array in _rocks:
		var ang: float = rock[0]
		var front := sin(ang)
		if (front > 0.0) != near or absf(angle_difference(ang, reeds)) < 0.6:
			continue
		var out: float = rock[2]
		var at := mid + Vector2(cos(ang) * (hw + (RIM.x * 0.6 + out) * k), sin(ang) * (ry + (RIM.y * 0.6 + out * 0.6) * k))
		var r: Vector2 = rock[1] * k * (1.0 + 0.25 * maxf(front, 0.0))
		var spin: float = rock[3]
		var lumps: Vector3 = rock[5]
		var col: Color = rock[4]
		c.draw_colored_polygon(Shapes.ellipse(at + Vector2(1.0 * k, r.y * 0.55), r.x * 1.05, r.y * 0.55, 0.0, 12), Color(0, 0, 0, 0.14 * a))
		c.draw_colored_polygon(_rock(at, r + Vector2.ONE * 1.1 * k, spin, lumps), ink)
		c.draw_colored_polygon(_rock(at, r, spin, lumps), Color(col.darkened(0.2), a))
		c.draw_colored_polygon(_rock(at + Vector2(-0.06 * r.x, -0.2 * r.y), r * Vector2(0.86, 0.7), spin, lumps), Color(col, a))
		c.draw_colored_polygon(Shapes.ellipse(at + Vector2(-r.x * 0.3, -r.y * 0.42), r.x * 0.3, r.y * 0.22, spin, 8), Color(1, 1, 1, 0.32 * a))


## A rock's outline: a lumpy ellipse, flat underneath where it sits.
static func _rock(at: Vector2, r: Vector2, spin: float, lumps: Vector3) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 14:
		var t := TAU * i / 14.0
		var f := 1.0 + lumps.z * (sin(2.0 * t + lumps.x) + 0.7 * sin(3.0 * t + lumps.y))
		var p := Vector2(cos(t) * r.x * f, minf(sin(t) * r.y * f, r.y * 0.62))
		pts.append(at + p.rotated(spin))
	return pts


## The water: one quad, coloured by the shader.
func _draw_water() -> void:
	var a := alpha()
	if a <= 0.0:
		return
	if _model != null:
		return
	var k := _k
	var mid := water() - position
	var size := Vector2(WIDTH * 0.5 * k, DEPTH * k)
	var rip := _plane_ripples()
	_water_mat.set_shader_parameter("t", _age)
	_water_mat.set_shader_parameter("size_px", size)
	_water_mat.set_shader_parameter("ripples", rip)
	_water_mat.set_shader_parameter("fish", 0.5 if state == Float.BITE else 1.0)
	var q := PackedVector2Array([mid - size, mid + Vector2(size.x, -size.y), mid + size, mid + Vector2(-size.x, size.y)])
	_water.draw_primitive(q, PackedColorArray([Color(1, 1, 1, a)]), UVS)


## In front of the water: the near rocks, lily pads, reeds and the tackle.
func _draw_front() -> void:
	var a := alpha()
	if a <= 0.0:
		return
	var c := _front
	var k := _k
	var mid := water() - position
	var hw := WIDTH * 0.5 * k
	var ry := DEPTH * k
	var ink := Color(INK, 0.85 * a)
	if _model != null:
		_draw_tackle(c, a)  # The rest is the 3D model.
		return
	_draw_rocks(c, mid, hw, ry, k, a, true)
	# Lily pads, bobbing: one by the near bank, one at the back with a flower.
	for i in 2:
		var plane := Vector2(-0.58 * reeds_side, 0.32) if i == 0 else Vector2(0.62 * reeds_side, -0.42)
		var at := mid + Vector2(plane.x * hw, plane.y * ry) + Vector2(0.0, sin(_age * 1.7 + i * 2.0) * 0.6 * k)
		var r := Vector2(13.0 - i * 2.0, 4.6 - i * 0.6) * k
		var notch := 0.6 + i * 2.2
		c.draw_colored_polygon(_pad(at, r + Vector2(1.2, 1.0) * k, notch), ink)
		c.draw_colored_polygon(_pad(at, r, notch), Color(LILY, a))
		c.draw_colored_polygon(_pad(at + Vector2(0.0, -0.6 * k), r * Vector2(0.7, 0.55), notch), Color(LILY.lightened(0.15), a))
		if i == 1:
			_draw_flower(c, at + Vector2(-2.0 * k, -2.0 * k), k, a)
	# Reeds at the far end, growing in the shallows where the rocks leave off;
	# the ones at the back drawn first.
	var end := 0.0 if reeds_side > 0.0 else PI
	for i in REEDS:
		var reed: Array = _reeds[i]
		var ang := end + (float(i) / (REEDS - 1) * 2.0 - 1.0) * 0.42 * reeds_side
		var lean: float = reed[3]
		var foot := mid + Vector2(cos(ang) * (hw + (1.5 + lean) * k), sin(ang) * (ry + 1.0 * k))
		var h: float = reed[0] * k
		var sway := sin(_age * 1.3 + reed[1]) * 3.0 * k
		var tip := foot + Vector2(reeds_side * 3.0 * k + lean * 2.5 * k + sway, -h)
		var bend := foot.lerp(tip, 0.5) + Vector2(sway * 0.3 - lean * k, 0.0)
		var stem := PackedVector2Array([foot, bend, tip])
		c.draw_colored_polygon(Shapes.ellipse(foot + Vector2(0.0, 0.5 * k), 3.0 * k, 1.1 * k, 0.0, 10), Color(0, 0, 0, 0.18 * a))
		c.draw_polyline(stem, ink, 3.6 * k, true)
		c.draw_polyline(stem, Color(0.32 + 0.04 * (i % 2), 0.6, 0.3, a), 2.0 * k, true)
		if reed[2]:
			var head := tip.lerp(bend, 0.12)
			c.draw_colored_polygon(Shapes.ellipse(head, 3.4 * k, 8.0 * k, 0.08 * sway / k, 12), ink)
			c.draw_colored_polygon(Shapes.ellipse(head, 2.4 * k, 7.0 * k, 0.08 * sway / k, 12), Color(0.5, 0.32, 0.18, a))
	_draw_tackle(c, a)


## A lily pad: a flat round leaf with a notch cut in it at angle `notch`.
static func _pad(at: Vector2, r: Vector2, notch: float) -> PackedVector2Array:
	var pts := PackedVector2Array([at])
	for i in 19:
		var ang := notch + 0.35 + (TAU - 0.7) * i / 18.0
		pts.append(at + Vector2(cos(ang) * r.x, sin(ang) * r.y))
	return pts


## A little water lily on a pad.
func _draw_flower(c: CanvasItem, at: Vector2, k: float, a: float) -> void:
	var ink := Color(INK, 0.8 * a)
	for i in 5:
		var ang := -PI * 0.5 + (i - 2) * 0.5
		var tip := at + Vector2(cos(ang) * 5.0 * k, sin(ang) * 4.5 * k)
		var petal := Shapes.ellipse(at.lerp(tip, 0.55), 1.9 * k, 3.4 * k, ang + PI * 0.5, 10)
		c.draw_colored_polygon(Shapes.ellipse(at.lerp(tip, 0.55), 2.6 * k, 4.1 * k, ang + PI * 0.5, 10), ink)
		c.draw_colored_polygon(petal, Color(1.0, 0.78 - 0.04 * absf(i - 2), 0.86, a))
	c.draw_circle(at + Vector2(0.0, -1.0 * k), 1.6 * k, Color(1.0, 0.85, 0.3, a))


## The rod, its line and the float.
func _draw_tackle(c: CanvasItem, a: float) -> void:
	if not rod.is_valid():
		return
	var k := ui
	var pts: Array = rod.call()
	var hand: Vector2 = pts[0] - position
	var tip: Vector2 = pts[1] - position
	var ink := Color(INK, 0.85 * a)
	# The rod: thick at the hand, thin at the tip; a reel by the hand.
	c.draw_line(hand, tip, ink, 4.0 * k, true)
	c.draw_line(hand, tip, Color(ROD, a), 2.4 * k, true)
	var reel := hand.lerp(tip, 0.12) + (tip - hand).orthogonal().normalized() * 4.0 * k * signf(tip.x - hand.x)
	c.draw_circle(reel, 3.6 * k, ink)
	c.draw_circle(reel, 2.6 * k, Color(0.75, 0.75, 0.8, a))
	if state == Float.NONE:
		# The float hangs from the tip.
		_draw_float(c, tip + Vector2(0.0, 16.0 * k), a, 0.0)
		c.draw_line(tip, tip + Vector2(0.0, 12.0 * k), Color(LINE, LINE.a * a), maxf(1.0, k))
		return
	var b := bob - position
	# The line sags between the tip and the float, tight during a bite.
	var sag := 0.0 if state in [Float.BITE, Float.REEL] else 18.0 * k
	var line := PackedVector2Array()
	for i in 13:
		var u := i / 12.0
		line.append(tip.lerp(b, u) + Vector2(0.0, sin(u * PI) * sag))
	c.draw_polyline(line, Color(LINE, LINE.a * a), maxf(1.0, k), true)
	_draw_float(c, b, a, _dip)


## The float at `at`: red top, white bottom; `dip` 0-1 how far it's under.
func _draw_float(c: CanvasItem, at: Vector2, a: float, dip: float) -> void:
	var k := ui
	var r := 5.0 * k
	var ink := Color(INK, 0.9 * a)
	var show := 1.0 - dip * 0.75
	c.draw_circle(at, r + 1.2 * k, ink)
	c.draw_circle(at, r, Color(1, 1, 1, a))
	c.draw_colored_polygon(Shapes.half_ellipse(at, r, -r * show, 10), Color(0.92, 0.22, 0.25, a))
	c.draw_line(at + Vector2(0.0, -r), at + Vector2(0.0, -r - 4.0 * k), ink, 1.4 * k)
