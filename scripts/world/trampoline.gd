class_name Trampoline
extends Toy
## A little round trampoline, set into the floor: a dark mat in a padded
## blue ring, seen from just above. Land on it and it springs you back up
## (Toy.happened "boing": the slime bounces, slime.gd). The slime bounces on
## it higher and higher, with somersaults and twirls (trampoline.gd in
## activities/). Throw the slime onto it and it boings by itself. Drag it to
## move it; it drops back to the floor. In your hand, its ring bumps into
## the slime: it shoves it out of the way (Toy.shoved_body), carries it if
## you lift it up underneath, and swung up into it (or caught as the slime
## falls onto it), it boings.
## Slimelings bounce on it too (landed_on()), and play on it (KidPlay).

const WIDTH := 150.0  # Across the mat, pixels at ui 1.
const GRAVITY := 1700.0
const PAD := Color(0.33, 0.6, 0.95)
const MAT := Color(0.16, 0.15, 0.22)
const RING := 17.0  # The ring's half height, side on: it bumps like a row of balls this big.
const RING_BALLS := 7
const MAX_SHOVE := 1400.0  # The most it pushes the slime, pixels/second (at ui 1).
const BOING_SPEED := 300.0  # Hits the slime from underneath this fast (pixels/second at ui 1): boing.

var vel := Vector2.ZERO

var _dip := 0.0  # How far the mat is pushed down (0-1), springing back.
var _dip_v := 0.0
var _rest := false
var _boing_cd := 0.0


func _init() -> void:
	kind = "trampoline"
	z_index = -1  # Set into the floor, behind the slime.
	lifetime = 45.0
	play_limit = 150.0


## Half the mat's width (pixels).
func half_width() -> float:
	return WIDTH * 0.5 * ui


## Whether `x` is over the mat (with `margin` pixels to spare).
func is_over(x: float, margin := 0.0) -> bool:
	return absf(x - position.x) < half_width() - margin


func tick(delta: float) -> void:
	# The mat springs back (a little overshoot).
	_dip_v += (-260.0 * _dip - 9.0 * _dip_v) * delta
	_dip += _dip_v * delta
	_boing_cd = maxf(0.0, _boing_cd - delta)
	if held:
		_bump_slime(delta)
		return
	var floor_y := world.end.y - 4.0 * ui
	if not _rest:
		vel.y += GRAVITY * delta
		position += vel * delta
		if position.y >= floor_y:
			position.y = floor_y
			vel = Vector2.ZERO
			_rest = true
			_spring(0.5)
	var hw := half_width() + 8.0 * ui
	position.x = clampf(position.x, world.position.x + hw, world.end.x - hw)


## Its ring, side on (a row of balls along it), runs into a slime: pushes
## it out along the deepest overlap, at most MAX_SHOVE a second, carrying it
## along; coming up underneath it fast enough, the mat boings it.
func _bump_slime(delta: float) -> void:
	if gone:
		return
	for body: Array in slime_bodies():
		_bump_body(body, delta)


func _bump_body(body: Array, delta: float) -> void:
	var box: Rect2 = body[0]
	if not box.has_area():
		return
	var r := RING * ui
	var reach := half_width() + 11.0 * ui - r
	var mid := position + Vector2(0.0, -(6.0 + (2.0 if held else 0.0)) * ui)
	var push := Vector2.ZERO
	var at := Vector2.ZERO
	for i in RING_BALLS:
		var p := mid + Vector2(lerpf(-reach, reach, float(i) / (RING_BALLS - 1)), 0.0)
		var clear := _clear_of(box, p, r)
		if clear.length_squared() > push.length_squared():
			push = clear
			at = p + clear.normalized() * r
	if push == Vector2.ZERO:
		return
	shoved_body.emit(push.limit_length(MAX_SHOVE * ui * delta), moving, at)
	# The slime on top, meeting the mat fast (falling onto it, or the mat
	# swung up into it): boing! As if it had landed on it on the floor.
	var slime_v: Vector2 = body[1]
	var closing := slime_v.y - moving.y
	if push.normalized().y < -0.7 and closing > BOING_SPEED * ui and _boing_cd <= 0.0:
		_boing_cd = 0.3
		_spring(clampf(closing / (1200.0 * ui), 0.3, 1.0))
		happened.emit(&"boing", at, closing / sqrt(ui))


