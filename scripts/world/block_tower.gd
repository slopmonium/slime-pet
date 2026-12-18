class_name BlockTower
extends Toy
## Wooden building blocks: painted letter cubes, long planks and pillars.
## The slime stacks them into a wobbly tower (blocks.gd); you can grab any
## block, pull one out of the middle or knock the lot over, and they tumble
## with real physics (box_world.gd). When most of a tower comes down it tells
## the app (Toy.happened "toppled"), and the slime reacts.
##
## Other toys bump into its blocks inside its physics (hit_circle(), called
## by the toys' shared physics, toy_physics.gd): a thrown ball can knock the
## tower down. Rain stops on its blocks.
##
## One toy holds all the blocks of a set, so they can collide with each
## other. They're kept in window pixels (the node's position is just their
## middle, for the toybox), and the physics sleeps once they're all still.

enum Shape { CUBE, PLANK, PILLAR }
enum Mode { FREE, CARRIED, PLACING }

const SIZES := [Vector2(30, 30), Vector2(56, 20), Vector2(22, 44)]  # Pixels at ui 1.
const PAINT := [Color(0.93, 0.33, 0.3), Color(1.0, 0.78, 0.25), Color(0.3, 0.56, 0.95), Color(0.36, 0.76, 0.45), Color(0.98, 0.55, 0.25), Color(0.66, 0.45, 0.9)]
const WOOD := Color(0.88, 0.7, 0.47)
const LETTERS := "ABCDEFGHIJKLMNOPRSTUVWXYZ"
const STEP := 1.0 / 60.0
const PLACE_TIME := 0.4

## Where the tower stands (window x), set by the slime when it starts one.
var base_x := 0.0
## The slime is busy building: falling blocks aren't a toppled tower.
var building := false
## The finished tower came down (the slime hasn't reacted yet).
var fell := false
## How tall (in blocks) the tower was when the slime finished it.
var peak := 0

var _w := BoxWorld.new()
var _n := 0  # Blocks: the first _n boxes of the world.
var _floor: BoxWorld.Box
var _left: BoxWorld.Box
var _right: BoxWorld.Box
var _slimes := {}  # Each slime's body in the physics (BoxWorld.Box), by its key.
var _shape: Array[int] = []
var _paint: Array[Color] = []
var _letter: Array[String] = []
var _mode: Array[int] = []
var _carry: Array[Callable] = []  # CARRIED: returns the point its bottom sits on.
var _from: Array[Vector2] = []  # Where it set off from (lifting or placing).
var _to: Array[Vector2] = []  # PLACING: where it's going.
var _anim: Array[float] = []  # 0-1 through the lift or the placing.
var _held := -1
var _acc := 0.0
var _still := 0.0  # Seconds everything has been still.
var _asleep := false
var _built_world := Rect2()
## The tower rocks on its base when a block lands on it or the slime thumps
## down nearby (only in the drawing: a few pixels, a spring that dies away).
var _sway := 0.0
var _sway_v := 0.0
var _swaying: Array[int] = []  # The blocks that rock: the tower, bottom up.


func _init() -> void:
	kind = "blocks"
	lifetime = 50.0
	play_limit = 150.0
	_floor = BoxWorld.Box.new(Vector2.ONE)
	_left = BoxWorld.Box.new(Vector2.ONE)
	_right = BoxWorld.Box.new(Vector2.ONE)
	_w.iterations = 10


## Adds a block (a random one if `shape` < 0) with its middle at `at`,
## moving at `vel`. Returns its index.
func add_block(at: Vector2, vel := Vector2.ZERO, shape := -1) -> int:
	if shape < 0:
		shape = [Shape.CUBE, Shape.CUBE, Shape.CUBE, Shape.PLANK, Shape.PLANK, Shape.PILLAR].pick_random()
	var b := BoxWorld.Box.new(_half_of(shape), _density())
	b.p = at
	b.v = vel
	b.w = randf_range(-3.0, 3.0) if vel != Vector2.ZERO else 0.0
	_w.boxes.insert(_n, b)
	_w.forget_contacts()
	_n += 1
	_shape.append(shape)
	_paint.append(WOOD if shape == Shape.PLANK else PAINT.pick_random())
	_letter.append(LETTERS[randi() % LETTERS.length()])
	_mode.append(Mode.FREE)
	_carry.append(Callable())
	_from.append(at)
	_to.append(at)
	_anim.append(1.0)
	_wake()
	touched()
	return _n - 1


