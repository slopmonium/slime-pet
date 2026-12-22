class_name SlimeBody
extends RefCounted
## The slime's jelly body: the soft-body simulation (soft_body.gd), the shape
## it's trying to hold, its contact with the floor and walls, and where it is
## on screen.
##
## The body moves only through physics: hops are kicks of velocity, and
## whatever the slime is doing sets the shape goals every frame (reset_goals()
## first, then squash/lean/puff), which shape() eases toward. Landings, wall
## splats and dangling all come out of the simulation.
##
## Screen space is window pixels with y down; the simulation's world space has
## y up (to_world() converts).

signal landed(fall_speed: float)
signal hit_wall(speed: float, side: float)  # side: -1 left wall, 1 right wall.

const HALF_W := SlimeShape.HALF_W  # Half width at scale 1.
const HEIGHT := SlimeShape.HEIGHT  # Height at scale 1.
## The shape it holds while standing: a little taller than its rest shape, to
## make up for sagging under its own weight.
const STAND := Vector3(0.98, 1.2, 0.98)
## How long it must be off the floor before it drops its standing shape, so a
## little bounce can't make it shrink and grow again (which would push it off
## the floor again: a bounce that never stops).
const STAND_AIR_TIME := 0.15
## Damping of its up-and-down motion while it rests on the floor (per second),
## so it comes to a stop after landing.
const SETTLE := 14.0
## Seconds after a jump or a bounce during which the floor doesn't hold it
## down (that damping is off), so jumps keep their full height.
const LAUNCH_GRACE := 0.2
## A somersault (flip()): how fast it starts spinning (radians/second) and
## how long it stops righting itself for, so it goes all the way round.
const FLIP_SPIN := 15.0
const FLIP_TIME := 0.55
const BULGE := 0.8  # How much taller (or flatter) it gets for being squeezed.

var soft := SoftBody.new()
var world := Rect2(0, 0, 1280, 720)  # The play area, in window pixels.
## Where it can be carried, beyond the play area: the other monitors' area
## (window pixels; empty if there are none). See bounds().
var reach := Rect2()
var px := 1.0  # Current size (pixels per rest unit); grow() eases it.

# --- Where it is (updated by read()) ---
var feet := Vector2.ZERO  # Middle of the bottom of the body.
var rect := Rect2()  # Bounds.
var hull := PackedVector2Array()  # Outline (convex).
var rc := 0.0  # Height of the rest shape's centre of mass above its feet.

# --- Contact ---
var grounded := false
var just_landed := false  # Landed this frame.
var air_time := 0.0

# --- Shape goals: set fresh every frame by whatever it's doing ---
var squash_goal := 1.0  # < 1 squashed, > 1 stretched tall.
var lean_goal := 0.0  # Sideways shear of the top, per unit of height.
var puff_goal := 1.0  # Overall size (puffing up its cheeks).
var cube_goal := 0.0  # 1: be a cube (slime_shape.gd).
var squash_rate := 14.0  # How fast it squashes toward the goal.

## How hard another slime squeezes it (friends.gd sets it every frame): how
## far in, as a share of its width, from the side (> 0) or from above or
## below (< 0). It bulges out the other way.
var squeezed := 0.0

## How far it has turned into the cube (0 its own shape, 1 a cube).
var cube := 0.0

var _points := SlimeShape.particle_points()
var _sq := 1.0
var _lean := 0.0
var _puff := 1.0
var _stand := 1.0  # 1 standing on the floor, 0 in the air or held.
var _bulge := 0.0  # `squeezed`, eased.
var _wall_cd := 0.0
var _held := false
var _launch_t := 0.0  # Seconds left of LAUNCH_GRACE.
var _tumble := 0.0  # Seconds left of a somersault (FLIP_TIME).


func setup() -> void:
	rc = SlimeShape.centroid(_points).y
	soft.setup(_points, Vector3(world.get_center().x, -world.end.y + rc, 0.0), px)
	soft.set_morph_shape(SlimeShape.cube_points(soft.rest))


## Puts it at `at` (its feet, clamped to the play area) at size `size`.
## Returns where it ended up.
func place(at: Vector2, size: float) -> Vector2:
	px = size
	update_bounds()
	var hw := HALF_W * px
	at.x = clampf(at.x, world.position.x + hw, maxf(world.position.x + hw, world.end.x - hw))
	at.y = clampf(at.y, world.position.y + HEIGHT * px, world.end.y)
	soft.setup(_points, Vector3(at.x, -at.y + rc * px * STAND.y, 0.0), px)
	soft.set_morph_shape(SlimeShape.cube_points(soft.rest))
	soft.morph = smoothstep(0.0, 1.0, cube)
	return at