## How far the slime's body (`box`, taken as a box with well rounded corners)
## has to move to clear a ball at `p` (radius `r`); ZERO if they don't touch.
static func _clear_of(box: Rect2, p: Vector2, r: float) -> Vector2:
	var rc := minf(box.size.x, box.size.y) * 0.4
	var inner := box.grow(-rc)
	var q := p.clamp(inner.position, inner.end)
	var d := q - p
	var dist := d.length()
	if dist >= rc + r:
		return Vector2.ZERO
	if dist < 1.0e-3:  # Right inside: out the way it's facing.
		d = box.get_center() - p
		dist = 0.0
		if d.length_squared() < 1.0e-6:
			d = Vector2.UP
	return d.normalized() * (rc + r - dist)


func is_busy() -> bool:
	return not _rest or held or absf(_dip) > 0.01 or absf(_dip_v) > 0.05


## Something landed at `at`: on the mat, it springs it back up. The slime
## boings (Toy.happened "boing": slime.gd bounces it); a slimeling bounces on
## the way it was going, or toward the middle of the screen if it came
## straight down, so a slimeling just passing over hops on across (its own
## game here, KidPlay, bounces it higher and higher instead).
func landed_on(at: Vector2, impact: float, by: Toy) -> Vector2:
	if held or not _rest or gone or not is_over(at.x, 0.0 if by == null else 4.0 * ui):
		return Vector2.ZERO
	if by == null:
		if impact >= 120.0:
			_spring(clampf(impact / 1400.0, 0.25, 1.0))
			touched()
			happened.emit(&"boing", at, impact)
		return Vector2.ZERO
	if at.y < world.end.y - 6.0 * ui:
		return Vector2.ZERO  # Not on the mat (on another toy above it).
	_spring(clampf(impact / 1000.0, 0.2, 0.7))
	touched()
	var px := sqrt(ui)
	var vx := by.moving.x
	if absf(vx) < 60.0 * ui:
		vx = off_side() * 200.0 * px
	return Vector2(signf(vx) * clampf(absf(vx), 150.0 * px, 320.0 * px), -420.0 * px)


## Which way to hop off it: toward the middle of the screen, where there's
## room (-1 left, 1 right).
func off_side() -> float:
	return 1.0 if position.x < world.get_center().x else -1.0


func kid_game(kid: Slimeling) -> KidGame:
	return KidPlay.new(self, kid)


## A slimeling's game (kid_game.gd): it bounces higher and higher, with the
## odd somersault, then hops off toward the room.
class KidPlay extends KidGame:
	var boings := 0
	var most := randi_range(4, 7)

	func next_move() -> void:
		var tr := toy as Trampoline
		if tr.is_over(kid.position.x, 12.0 * tr.ui):
			kid.launch(Vector2(0.0, -520.0 * sqrt(tr.ui)))  # The first bounce: the mat does the rest.
			kid.wait(0.6)
		else:
			kid.hop_to(tr.position.x)

	func landed(at: Vector2, _speed: float, bounce: Vector2) -> Vector2:
		var tr := toy as Trampoline
		if bounce == Vector2.ZERO or not tr.is_over(at.x, 4.0 * tr.ui):
			return bounce
		var px := sqrt(tr.ui)
		boings += 1
		if boings >= most:
			done = true
			return Vector2(tr.off_side() * 280.0 * px, -520.0 * px)  # Off it hops.
		var up := minf(480.0 + 120.0 * boings, 1150.0) * px
		var vx := clampf((tr.position.x - at.x) * 1.5, -140.0, 140.0) * px + randf_range(-40.0, 40.0) * px
		kid.cheer(0.5)
		if boings >= 2 and randf() < 0.4:
			kid.flip(1.0 if randf() < 0.5 else -1.0)
		return Vector2(vx, -up)