## How heavy its blocks are for their size.
func _density() -> float:
	return 0.001


## Half the size of a block of `shape` (pixels).
func _half_of(shape: int) -> Vector2:
	return SIZES[shape] * 0.5 * ui


func count() -> int:
	return _n


func block_pos(i: int) -> Vector2:
	return _w.boxes[i].p


func half_size(i: int) -> Vector2:
	return _w.boxes[i].h


## Whether block `i` lies about, free to be picked up: not carried, not in
## your hand, not part of the tower, and not still tumbling.
func is_loose(i: int, tower: Array[int]) -> bool:
	return _mode[i] == Mode.FREE and i != _held and i not in tower and _w.boxes[i].speed() < 60.0 * ui


func is_carried(i: int) -> bool:
	return _mode[i] == Mode.CARRIED


## The slime picks block `i` up: it rides on the point `bottom` returns.
func carry(i: int, bottom: Callable) -> void:
	if i == _held:
		return
	_mode[i] = Mode.CARRIED
	_carry[i] = bottom
	_from[i] = _w.boxes[i].p
	_anim[i] = 0.0
	_w.boxes[i].active = false
	_w.boxes[i].v = Vector2.ZERO
	_w.boxes[i].w = 0.0
	touched()


## The slime puts block `i` on top of the tower: it flies over in an arc.
func place(i: int, x: float) -> void:
	if _mode[i] != Mode.CARRIED:
		return
	_mode[i] = Mode.PLACING
	_from[i] = _w.boxes[i].p
	_to[i] = Vector2(x, 0.0)
	_anim[i] = 0.0
	touched()


## Lets go of a carried block, moving at `vel`.
func drop(i: int, vel: Vector2) -> void:
	if _mode[i] == Mode.FREE:
		return
	_set_free(i, vel)


## Whether block `i` is still on its way to the top of the tower.
func is_placing(i: int) -> bool:
	return _mode[i] == Mode.PLACING


## The blocks standing in the tower, bottom up: on the floor at the base, or
## resting square on a block that is.
func tower() -> Array[int]:
	var order: Array[int] = []
	for i in _n:
		if _mode[i] == Mode.FREE and i != _held:
			order.append(i)
	order.sort_custom(func(x: int, y: int) -> bool: return _w.boxes[x].p.y > _w.boxes[y].p.y)
	var out: Array[int] = []
	var col := SIZES[Shape.PLANK].x * 0.5 * ui
	for i in order:
		var b := _w.boxes[i]
		if b.speed() > 120.0 * ui or absf(wrapf(b.a, -PI * 0.25, PI * 0.25)) > 0.3:
			continue
		var bb := b.aabb()
		if absf(b.p.x - base_x) > col:
			continue
		if bb.end.y >= world.end.y - 4.0 * ui:
			out.append(i)
			continue
		for j in out:
			var under := _w.boxes[j].aabb()
			if absf(bb.end.y - under.position.y) < 5.0 * ui and bb.position.x < under.end.x and bb.end.x > under.position.x:
				out.append(i)
				break
	return out


## The y of whatever a block `half_w` wide would land on at `x`: the top of
## the highest block there, or the floor.
func surface(x: float, half_w: float, skip := -1) -> float:
	var y := world.end.y
	for i in _n:
		if i == skip or _mode[i] != Mode.FREE:
			continue
		var bb := _w.boxes[i].aabb()
		if bb.position.x < x + half_w and bb.end.x > x - half_w:
			y = minf(y, bb.position.y)
	return y


## The tower is finished: from now on, if most of it comes down, it toppled.
func built() -> void:
	building = false
	peak = tower().size()


## How many blocks aren't standing in the tower (lying about, in your hand,
## on the slime's head).
func missing() -> int:
	return _n - tower().size()


## Whether blocks are still tumbling (or in your hand).
func is_settling() -> bool:
	return _held >= 0 or (not _asleep and _w.max_speed() > 60.0 * ui)


func is_busy() -> bool:
	return not _asleep or _held >= 0 or Mode.CARRIED in _mode or Mode.PLACING in _mode