## Moves it back inside the play area if it's outside. Returns true if it moved.
func keep_inside() -> bool:
	update_bounds()
	var c := soft.com
	var hw := HALF_W * px
	var lo := Vector3(world.position.x + hw, -world.end.y + rc * px, 0.0)
	var hi := Vector3(maxf(lo.x, world.end.x - hw), maxf(lo.y, -world.position.y - HEIGHT * px), 0.0)
	var inside := Vector3(clampf(c.x, lo.x, hi.x), clampf(c.y, lo.y, hi.y), c.z)
	if inside.distance_to(c) > 1.0:
		soft.teleport(inside)
		return true
	return false


func update_bounds() -> void:
	var b := bounds()
	soft.box_min = Vector3(b.position.x, -b.end.y, -100000.0)
	soft.box_max = Vector3(b.end.x, -b.position.y, 100000.0)


## The box it's kept in: the play area, or while it's held, everywhere it can
## be carried (so it can be dragged past the window's edge onto another
## monitor; the window then follows it there).
func bounds() -> Rect2:
	return world.merge(reach) if _held and reach.has_area() else world


## Moves it by `offset` (screen pixels), keeping its motion.
func shift(offset: Vector2) -> void:
	soft.shift(Vector3(offset.x, -offset.y, 0.0))
	read()


## Eases its size toward `size`.
func grow(delta: float, size: float) -> void:
	px = lerpf(px, size, 1.0 - exp(-2.5 * delta))


func hit(p: Vector2) -> bool:
	if not rect.grow(4.0).has_point(p) or hull.size() < 3:
		return false
	return Geometry2D.is_point_in_polygon(p, hull) or (p.y > rect.end.y - 6.0 * px and absf(p.x - feet.x) < rect.size.x * 0.45)


# ---------------------------------------------------------------- Forces


## The mouse button went down on it: it dents under your finger.
func press(at: Vector2) -> void:
	soft.push(to_world(at, soft.com.z + 60.0 * px), 34.0 * px, Vector3(0.0, -90.0, 0.0) * sqrt(px), 220.0 * sqrt(px))


## The cursor is moving over it: the jelly ripples along with it.
func stroke(at: Vector2, mouse_vel: Vector2) -> void:
	var v := mouse_vel.limit_length(1500.0) * 0.05
	soft.push(to_world(at, soft.com.z + 60.0 * px), 30.0 * px, Vector3(v.x, -v.y, 0.0))


## Something hit it at `at` (a screen point on its edge) at `speed`
## pixels/second: the jelly dents in there.
func bump(at: Vector2, speed: float) -> void:
	var c := rect.get_center()
	var dir := (c - at).normalized()
	var dv := dir * minf(speed, 1400.0) * 0.22
	soft.push(to_world(at, soft.com.z), 40.0 * px, Vector3(dv.x, -dv.y, 0.0))


func grab(at: Vector2) -> void:
	soft.grab(to_world(at, soft.com.z))


func drag_to(mouse: Vector2) -> void:
	var b := world.merge(reach) if reach.has_area() else world
	var m := mouse.clamp(b.position, b.end)
	soft.move_grab(to_world(m, soft.com.z))


## Lets go, moving at `v` (screen pixels/second).
func release(v: Vector2) -> void:
	soft.release(Vector3(v.x, -v.y, 0.0))


## Jumps with velocity `v` (screen pixels/second, y down).
func launch(v: Vector2) -> void:
	soft.add_velocity(Vector3(v.x, -v.y, 0.0) - Vector3(0.0, soft.com_vel.y, 0.0))
	soft.squeeze(-3.0)  # Springs up out of the crouch.
	_launch_t = LAUNCH_GRACE


## A somersault in the air: it spins all the way round (`dir` 1 clockwise
## on screen, -1 the other way), then rights itself.
func flip(dir: float) -> void:
	soft.spin(dir * FLIP_SPIN)
	_tumble = FLIP_TIME


func is_flipping() -> bool:
	return _tumble > 0.0


## Bounces back up off the floor at `speed` pixels/second (after a hard
## landing).
func bounce(speed: float) -> void:
	soft.add_velocity(Vector3(0.0, speed, 0.0))
	_launch_t = LAUNCH_GRACE