func _spring(amount: float) -> void:
	_dip_v += amount * 14.0


func reach() -> float:
	return half_width()


func hit(p: Vector2, slop: float) -> bool:
	var d := p - position
	return absf(d.x) <= half_width() + 10.0 * ui + slop and d.y > -18.0 * ui - slop and d.y < 10.0 * ui + slop


func grab(at: Vector2) -> void:
	_rest = false
	vel = Vector2.ZERO
	super(at)


func drag_to(mouse: Vector2, _mouse_vel: Vector2, delta: float) -> void:
	var hw := half_width()
	var to := mouse + _grab_off
	position = position.lerp(to, 1.0 - exp(-30.0 * delta)).clamp(world.position + Vector2(hw, 20.0 * ui), world.end - Vector2(hw, 4.0 * ui))
	touched(true)


func release(mouse_vel: Vector2) -> void:
	vel = Vector2(mouse_vel.x * 0.3, maxf(mouse_vel.y, 0.0) * 0.5)
	super(mouse_vel)


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if alpha() <= 0.0:
		return
	var c := (position / 2.0).round() * 2.0
	out.append(Shapes.ellipse(c + Vector2(0.0, -4.0 * ui), half_width() + 12.0 * ui, 16.0 * ui, 0.0, 18))


func _draw() -> void:
	var a := alpha()
	var pop := minf(_age * 5.0, 1.0)
	var k := ui * (0.3 + 0.7 * pop + sin(pop * PI) * 0.2)
	var hw := WIDTH * 0.5 * k
	var ry := 11.0 * k
	var ink := Color(0.25, 0.2, 0.3, 0.85 * a)
	var lift := (2.0 if held else 0.0) * k
	# Its legs, only while it's lifted off the floor.
	if not _rest:
		for sx: float in [-0.8, 0.8]:
			draw_line(Vector2(sx * hw, -lift), Vector2(sx * hw * 1.05, 12.0 * k), ink, 3.0 * k)
	var mid := Vector2(0.0, -6.0 * k - lift)
	# The padded ring (it squashes a little as the mat springs).
	var sq := 1.0 + _dip * 0.18
	draw_colored_polygon(Shapes.ellipse(mid, hw + 11.0 * k, (ry + 6.0 * k) / sq, 0.0, 32), ink)
	draw_colored_polygon(Shapes.ellipse(mid, hw + 9.5 * k, (ry + 4.5 * k) / sq, 0.0, 32), Color(PAD, a))
	draw_colored_polygon(Shapes.ellipse(mid + Vector2(0.0, -1.5 * k), hw + 7.0 * k, (ry + 2.5 * k) / sq, 0.0, 32), Color(PAD.lightened(0.25), a))
	# The mat: pressed in toward its middle.
	var dip := clampf(_dip, -0.3, 1.0)
	draw_colored_polygon(Shapes.ellipse(mid, hw, ry / sq, 0.0, 32), Color(MAT, a))
	draw_colored_polygon(Shapes.ellipse(mid + Vector2(0.0, dip * 3.0 * k), hw * 0.62, ry * 0.55, 0.0, 24), Color(MAT.lightened(0.12 - dip * 0.1), a))
	# Springs round the rim.
	var spring := Color(0.85, 0.87, 0.92, 0.9 * a)
	for i in 12:
		var ang := TAU * (i + 0.5) / 12.0
		var p := mid + Vector2(cos(ang) * hw, sin(ang) * ry / sq)
		var q := mid + Vector2(cos(ang) * (hw + 6.0 * k), sin(ang) * (ry + 3.5 * k) / sq)
		draw_line(p, q, spring, maxf(1.0, 1.6 * k))
	# A shine on the pad.
	var shine := PackedVector2Array()
	for i in 9:
		var ang := lerpf(PI * 1.12, PI * 1.42, i / 8.0)
		shine.append(mid + Vector2(cos(ang) * (hw + 7.0 * k), sin(ang) * (ry + 3.5 * k) / sq - 1.0 * k))
	draw_polyline(shine, Color(1, 1, 1, 0.45 * a), 1.6 * k, true)