func tick(delta: float) -> void:
	if world != _built_world:
		_build_walls()
	_follow_slime()
	for i in _n:
		_move_by_hand_of_slime(i, delta)
	if _held >= 0 or Mode.PLACING in _mode or _touching_slime():
		_wake()
	if not _asleep:
		_acc = minf(_acc + delta, STEP * 3.0)
		while _acc >= STEP:
			_acc -= STEP
			_w.step(STEP)
		if _w.max_speed() < 10.0 * ui and _held < 0:
			_still += delta
			_asleep = _still > 0.6
		else:
			_still = 0.0
	_check_toppled()
	_sway_v += (-90.0 * _sway - 3.0 * _sway_v) * delta
	_sway += _sway_v * delta
	if absf(_sway) < 0.0005 and absf(_sway_v) < 0.005:
		_sway = 0.0
		_sway_v = 0.0
		_swaying.clear()
	if _n > 0:
		var mid := Vector2.ZERO
		for i in _n:
			mid += _w.boxes[i].p
		position = mid / _n


func shifted(offset: Vector2) -> void:
	for i in _n:
		_w.boxes[i].p += offset
		_from[i] += offset
		_to[i] += offset
	base_x += offset.x
	_built_world = Rect2()  # Rebuilds the walls.


func landed_on(at: Vector2, impact: float, by: Toy) -> Vector2:
	if by != null:
		impact *= 0.5  # A slimeling is too little to rock it much.
	if absf(at.x - base_x) < 160.0 * ui and impact > 300.0:
		_rock(clampf(impact / 1200.0, 0.2, 1.0) * signf(base_x - at.x))
	return Vector2.ZERO


## Sets the tower rocking (`push`: -1..1, which way and how hard).
func _rock(push: float) -> void:
	_swaying = tower()
	if _swaying.size() < 2:
		_swaying.clear()
		return
	_sway_v += push * 0.45


func _wake() -> void:
	_asleep = false
	_still = 0.0


func _set_free(i: int, vel: Vector2) -> void:
	_mode[i] = Mode.FREE
	_carry[i] = Callable()
	var b := _w.boxes[i]
	b.active = true
	b.v = vel
	b.w = 0.0
	_wake()


## Carried blocks ride on the slime's head; placed ones fly to the tower.
func _move_by_hand_of_slime(i: int, delta: float) -> void:
	var b := _w.boxes[i]
	if _mode[i] == Mode.CARRIED:
		if not _carry[i].is_valid():
			_set_free(i, Vector2.ZERO)
			return
		_anim[i] = minf(1.0, _anim[i] + delta / 0.22)
		var on: Vector2 = _carry[i].call()
		var goal := on - Vector2(0.0, b.h.y)
		var k := ease(_anim[i], -2.0)
		b.p = _from[i].lerp(goal, k) + Vector2(0.0, -sin(k * PI) * 30.0 * ui)
		b.a = lerp_angle(b.a, 0.0, k)
	elif _mode[i] == Mode.PLACING:
		_anim[i] = minf(1.0, _anim[i] + delta / PLACE_TIME)
		var land := Vector2(_to[i].x, surface(_to[i].x, b.h.x * 0.9, i) - b.h.y - 0.5)
		var k := ease(_anim[i], -1.6)
		var lift := maxf(40.0 * ui, (_from[i].y - land.y) * 0.5 + 30.0 * ui)
		b.p = _from[i].lerp(land, k) + Vector2(0.0, -sin(k * PI) * lift)
		b.a = lerp_angle(b.a, 0.0, k)
		if _anim[i] >= 1.0:
			_set_free(i, Vector2.ZERO)
			_rock(randf_range(0.6, 1.0) * (-1.0 if randf() < 0.5 else 1.0))


## Each slime's body, an ellipse in the physics that shoves the blocks
## about. A slime that has gone is left out.
func _follow_slime() -> void:
	for b: BoxWorld.Box in _slimes.values():
		b.active = false
	for info: Array in slime_bodies():
		var box: Rect2 = info[0]
		if not box.has_area():
			continue
		var b: BoxWorld.Box = _slimes.get(info[2])
		if b == null:
			b = BoxWorld.Box.new(Vector2.ONE)
			b.driven = true
			b.round = true
			b.ii = 0.0
			b.friction = 0.4
			_slimes[info[2]] = b
			_w.boxes.append(b)
		b.active = true
		b.p = box.get_center()
		b.h = Vector2(box.size.x * 0.47, box.size.y * 0.5)
		b.im = 1.0 / (0.002 * PI * b.h.x * b.h.y)  # Some twenty blocks' worth.
		b.v = info[1]
		b.w = 0.0