# ---------------------------------------------------------------- Each frame


## Clears the shape goals; whatever it's doing sets them again.
func reset_goals() -> void:
	squash_goal = 1.0
	lean_goal = 0.0
	puff_goal = 1.0
	cube_goal = 0.0
	squash_rate = 14.0


## Turns this frame's goals into the shape the jelly tries to hold. `held`:
## dangling from the cursor; `yaw`: which way it should face.
func shape(delta: float, held: bool, yaw: float) -> void:
	_held = held
	update_bounds()
	soft.scale = px
	var standing := not held and (grounded or air_time < STAND_AIR_TIME)
	_stand = move_toward(_stand, 1.0 if standing else 0.0, delta * 5.0)
	_sq = lerpf(_sq, squash_goal, 1.0 - exp(-squash_rate * delta))
	_lean = lerpf(_lean, lean_goal, 1.0 - exp(-10.0 * delta))
	_puff = lerpf(_puff, puff_goal, 1.0 - exp(-8.0 * delta))
	cube = move_toward(cube, cube_goal, delta * 2.5)
	soft.morph = smoothstep(0.0, 1.0, cube)
	var base := Vector3.ONE.lerp(STAND, _stand)
	_bulge = lerpf(_bulge, clampf(squeezed, -0.35, 0.35), 1.0 - exp(-12.0 * delta))
	var bulge := 1.0 + _bulge * BULGE
	var sy := base.y * _sq * _puff * bulge
	var sx := base.x / sqrt(_sq * bulge) * _puff
	soft.target = Basis(Vector3(sx, 0.0, 0.0), Vector3(_lean * sy, sy, 0.0), Vector3(0.0, 0.0, sx))
	# A cube turns its head only half as far: it's already turned (see
	# SlimeShape.CUBE_YAW), and turning further would hide its face.
	soft.yaw = yaw * (1.0 - 0.5 * soft.morph)
	soft.upright = 3.0 if held else (0.0 if _tumble > 0.0 else 6.0)


## Runs the physics, then reports landings and wall hits (wall hits don't
## count while `held`).
func step(delta: float, held: bool) -> void:
	_wall_cd = maxf(0.0, _wall_cd - delta)
	_launch_t = maxf(0.0, _launch_t - delta)
	_tumble = maxf(0.0, _tumble - delta)
	soft.ground_damping = SETTLE if grounded and not held and _launch_t <= 0.0 else 0.0
	var fall_speed := -soft.com_vel.y
	soft.step(delta)
	read()
	var was := grounded
	grounded = soft.floor_contacts >= 3
	just_landed = false
	if grounded:
		if not was and air_time > 0.08:
			just_landed = true
			landed.emit(maxf(fall_speed, 0.0))
		air_time = 0.0
	else:
		air_time += delta
	if absf(soft.wall_impact) > 250.0 and _wall_cd <= 0.0 and not held:
		_wall_cd = 0.3
		hit_wall.emit(absf(soft.wall_impact), signf(soft.wall_impact))


## Updates where it is on screen from the simulation.
func read() -> void:
	rect = soft.screen_rect()
	feet = Vector2(soft.com.x, rect.end.y)
	hull = Geometry2D.convex_hull(soft.screen_points())


# ---------------------------------------------------------------- Points


static func to_world(p: Vector2, z := 0.0) -> Vector3:
	return Vector3(p.x, -p.y, z)


## Screen point -> the matching spot on the rest shape (rest units, y up).
func to_rest(p: Vector2) -> Vector2:
	var r := Basis(soft.rot).inverse() * (to_world(p, soft.com.z) - soft.com) / soft.scale
	return Vector2(r.x, r.y)


## A point on the front of the body, on screen. u = -1..1 across,
## v = 0 (feet) .. 1 (top), on the rest shape.
func body_point(u: float, v: float) -> Vector2:
	var y := v * HEIGHT
	var z := sqrt(maxf(0.0, pow(SlimeShape.radius_at(y), 2.0) - pow(u * HALF_W, 2.0)))
	var w := soft.body_to_world(Vector3(u * HALF_W, y - rc, z))
	return Vector2(w.x, -w.y)


## Top middle of the body.
func head() -> Vector2:
	return Vector2(feet.x, rect.position.y)


func mouth() -> Vector2:
	return body_point(0.0, 0.33)


## Where its eyes are, roughly.
func eyes() -> Vector2:
	return Vector2(feet.x, rect.position.y + rect.size.y * 0.45)