func _touching_slime() -> bool:
	for s: BoxWorld.Box in _slimes.values():
		if not s.active:
			continue
		var r := s.aabb().grow(2.0)
		for i in _n:
			if _mode[i] == Mode.FREE and _w.boxes[i].aabb().intersects(r):
				return true
	return false


func _build_walls() -> void:
	_built_world = world
	var big := maxf(world.size.x, world.size.y)
	_floor.p = Vector2(world.get_center().x, world.end.y + 200.0)
	_floor.h = Vector2(big, 200.0)
	_left.p = Vector2(world.position.x - 200.0, world.get_center().y)
	_left.h = Vector2(200.0, big)
	_right.p = Vector2(world.end.x + 200.0, world.get_center().y)
	_right.h = Vector2(200.0, big)
	for wall in [_floor, _left, _right]:
		if wall not in _w.boxes:
			_w.boxes.append(wall)
	_wake()


func _check_toppled() -> void:
	if building or peak < 3 or _held >= 0 or (not _asleep and _w.max_speed() > 30.0 * ui):
		return
	var now := tower().size()
	if now <= peak / 2:
		peak = 0
		fell = true
		happened.emit(&"toppled", Vector2(base_x, world.end.y), float(now))


# ---------------------------------------------------------------- Other toys


## A round toy (`s`, from ToyPhysics) running into the blocks: it and the
## blocks it touches push each other apart, by mass, with a bounce and a
## little friction, as in the blocks' own solver; a block can be sent
## spinning. Returns [its change of speed, how far it must move to get clear,
## how hard it hit], or [] if it touched nothing.
func hit_circle(s: ToyPhysics.Solid) -> Array:
	var im := s.inv_mass()
	var dv := Vector2.ZERO
	var push := Vector2.ZERO
	var hardest := 0.0
	var touched_any := false
	for i in _n:
		if _mode[i] != Mode.FREE:
			continue
		var b := _w.boxes[i]
		var c := s.p + push
		if not b.aabb().grow(s.r).has_point(c):
			continue
		var l := (c - b.p).rotated(-b.a)
		var q := l.clamp(-b.h, b.h)
		var d := l - q
		var dist := d.length()
		var n_local: Vector2
		var pen: float
		if dist > 1.0e-4:
			if dist >= s.r:
				continue
			n_local = d / dist
			pen = s.r - dist
		else:
			# Its middle is inside the block: out by the nearest side.
			var gap := b.h - l.abs()
			if gap.x < gap.y:
				n_local = Vector2(1.0 if l.x >= 0.0 else -1.0, 0.0)
				q = Vector2(n_local.x * b.h.x, l.y)
				pen = gap.x + s.r
			else:
				n_local = Vector2(0.0, 1.0 if l.y >= 0.0 else -1.0)
				q = Vector2(l.x, n_local.y * b.h.y)
				pen = gap.y + s.r
		touched_any = true
		var n := n_local.rotated(b.a)  # From the block to the circle.
		var arm := q.rotated(b.a)  # From the block's middle to where they touch.
		push += n * pen
		var rel := s.v + dv - (b.v + Vector2(-b.w * arm.y, b.w * arm.x))
		var vn := rel.dot(n)
		if vn >= 0.0:
			continue
		var rn := arm.cross(n)
		var k := im + b.im + b.ii * rn * rn
		if k <= 0.0:
			continue
		var e := s.bounce if -vn > ToyPhysics.REST_SPEED * ui else 0.0
		var j := -(1.0 + e) * vn / k
		var t := Vector2(-n.y, n.x)
		var rt := arm.cross(t)
		var kt := im + b.im + b.ii * rt * rt
		var jt := clampf(-rel.dot(t) / kt, -ToyPhysics.FRICTION * j, ToyPhysics.FRICTION * j)
		var impulse := n * j + t * jt  # On the circle; the block gets the opposite.
		dv += impulse * im
		b.v -= impulse * b.im
		b.w -= arm.cross(impulse) * b.ii
		hardest = maxf(hardest, -vn)
	if not touched_any:
		return []
	if dv != Vector2.ZERO:
		_wake()
	return [dv, push, hardest]


func catches_rain() -> bool:
	return true


# ---------------------------------------------------------------- The hand


func hit(p: Vector2, slop: float) -> bool:
	return _block_at(p, slop) >= 0


## The topmost block under `p`, or -1.
func _block_at(p: Vector2, slop: float) -> int:
	for i in range(_n - 1, -1, -1):
		if _w.boxes[i].has_point(p, slop):
			return i
	return -1


func grab(at: Vector2) -> void:
	_held = _block_at(at, 8.0 * ui)
	if _held < 0:
		_held = 0
	var b := _w.boxes[_held]
	if _mode[_held] != Mode.FREE:
		_set_free(_held, Vector2.ZERO)
	var local := (at - b.p).rotated(-b.a)
	_w.drag = _held
	_w.drag_at = local.clamp(-b.h, b.h)
	_w.drag_to = at
	_wake()
	super(at)


func drag_to(mouse: Vector2, _mouse_vel: Vector2, _delta: float) -> void:
	_w.drag_to = mouse.clamp(world.position, world.end)
	_wake()
	touched(true)


func release(mouse_vel: Vector2) -> void:
	_w.drag = -1
	_held = -1
	super(mouse_vel)


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if _fade <= 0.0:
		return
	var m := 6.0 * ui
	for i in _n:
		var b := _w.boxes[i]
		var x := Vector2(cos(b.a), sin(b.a)) * (b.h.x + m)
		var y := Vector2(-sin(b.a), cos(b.a)) * (b.h.y + m)
		var c := (b.p / 2.0).round() * 2.0
		out.append(PackedVector2Array([c - x - y, c + x - y, c + x + y, c - x + y]))


# ---------------------------------------------------------------- Drawing


func _draw() -> void:
	var al := alpha()
	if al <= 0.0:
		return
	var font := ThemeDB.fallback_font
	var k := ui
	var pivot := Vector2(base_x, world.end.y)
	for i in _n:
		var b := _w.boxes[i]
		var at := b.p
		var ang := b.a
		if _sway != 0.0 and i in _swaying:
			at = pivot + (at - pivot).rotated(_sway)
			ang += _sway
		draw_set_transform(at - position, ang, Vector2.ONE)
		var r := Rect2(-b.h, b.h * 2.0)
		var paint := _paint[i]
		var edge := paint.darkened(0.55)
		edge.a = al
		draw_colored_polygon(Shapes.chamfer_rect(r.grow(1.5 * k), 4.0 * k), edge)
		var side := paint.darkened(0.18)
		side.a = al
		draw_colored_polygon(Shapes.chamfer_rect(r, 3.0 * k), side)
		var face := paint
		face.a = al
		var inner := Rect2(r.position + Vector2(1.0, 1.0) * k, r.size - Vector2(3.5, 3.5) * k)
		draw_colored_polygon(Shapes.chamfer_rect(inner, 2.5 * k), face)
		var shine := Color(1, 1, 1, 0.3 * al)
		draw_line(inner.position + Vector2(3.0 * k, 1.5 * k), Vector2(inner.end.x - 3.0 * k, inner.position.y + 1.5 * k), shine, 1.5 * k)
		match _shape[i]:
			Shape.CUBE:
				var fs := int(r.size.y * 0.62)
				var ink := paint.darkened(0.5)
				ink.a = al
				var spot := Rect2(inner.position + inner.size * 0.16, inner.size * 0.68)
				draw_colored_polygon(Shapes.chamfer_rect(spot, 3.0 * k), Color(1, 1, 1, 0.55 * al))
				var base := Vector2(spot.position.x, font.get_ascent(fs) * 0.5 - font.get_descent(fs) * 0.35)
				draw_string(font, base, _letter[i], HORIZONTAL_ALIGNMENT_CENTER, spot.size.x, fs, ink)
			Shape.PLANK:
				var grain := WOOD.darkened(0.25)
				grain.a = 0.6 * al
				for gy: float in [-0.35, 0.05, 0.4]:
					var y := gy * inner.size.y * 0.5
					draw_line(Vector2(inner.position.x + 4.0 * k, y), Vector2(inner.end.x - 6.0 * k, y + 1.5 * k * gy), grain, maxf(1.0, k))
				draw_circle(Vector2(inner.size.x * 0.22, inner.size.y * -0.1), 2.2 * k, grain)
			Shape.PILLAR:
				var band := Color(1, 1, 1, 0.5 * al)
				for by: float in [-0.5, 0.5]:
					var y := by * inner.size.y * 0.55
					draw_line(Vector2(inner.position.x + 1.0 * k, y), Vector2(inner.end.x - 1.0 * k, y), band, 2.5 * k)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
