class_name Slimeling
extends Toy
## A tiny slime, split off from the big one. It hops about on its own,
## bounces off the big slime, and you can pick it up and toss it (it gets a
## bit dizzy). After a couple of minutes it hops home and merges back in
## (Toy.happened "merge"). It never just fades away: tidied away, it heads
## home too.
##
## It plays with the toys that are out, but it doesn't know any of them: each
## toy offers its own game (Toy.kid_game(), kid_game.gd), and every so often
## it picks one of those or just hops about (_choose()). A game works it
## through the moves here: hop_to(), near(), leap_onto(), launch(), flip(),
## wait(), look(), hide_in(), cheer() and `mouth_open`. Wherever it comes down,
## the toys there hear of it (Toy.landed_on()) and can bounce it back up; it
## can stand on a toy's top (Toy.surface_at()), and a toy with a seat holds
## it there by its `carrier` until it's flung (fling()). Rain makes it shake
## itself dry once it stops.
##
## Bump into another slime hard enough and the two squish together for a
## while (merging): two (or three) slimelings melt into one blob, a gumdrop
## lobe for each with its own face, cheering, then looking at each other;
## then they strain (> <), pull apart into a neck and pop off. One that slams
## into the big slime gets swallowed up instead: you can see it in there
## (SlimeSkinPainter.draw_belly()), drifting across to the side it'll pop
## back out of. Toy.meets() tells it of the
## slimelings it bumps into; _meet_big_slime() of the big slime.
##
## With 3D extras on (the setting, `Toy.in_3d`) it's a little jelly in 3D with a
## soft body just like the big slime's (slime/body.gd), drawn the same way
## (slime/slime_view.gd): it squashes when it lands, wobbles when it bumps
## into things and dangles when you pick it up, all out of the simulation.
## Off, it's a flat drawing with a simple squash spring. It switches over
## when the setting changes.

const RADIUS := 15.0
const GRAVITY := 1900.0
## The 3D jelly's gravity (SoftBody.gravity), for aiming its leaps.
const JELLY_GRAVITY := 2000.0
const BOUNCE := 0.35
## Its jelly's wobble frequency (3D): a small jelly is stiffer than the big
## slime (5), so it holds its shape instead of sagging under its weight.
const JELLY_HZ := 10.5
## How far it turns toward the way it's looking (3D), in radians.
const LOOK_YAW := 0.35
## How high its eyes are on its body (3D), as a fraction of its height.
const EYE_HEIGHT := 0.52
## Gives up on a game after this many seconds (KidGame.time_left).
const GAME_TIME := 16.0
## How much it'd rather just hop about than play any one toy's game (a toy's
## game weighs 1 as a rule: KidGame.weight()).
const JUST_HOP := 0.6
## How much less hard it lands than the slime would at the same speed, for
## the toys it lands on (Toy.landed_on()).
const LANDING := 0.6
## A somersault (flat) takes this long.
const SPIN_TIME := 0.55
## Bumping into another slime at least this hard (pixels/second, at size 1)
## merges them for a few seconds.
const MERGE_SPEED := 650.0
## The most slimelings in one merged blob.
const MERGE_MOST := 3
## How long a merge lasts (seconds; it strains for the last STRAIN_TIME).
const MERGE_TIME := Vector2(2.5, 4.0)
const STRAIN_TIME := 0.6
## Seconds after splitting before it can merge again.
const MERGE_REST := 2.5
## Merged, how far apart the lobes settle (in lobe widths: 1 just touching),
## and how fast they squish together (seconds).
const FUSED := 0.6
const FUSE_TIME := 0.35
## How much bigger each lobe gets per extra slimeling in the blob.
const GROW_PER := 0.08
## Seconds of cheering on merging, before they look at each other.
const CHEER_TIME := 0.9

## Returns its color (the big slime's). Set by the slimelings activity.
var tint := Callable()
var vel := Vector2.ZERO
## Seconds until it heads home.
var home_in := 150.0
## Its mouth open to catch raindrops, looking up. Its game sets it each frame
## (KidGame.tick()).
var mouth_open := false

var _grounded := false
var _sq := 0.0  # Squash (+) or stretch (-), springing back to 0.
var _sq_v := 0.0
var _hop_t := 0.5
var _going_home := false
var _dizzy := 0.0
var _blink := 0.0
var _blink_t := 2.0
var _face := 1.0  # Which way it's looking.
var _jelly: SlimeBody = null  # Its 3D body (null: it's drawn flat).
var _view: SlimeView = null  # Draws _jelly.

var _game: KidGame = null  # The toy game it's playing.
var _game_cd := 3.0  # Seconds of just hopping about before it looks for one.
var _feet_prev := INF  # Where its feet were last frame (y).
var _hide_t := 0.0  # Seconds left hiding (hide()).
var _hide_top := Callable()  # x -> the top of what it's hiding in (window y).
var _hide_bits: Array = []  # Colors of the bits stuck round it.
var _hide_pop := Callable()
var _peek_t := 0.0
var _drops := 0  # Raindrops on it since it was last dry.
var _dry_t := 99.0  # Seconds since the last one.
var _shake := 0.0  # Seconds left of shaking off the rain.
var _whee := 0.0  # Seconds left of its mouth open with glee.
var _spin := 0.0  # A somersault's progress (flat), 0-1; 0 none.
var _spin_dir := 1.0

var _host: Slimeling = null  # The slimeling it's merged into (it's a guest).
var _in_big := false  # Merged into the big slime.
var _guests: Array[Slimeling] = []  # Slimelings merged into it.
var _merge_t := 0.0  # Seconds until it splits apart (a host, or in the big slime).
var _merge_cd := 0.0  # Seconds before it can merge again.
var _grow := 1.0  # Each lobe's size: eases toward 1 + GROW_PER per guest.
var _lineup: Array[Slimeling] = []  # Merged: every slimeling in it (itself too), left to right.
var _fused_t := 0.0  # Seconds since the last one merged in.
var _inside_t := 0.0  # Seconds inside the big slime.
var _came_from := 0.0  # Inside the big slime: the side it came in by (-1 left)...
var _exit_side := 1.0  # ...and the one it'll pop out of.


func _init() -> void:
	kind = "slimeling"
	lifetime = INF  # Goes home instead.
	play_limit = INF
	z_index = 1  # On top of the toys it climbs on.
	_hop_t = randf_range(0.4, 1.0)
	_game_cd = randf_range(1.5, 4.0)
	_face = -1.0 if randf() < 0.5 else 1.0


func send_away() -> void:
	_going_home = true


## Gone at once (its slime was swapped for another: only the slime that's
## out has its slimelings out).
func leave_now() -> void:
	_end_game()
	carrier = Callable()
	queue_free()


func is_busy() -> bool:
	return true


func reach() -> float:
	return _half_w()


func tick(delta: float) -> void:
	_dizzy = maxf(0.0, _dizzy - delta)
	_blink = maxf(0.0, _blink - delta)
	_whee = maxf(0.0, _whee - delta)
	_blink_t -= delta
	if _blink_t <= 0.0:
		_blink = 0.12
		_blink_t = randf_range(1.5, 4.0)
	# The jelly springs back after a squash.
	_sq_v += (-260.0 * _sq - 9.0 * _sq_v) * delta
	_sq = clampf(_sq + _sq_v * delta, -0.45, 0.5)
	if in_3d != (_jelly != null):
		_go_3d(in_3d)
	_merge_cd = maxf(0.0, _merge_cd - delta)
	_grow = lerpf(_grow, 1.0 + GROW_PER * _guests.size(), 1.0 - exp(-8.0 * delta))
	if not held:
		home_in -= delta
		if home_in <= 0.0 and _guests.is_empty():
			_going_home = true
		if _tick_inside(delta):
			return
		_keep_playing(delta)
		_tick_merged(delta)
	if _jelly != null:
		_tick_3d(delta)
		_after_move()
		return
	if held:
		return
	var r := _radius()
	if carrier.is_valid():
		position = carrier.call()  # Sitting on a seat.
		vel = Vector2.ZERO
		_grounded = true
		_after_move()
		return
	var fy := _ground_y()
	vel.y += GRAVITY * delta
	position += vel * delta
	var was := _grounded
	_grounded = false
	if position.y + r >= fy:
		position.y = fy - r
		if not was and vel.y > 40.0 * ui and _land(Vector2(position.x, fy), vel.y):
			_squash(0.35)  # Took off again (a trampoline).
		else:
			var hard := vel.y > 260.0 * ui
			if hard:
				_squash(clampf(vel.y / (1400.0 * ui), 0.15, 0.5))
				if vel.y > 1300.0 * ui:
					_dizzy = 1.6  # Thrown down hard.
			elif not was:
				_squash(0.2)
			if hard and fy >= world.end.y - 0.5:
				vel.y = -vel.y * BOUNCE  # Bounces on the floor (it just lands on a toy).
				vel.x *= 0.7
			else:
				vel = Vector2.ZERO
				_grounded = true
			_spin = 0.0
	var hw := _half_w()
	if position.x - hw < world.position.x:
		position.x = world.position.x + hw
		vel.x = absf(vel.x) * BOUNCE
	elif position.x + hw > world.end.x:
		position.x = world.end.x - hw
		vel.x = -absf(vel.x) * BOUNCE
	if position.y - r < world.position.y:
		position.y = world.position.y + r
		vel.y = absf(vel.y) * BOUNCE
	_meet_big_slime()
	if is_queued_for_deletion() or merged_in():
		return
	_after_move()
	if _grounded and _ready_to_hop():
		_hop_t -= delta
		if _hop_t <= 0.0:
			_next_move()


## Whether it may hop off on its own now.
func _ready_to_hop() -> bool:
	return _dizzy <= 0.0 and _hide_t <= 0.0 and _shake <= 0.0 and not carrier.is_valid() and _guests.is_empty()


## Bounces off the big slime, or merges into it: for a while when it slams
## into it, for good on its way home.
func _meet_big_slime() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var info := slime_body()
	var box: Rect2 = info[0]
	if not box.has_area():
		return
	var moved := [position]
	var n := push_out_of(box, position, _radius(), moved)
	if n == Vector2.ZERO:
		return
	if _going_home:
		_end_game()
		carrier = Callable()
		happened.emit(&"merge", position, 1.0)
		queue_free()
		return
	if carrier.is_valid():
		return  # Sitting tight.
	var rel := vel - (info[1] as Vector2)
	var into := rel.dot(n)
	if -into >= MERGE_SPEED * ui and can_merge() and _guests.is_empty():
		_swallowed(box)  # Splosh! Swallowed up.
		happened.emit(&"merge_in", position, 1.0)
		return
	if _jelly != null:
		_jelly.shift(moved[0] - position)
		_from_jelly()
		if into < 0.0:
			_jelly.soft.add_velocity(_to_world(-n * into * 1.6))  # Boing.
			_jelly.bump(position - n * _radius(), -into)
		return
	position = moved[0]
	if into < 0.0:
		vel -= n * into * 1.6  # Boing.
		_squash(0.25)


## A hop about (or, going home, toward the big slime).
func _hop() -> void:
	var px := sqrt(ui)
	var dir := _face
	var v := Vector2.ZERO
	var info := slime_body()
	var box: Rect2 = info[0]
	if _going_home and box.has_area():
		dir = signf(box.get_center().x - position.x)
		var dx := absf(box.get_center().x - position.x)
		v = Vector2(dir * clampf(dx * 1.6, 120.0, 380.0), -randf_range(420.0, 560.0)) * px
		_hop_t = randf_range(0.15, 0.35)
	else:
		if randf() < 0.35:
			dir = -dir
		var room := 90.0 * ui
		if position.x < world.position.x + room:
			dir = 1.0
		elif position.x > world.end.x - room:
			dir = -1.0
		if randf() < 0.2:
			v = Vector2(0.0, -randf_range(420.0, 600.0)) * px  # A happy bounce on the spot.
		else:
			v = Vector2(dir * randf_range(70.0, 220.0), -randf_range(300.0, 480.0)) * px
		_hop_t = randf_range(0.5, 1.6)
	_face = dir
	launch(v)


# ---------------------------------------------------------------- Moves (for games)


## Jumps with velocity `v` (window pixels/second, y down).
func launch(v: Vector2) -> void:
	if absf(v.x) > 20.0:
		_face = signf(v.x)
	if _jelly != null:
		_jelly.launch(Vector2(v.x - _jelly.soft.com_vel.x, v.y))  # Springs up out of its crouch by itself.
		return
	vel = v
	_grounded = false
	_squash(-0.3)


## A hop toward `x` on the floor (kept inside the play area): a small one
## when it's close.
func hop_to(x: float) -> void:
	var dx := _inside(x) - position.x
	var v := Vector2(clampf(dx * 1.8, -360.0, 360.0), -randf_range(330.0, 450.0)) * sqrt(ui)
	if absf(dx) < 40.0 * ui:
		v.y *= 0.75
	launch(v)
	wait(randf_range(0.15, 0.35))


## Whether it's within `slack` pixels of `x`, or as near as it can get (`x`
## past a wall).
func near(x: float, slack: float) -> bool:
	return absf(position.x - _inside(x)) < slack


## A leap that comes down with its feet on `to` (its x kept inside the play
## area), rising `rise` pixels above the higher of where it is and where
## it's going.
func leap_onto(to: Vector2, rise: float) -> void:
	var g := GRAVITY if _jelly == null else JELLY_GRAVITY
	var feet_y := feet()
	var top := minf(feet_y, to.y) - rise
	var vy := sqrt(2.0 * g * (feet_y - top))
	var flight := vy / g + sqrt(2.0 * maxf(to.y - top, 0.0) / g)
	launch(Vector2(clampf((_inside(to.x) - position.x) / flight, -800.0, 800.0), -vy))


## A somersault in the air, `dir` 1 clockwise.
func flip(dir: float) -> void:
	if _jelly != null:
		_jelly.flip(dir)
	else:
		_spin = 0.001
		_spin_dir = dir


## Its next hop in `secs` (a game's next_move() calls it, or it's soon).
func wait(secs: float) -> void:
	_hop_t = secs


## Looks toward `dir` (-1 left, 1 right).
func look(dir: float) -> void:
	if dir != 0.0:
		_face = signf(dir)


## Mouth open with glee, eyes ^ ^, for `secs`.
func cheer(secs: float) -> void:
	_whee = maxf(_whee, secs)


## A squash (+) or stretch (-), as when it lands or springs up.
func squash(amount: float) -> void:
	_squash(amount)
	if _jelly != null:
		_jelly.soft.squeeze(amount * 6.0)


## Where its feet are (window y).
func feet() -> float:
	return position.y + _radius()


func on_ground() -> bool:
	return _jelly.grounded if _jelly != null else _grounded


## Hides in something for `secs`: `top` (x -> window y) gives the top of
## whatever covers it (a leaf pile), and just its eyes and the top of its
## head peek out over it, with bits in `bits` colors stuck round it. Then it
## pops out, calling `on_pop` (with where it was) first.
func hide_in(top: Callable, secs: float, bits: Array, on_pop: Callable) -> void:
	_hide_top = top
	_hide_t = secs
	_hide_bits = bits
	_hide_pop = on_pop
	_peek_t = 0.4
	vel = Vector2.ZERO
	_spin = 0.0


func hiding() -> bool:
	return _hide_t > 0.0


## Seconds since a raindrop last landed on it.
func dry_for() -> float:
	return _dry_t


## Thrown off a seat (Seesaw.slam()). Wheee!
func fling(v: Vector2) -> void:
	carrier = Callable()
	_end_game()
	_game_cd = randf_range(1.0, 3.0)
	launch(v)
	flip(signf(v.x) if v.x != 0.0 else 1.0)
	cheer(1.4)
	wait(0.4)


## `x`, kept where it fits between the walls.
func _inside(x: float) -> float:
	var r := _half_w()
	return clampf(x, world.position.x + r, maxf(world.position.x + r, world.end.x - r))


# ---------------------------------------------------------------- Playing


func _box() -> Toybox:
	return get_parent() as Toybox


## How high (y) the ground is under it: the floor, a toy's top it's on or
## coming down onto (Toy.surface_at()), or the seat it's sitting on.
func _ground_y() -> float:
	if carrier.is_valid():
		return (carrier.call() as Vector2).y + _radius()
	var box := _box()
	if box == null:
		return world.end.y
	return minf(world.end.y, box.surface_at(position.x, _feet_prev - 4.0 * ui, self))


## Its feet came down at `at`, falling at `speed`: the toys there hear of it
## (Toy.landed_on()), then its game. Returns true if it took off again.
func _land(at: Vector2, speed: float) -> bool:
	var box := _box()
	if box == null or held:
		return false
	var bounce := box.landed_on(at, speed * LANDING / sqrt(ui), self)
	if _game != null:
		bounce = _game.landed(at, speed, bounce)
	if bounce == Vector2.ZERO:
		return false
	launch(bounce)
	return true


## Pops back up out of hiding.
func _pop_out() -> void:
	_hide_t = 0.0
	if _hide_pop.is_valid():
		_hide_pop.call(Vector2(position.x, world.end.y))
	_hide_pop = Callable()
	_hide_top = Callable()
	launch(Vector2(randf_range(-60.0, 60.0), -randf_range(560.0, 680.0)) * sqrt(ui))
	cheer(0.8)


func rained_on(_at: Vector2, _cloud: Toy) -> void:
	_drops += 1
	_dry_t = 0.0
	if mouth_open and _drops % 5 == 0:
		squash(0.15)  # Gulp.


## Runs its game, hiding and shaking off the rain.
func _keep_playing(delta: float) -> void:
	_game_cd = maxf(0.0, _game_cd - delta)
	mouth_open = false
	if _game != null:
		_game.time_left -= delta
		if _going_home or _game.time_left <= 0.0 or not _game.ok():
			_end_game()
		else:
			_game.tick(delta)
	if _hide_t > 0.0:
		_hide_t -= delta
		_peek_t -= delta
		if _peek_t <= 0.0:
			_face = -_face  # Peeking about.
			_peek_t = randf_range(0.4, 0.9)
		if _hide_t <= 0.0 or _going_home:
			_pop_out()
	_dry_t += delta
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		if _shake < 0.4 and _shake + delta >= 0.4:
			happened.emit(&"splash", position + Vector2(0.0, -_radius() * 0.3), 1.5)
	elif _drops >= 5 and _dry_t > 0.8 and on_ground():
		_drops = 0
		_shake = 0.8  # Shakes itself dry.
		happened.emit(&"splash", position + Vector2(0.0, -_radius() * 0.3), 2.0)
	if _spin > 0.0:
		_spin = minf(_spin + delta / SPIN_TIME, 1.0)
		if _spin >= 1.0:
			_spin = 0.0
	rotation = _spin * TAU * _spin_dir if _jelly == null else 0.0


## After it moved: remembers where its feet were.
func _after_move() -> void:
	_feet_prev = INF if is_queued_for_deletion() or held else feet()


func _end_game() -> void:
	if _game == null:
		return
	var g := _game
	_game = null
	_game_cd = randf_range(2.0, 5.0)
	g.ended()


## Picks a game one of the toys that are out offers (Toy.kid_game()), or
## none (it just hops about).
func _choose() -> void:
	var box := _box()
	if box == null:
		return
	var games: Array[KidGame] = []
	var weights: Array[float] = []
	var total := JUST_HOP
	for t: Toy in box.get_children():
		if t == self or t.gone or t.held or t.is_queued_for_deletion():
			continue
		var g := t.kid_game(self)
		var w := g.weight() if g != null else 0.0
		if w > 0.0:
			games.append(g)
			weights.append(w)
			total += w
	var pick := randf() * total
	for i in games.size():
		pick -= weights[i]
		if pick < 0.0:
			_game = games[i]
			_game.time_left = GAME_TIME
			return
	_game_cd = randf_range(2.0, 4.0)


## Its next hop: its game's, or about.
func _next_move() -> void:
	if _going_home:
		_hop()
		return
	if _game == null and _game_cd <= 0.0:
		_choose()
	if _game == null:
		_hop()
		return
	wait(randf_range(0.2, 0.4))
	_game.next_move()


## A squash (+) or stretch (-) of the flat drawing.
func _squash(amount: float) -> void:
	_sq_v += amount * 14.0
	_sq = clampf(_sq + amount * 0.5, -0.45, 0.5)


func grab(at: Vector2) -> void:
	vel = Vector2.ZERO
	carrier = Callable()  # Off the seat.
	_end_game()
	_hide_t = 0.0
	_hide_pop = Callable()
	_hide_top = Callable()
	_spin = 0.0
	rotation = 0.0
	_squash(-0.2)
	super(at)
	if _jelly != null:
		_jelly.grab(at)


func drag_to(mouse: Vector2, mouse_vel: Vector2, delta: float) -> void:
	if _jelly != null:
		_jelly.drag_to(mouse)  # It dangles from your cursor.
		touched(true)
	else:
		super(mouse, mouse_vel, delta)
		_sq = lerpf(_sq, clampf(-mouse_vel.length() / 3000.0, -0.35, 0.0), 1.0 - exp(-8.0 * delta))
	if absf(mouse_vel.x) > 50.0:
		_face = signf(mouse_vel.x)


func release(mouse_vel: Vector2) -> void:
	vel = mouse_vel.limit_length(2400.0)
	home_in = maxf(home_in, 6.0)  # Again! Again!
	if _jelly != null:
		_jelly.release(vel)
	super(mouse_vel)


# ---------------------------------------------------------------- Merging


## Its size: the radius (window pixels) of it, or of each of its lobes while
## others are merged into it (a little bigger then).
func _radius() -> float:
	return RADIUS * ui * _grow


## How far it reaches to either side of `position` (window pixels): its
## radius, or, merged, out to the edges of its end lobes.
func _half_w() -> float:
	if _lineup.size() < 2:
		return _radius()
	return _radius() * (1.0 + (_lineup.size() - 1) * _spread())


## How far apart its lobes are, merged, in lobe widths: 1 just touching (as
## they meet, and as they pull apart to split), FUSED squished together.
func _spread() -> float:
	var fused := lerpf(1.0, FUSED, smoothstep(0.0, FUSE_TIME, _fused_t))
	return lerpf(fused, 1.0, smoothstep(0.0, 1.0, _strain()))


## Where the middle of each of its lobes is, left to right (x from
## `position`, window pixels): just [0] when it's on its own.
func _lobe_x() -> PackedFloat32Array:
	var n := maxi(_lineup.size(), 1)
	var gap := 2.0 * _spread() * _radius()
	var out := PackedFloat32Array()
	for i in n:
		out.append((i - (n - 1) * 0.5) * gap)
	return out


## Which way the face on lobe `i` of `n` looks: at its neighbors, once the
## cheering's over (0: straight ahead).
func _lobe_look(i: int, n: int) -> float:
	if n < 2 or _fused_t < CHEER_TIME:
		return 0.0
	if i == 0:
		return 1.0
	if i == n - 1:
		return -1.0
	return signf(sin(_age * 1.3 + 0.5))  # The middle one looks from one to the other.


## Which cheeks lobe `i` of `n` shows (left, right): not the ones squished
## against its neighbors.
static func _cheeks(i: int, n: int) -> Vector2:
	return Vector2(0.0 if i > 0 else 1.0, 0.0 if i < n - 1 else 1.0)


## Whether it's merged into another slime just now (hidden inside it).
func merged_in() -> bool:
	return _host != null or _in_big


## Whether it's inside the big slime just now.
func in_big_slime() -> bool:
	return _in_big


## Inside the big slime: seconds it has been in there, seconds until it pops
## out, and the sides it came in from and will pop out of (-1 left).
func inside_for() -> float:
	return _inside_t


func inside_left() -> float:
	return _merge_t


func came_from() -> float:
	return _came_from


func leaves_by() -> float:
	return _exit_side


## Whether it's free to merge with a slime it bumps into.
func can_merge() -> bool:
	return not held and not gone and not is_queued_for_deletion() and not merged_in() and not _going_home \
		and _hide_t <= 0.0 and not carrier.is_valid() and _merge_cd <= 0.0


## Two slimelings bumping together hard merge (ToyPhysics): the one with
## more in it already (or else the slower one) takes the other in.
func meets(other: Toy, speed: float) -> bool:
	var kid := other as Slimeling
	if kid == null or speed < MERGE_SPEED * ui or not can_merge() or not kid.can_merge():
		return false
	if 2 + _guests.size() + kid._guests.size() > MERGE_MOST:
		return false
	var host := self
	var guest := kid
	if kid._guests.size() > _guests.size() or (kid._guests.size() == _guests.size() and kid.vel.length() < vel.length()):
		host = kid
		guest = self
	host._take_in(guest)
	return true


## Takes `kid` (and any slimelings in it) in: one blob, a lobe for each of
## them side by side the way they met, moving on with their momentum. The
## lobes squish together (_spread()), and it cheers.
func _take_in(kid: Slimeling) -> void:
	var mine: Array[Slimeling] = []
	mine.assign(_lineup if not _lineup.is_empty() else [self])
	var theirs: Array[Slimeling] = []
	theirs.assign(kid._lineup if not kid._lineup.is_empty() else [kid])
	var nm := float(mine.size())
	var nt := float(theirs.size())
	var v := (vel * nm + kid.vel * nt) / (nm + nt)
	var at := (position + kid.position) * 0.5
	var mid_x := (position.x * nm + kid.position.x * nt) / (nm + nt)
	_lineup.assign(theirs + mine if kid.position.x < position.x else mine + theirs)
	for g in kid._guests:
		g._host = self
		_guests.append(g)
	kid._guests.clear()
	kid._become_guest(self)
	_guests.append(kid)
	_end_game()
	_merge_t = randf_range(MERGE_TIME.x, MERGE_TIME.y)
	_fused_t = 0.0
	home_in = maxf(home_in, kid.home_in)
	# Its middle goes between where they were, so each lobe starts about
	# where its slimeling was.
	var dx := _inside(mid_x) - position.x
	if _jelly != null:
		_jelly.shift(Vector2(dx, 0.0))
		_jelly.cube = 1.0
		_jelly.soft.morph = 1.0
		_lobe_up()
		_jelly.soft.snap_to_shape()
		_jelly.soft.add_velocity(_to_world(v - vel))
		_from_jelly()
	else:
		position.x += dx
	vel = v
	_grounded = false
	squash(0.25)
	for m in _lineup:
		m.cheer(CHEER_TIME)
	happened.emit(&"kid_merge", at, 1.0)


## Merged into `host` (null: the big slime): hidden inside it.
func _become_guest(host: Slimeling) -> void:
	_end_game()
	_host = host
	_in_big = host == null
	_lineup.clear()
	_inside_t = 0.0
	carrier = Callable()
	vel = Vector2.ZERO
	_spin = 0.0
	rotation = 0.0
	mouth_open = false
	_grow = 1.0
	visible = false


## One frame merged into something: it rides along inside. Returns true if
## it's still in there (or gone for good).
func _tick_inside(delta: float) -> bool:
	if _host != null:
		if is_instance_valid(_host) and not _host.is_queued_for_deletion() and _host._guests.has(self):
			position = _host.position
			return true
		_host = null  # Its host went away without it: out it pops.
		_pop_out_at(Vector2(_inside(position.x), feet()), -1.0 if randf() < 0.5 else 1.0)
		return false
	if not _in_big:
		return false
	_inside_t += delta
	var box: Rect2 = slime_body()[0]
	if box.has_area():
		position = box.get_center()
	if _going_home:
		_in_big = false
		happened.emit(&"merge", position, 1.0)  # Home for good.
		queue_free()
		return true
	_merge_t -= delta
	if _merge_t > 0.0 or not box.has_area():
		return true
	# Pops back out of the side it has drifted to.
	_in_big = false
	var c := box.get_center()
	var edge := Vector2(c.x + _exit_side * box.size.x * 0.5, box.end.y)
	_pop_out_at(Vector2(_inside(edge.x + _exit_side * _radius() * 0.6), edge.y), _exit_side)
	happened.emit(&"merge_out", edge + Vector2(0.0, -box.size.y * 0.4), _exit_side)
	return false


## Into the big slime (which it hit at `box`): it'll pop out of the roomier
## side mostly.
func _swallowed(box: Rect2) -> void:
	var c := box.get_center()
	_came_from = -1.0 if position.x < c.x else 1.0
	_exit_side = -1.0 if c.x - world.position.x > world.end.x - c.x else 1.0
	if randf() < 0.3:
		_exit_side = -_exit_side
	_become_guest(null)
	_merge_t = randf_range(MERGE_TIME.x, MERGE_TIME.y)
	cheer(1.2)


## A host's frame: splits up once its time's up (not while you hold it).
func _tick_merged(delta: float) -> void:
	if _guests.is_empty():
		return
	_fused_t += delta
	_merge_t -= delta
	if _merge_t <= 0.0 or _going_home:
		_split_up()


## How hard it's straining to split (0-1), over its last STRAIN_TIME.
func _strain() -> float:
	return clampf(1.0 - _merge_t / STRAIN_TIME, 0.0, 1.0) if not _guests.is_empty() else 0.0


## Pop! Each slimeling comes back out of its own lobe, the end ones hopping
## off outward (the middle one of three straight up).
func _split_up() -> void:
	var xs := _lobe_x()
	var line: Array[Slimeling] = _lineup.duplicate()
	var base := Vector2(position.x, feet())
	_guests.clear()
	_lineup.clear()
	var mid := (line.size() - 1) * 0.5
	var my_side := 0.0
	var my_x := 0.0
	for i in line.size():
		var m := line[i]
		var side := signf(i - mid)
		if m == self:
			my_side = side
			my_x = xs[i]
			continue
		if not is_instance_valid(m) or m.is_queued_for_deletion():
			continue
		m._host = null
		m._pop_out_at(Vector2(m._inside(base.x + xs[i]), base.y), side)
	_merge_cd = MERGE_REST
	_end_game()
	_grow = 1.0
	if _jelly != null:
		_jelly.cube = 0.0
		_jelly.place(Vector2(base.x + my_x, base.y), _jelly_size())  # Back in its own shape.
		_view.set_lobes(1, 1.0, _jelly.rc)
		_from_jelly()
	else:
		position.x = base.x + my_x
		position.y = base.y - _radius()
	position.x = _inside(position.x)
	launch(Vector2(my_side * randf_range(140.0, 220.0), -randf_range(360.0, 440.0)) * sqrt(ui))
	cheer(0.8)
	wait(randf_range(0.6, 1.0))
	happened.emit(&"kid_split", base + Vector2(0.0, -_radius()), 1.0)


## Out again, feet at `at`, hopping off toward `side` (0: straight up): wheee!
func _pop_out_at(at: Vector2, side: float) -> void:
	_in_big = false
	visible = true
	_grow = 1.0
	_lineup.clear()
	if _jelly != null:
		_jelly.cube = 0.0
		_jelly.place(at, _jelly_size())  # Fresh, in its own shape.
		_from_jelly()
	else:
		position = Vector2(at.x, at.y - _radius())
	if _view != null:
		_view.set_lobes(1, 1.0, 0.0)
	vel = Vector2.ZERO
	_merge_cd = MERGE_REST
	_game_cd = maxf(_game_cd, randf_range(1.0, 2.5))
	launch(Vector2(side * randf_range(200.0, 300.0), -randf_range(420.0, 520.0)) * sqrt(ui))
	if side != 0.0:
		flip(side)
	cheer(1.0)
	wait(randf_range(0.5, 0.9))
	_after_move()


## 3D, merged: the jelly becomes its lobes (SlimeShape.to_lobes()) at their
## spread now, drawn (SlimeView.set_lobes()) and held (its morph) that way.
func _lobe_up() -> void:
	var n := _lineup.size()
	var s := _spread()
	_jelly.cube = 1.0
	_jelly.cube_goal = 1.0
	_jelly.soft.morph = 1.0
	_jelly.soft.set_morph_shape(SlimeShape.lobe_points(_jelly.soft.rest, n, s, _jelly.rc))
	_view.set_lobes(n, s, _jelly.rc)


# ---------------------------------------------------------------- Other toys


func solids() -> Array[ToyPhysics.Solid]:
	if merged_in():
		return []
	var out: Array[ToyPhysics.Solid] = []
	for x in _lobe_x():
		out.append(_solid(position + Vector2(x, 0.0), _radius() * 0.95, vel, 0.6, 0.3))  # Squishy: hardly bounces.
	return out


func bumped(_s: ToyPhysics.Solid, dv: Vector2, push: Vector2, speed: float) -> void:
	if held:
		return
	if _jelly == null:
		vel += dv
		position += push
		if speed > 150.0 * ui:
			_squash(clampf(speed / 2000.0, 0.1, 0.35))
		return
	_jelly.soft.add_velocity(_to_world(dv))
	_jelly.shift(push)
	if speed > 150.0 * ui:
		var from := (push if push != Vector2.ZERO else dv).normalized()
		_jelly.bump(position - from * _radius(), speed)  # The jelly dents in there.
	_from_jelly()


func catches_rain() -> bool:
	return not held and _hide_t <= 0.0 and not merged_in()


func hit(p: Vector2, slop: float) -> bool:
	return not merged_in() and super(p, slop)


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if not merged_in():
		super(out)


func shifted(offset: Vector2) -> void:
	if _jelly != null:
		_jelly.shift(offset)
		_from_jelly()


# ---------------------------------------------------------------- 3D


## Turns it into a 3D jelly (`on`) or back into a flat drawing, where it is,
## keeping its motion.
func _go_3d(on: bool) -> void:
	if not on:
		vel = Vector2(_jelly.soft.com_vel.x, -_jelly.soft.com_vel.y)
		_view.queue_free()
		_view = null
		_jelly = null
		return
	var b := SlimeBody.new()
	b.world = world
	b.soft.stiffness_hz = JELLY_HZ
	b.setup()  # Works out where its middle is (`rc`), which the face is placed from.
	b.place(position + Vector2(0.0, _radius()), _jelly_size())
	b.soft.add_velocity(_to_world(vel))
	b.landed.connect(_on_landed)
	if held:
		b.grab(position)
	_jelly = b
	_view = SlimeView.new()
	_view.quality = RenderQuality.preset(RenderQuality.LOW)  # It's tiny: the coarser mesh is plenty.
	_view.z_index = 0  # In among the other toys, like the flat one.
	add_child(_view)
	_view.setup(b.soft)
	_view.face_canvas.draw.connect(_draw_face_skin)
	_view.no_belly()
	_from_jelly()


func _tick_3d(delta: float) -> void:
	var b := _jelly
	# Its floor: the floor, or the toy's top or the seat it's on.
	b.world = Rect2(world.position, Vector2(world.size.x, _ground_y() - world.position.y)) if not held else world
	b.px = _jelly_size()
	b.reset_goals()
	if _shake > 0.0:
		b.lean_goal = sin(_age * 42.0) * 0.3 * minf(_shake / 0.3, 1.0)  # Shaking off the rain.
	if mouth_open:
		b.squash_goal = 1.06 + sin(_age * 9.0) * 0.03  # Stretching up for the drops.
	var yaw := _face * LOOK_YAW
	if not _lineup.is_empty():
		# One blob with a lobe for each of them (_lobe_up()): jiggling,
		# then straining to split.
		var strain := _strain()
		b.squash_goal = 0.97 + sin(_age * 7.0) * 0.03 - strain * 0.06
		b.lean_goal = sin(_age * 30.0) * 0.12 * strain
		_lobe_up()
		yaw = 0.0  # Facing you, side by side.
	b.shape(delta, held, yaw)
	b.step(delta, held)
	_from_jelly()
	if not held:
		if carrier.is_valid():
			var seat: Vector2 = carrier.call()
			b.shift(Vector2((seat.x - position.x) * minf(1.0, 15.0 * delta), 0.0))  # Stays on the seat.
			_from_jelly()
		_meet_big_slime()
		if merged_in():
			return
		if _jelly != null and b.grounded and _ready_to_hop():
			_hop_t -= delta
			if _hop_t <= 0.0:
				_next_move()
	if _jelly == null or is_queued_for_deletion():
		return
	var col: Color = tint.call() if tint.is_valid() else Color(0.37, 0.84, 0.63)
	_view.modulate.a = alpha()
	_view.visible = _hide_t <= 0.0  # Hiding: the flat peek drawing shows instead.
	_view.show_body(b, col)


## Its size in pixels per rest unit of the slime's shape: as wide as the flat
## one. It pops out small, overshoots and settles.
func _jelly_size() -> float:
	var pop := minf(_age * 5.0, 1.0)
	return _radius() / SlimeBody.HALF_W * (0.3 + 0.7 * pop + sin(pop * PI) * 0.25)


## Keeps `position` (the middle of the flat one, RADIUS above its feet) and
## `vel` up to date with the jelly, for the hand and everyone else.
func _from_jelly() -> void:
	var s := _jelly.soft
	position = Vector2(s.com.x, _jelly.feet.y - _radius())
	vel = Vector2(s.com_vel.x, -s.com_vel.y)


func _on_landed(fall_speed: float) -> void:
	if held:
		return
	var at := Vector2(position.x, _jelly.feet.y)
	if _land(at, fall_speed):
		return  # Took off again (a trampoline).
	if fall_speed > 1300.0 * ui:
		_dizzy = 1.6  # Thrown down hard.
	if fall_speed > 500.0 * ui and _hide_t <= 0.0 and at.y >= world.end.y - 0.5:
		_jelly.bounce(fall_speed * 0.22)  # Boing (on the floor; it just lands on a toy).


static func _to_world(v: Vector2) -> Vector3:
	return Vector3(v.x, -v.y, 0.0)


## Paints its face onto the 3D body's face skin (slime_view.gd), in skin
## pixels: the same face as the flat one. Merged, a face on each lobe, each
## the size of its own (the skin is stretched sideways with the blob, so each
## face is drawn squeezed to come out round).
func _draw_face_skin() -> void:
	if _jelly == null:
		return
	var ci := _view.face_canvas
	var k := _view.skin_scale
	var eye_y := EYE_HEIGHT * SlimeBody.HEIGHT - _jelly.rc
	if _lineup.is_empty():
		_draw_face(ci, _view.skin_point(Vector2(0.0, eye_y)), SlimeBody.HALF_W * k, 1.0, 1.0)
		return
	var n := _lineup.size()
	var sp := _spread()
	var wide := 1.0 + (n - 1) * sp
	var effort := _strain() > 0.0
	for i in n:
		var lx := (i - (n - 1) * 0.5) * 2.0 * sp * SlimeBody.HALF_W
		var mid := _view.skin_point(Vector2(lx / wide, eye_y))
		ci.draw_set_transform(Vector2(mid.x * (1.0 - 1.0 / wide), 0.0), 0.0, Vector2(1.0 / wide, 1.0))
		_draw_face(ci, mid, SlimeBody.HALF_W * k * 0.92, 1.0, 1.0, false, _lobe_look(i, n), effort, _lineup[i], _cheeks(i, n))
	ci.draw_set_transform(Vector2.ZERO)


## Draws it small at `at` on `ci` (`r` its radius in `ci`'s pixels), seen
## through the jelly of the big slime it's inside, looking where it's going.
func draw_small(ci: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	ci.draw_set_transform(at)
	var h := 1.45 * r
	var pts := _dome(r, 1.0, h)
	ci.draw_colored_polygon(pts, Color(col.lightened(0.25), 0.9))
	ci.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(col.darkened(0.5), 0.9), maxf(1.0, r * 0.09), true)
	ci.draw_colored_polygon(Shapes.ellipse(Vector2(-r * 0.4, r - h + r * 0.38), r * 0.26, r * 0.15, -0.5, 10), Color(1, 1, 1, 0.6))
	var look := _exit_side if _merge_t < 1.2 else (_came_from * -1.0 if _inside_t < 0.6 else 0.0)
	_draw_face(ci, Vector2(look * r * 0.12, r - h * 0.42), r, 1.0, 1.0, false, look)
	ci.draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- Drawing


func _draw() -> void:
	if _jelly != null and _hide_t <= 0.0:
		return  # It's 3D: _view draws it.
	var a := alpha()
	var col: Color = tint.call() if tint.is_valid() else Color(0.37, 0.84, 0.63)
	var pop := minf(_age * 5.0, 1.0)
	var r := _radius() * (0.3 + 0.7 * pop + sin(pop * PI) * 0.25)
	var sy := 1.0 - _sq
	var sx := 1.0 / sqrt(maxf(sy, 0.3))
	if _hide_t > 0.0:
		_draw_peek(col, r, a)
		return
	if not _lineup.is_empty():
		_draw_merged(col, r, sx, sy, a)
		return
	if _shake > 0.0:
		draw_set_transform(Vector2(sin(_age * 42.0) * 2.5 * ui * minf(_shake / 0.3, 1.0), 0.0))
	# A gumdrop: a full, round dome on a flat bottom (its feet are r below
	# its middle), like the big slime.
	var h := 1.45 * r * sy
	var pts := _dome(r, sx, h)
	var outline := PackedVector2Array()
	var c := Vector2(0.0, r - h * 0.45)
	for p in pts:
		outline.append(c + (p - c) * (1.0 + 1.6 / maxf(r, 1.0)))
	draw_colored_polygon(outline, Color(col.darkened(0.45), 0.9 * a))
	draw_colored_polygon(pts, Color(col, a))
	var top := r - h  # Top of its head.
	draw_colored_polygon(Shapes.ellipse(Vector2(-r * 0.4 * sx, top + r * 0.38 * sy), r * 0.26 * sx, r * 0.15 * sy, -0.5, 10), Color(1, 1, 1, 0.65 * a))
	_draw_face(self, Vector2(_face * r * 0.12, r - h * 0.42), r, sx, a)
	draw_set_transform(Vector2.ZERO)


## Merged (flat): gumdrops melted together side by side, one lobe each (`r`
## a lobe's radius), with a dip between them that deepens into a neck as
## they pull apart to split; each lobe bobs on its own and has its own face.
func _draw_merged(col: Color, r: float, sx: float, sy: float, a: float) -> void:
	var xs := _lobe_x()
	var n := xs.size()
	var strain := _strain()
	var hs := PackedFloat32Array()
	for i in n:
		var bob := sin(_age * 7.0 + i * 2.1) * 0.04 + sin(_age * 30.0 + i * PI) * 0.06 * strain
		hs.append(1.45 * r * sy * (1.0 + bob - 0.06 * strain))
	var rx := r * sx
	var half := absf(xs[n - 1]) + rx
	var pts := PackedVector2Array()
	var m := 56
	for j in m + 1:
		var x := -half * cos(PI * j / m)  # Closer together near the ends, where it curves most.
		var top := SlimeShape.melted(x, xs, hs, rx)
		if j > 0 and j < m:
			top = maxf(top, 0.06 * r)  # A thin neck at the least, not two pieces.
		pts.append(Vector2(x, r - top))
	var edge := pts.duplicate()
	edge.append(pts[0])
	draw_colored_polygon(pts, Color(col, a))
	draw_polyline(edge, Color(col.darkened(0.45), 0.9 * a), maxf(1.0, 2.2 * r / RADIUS / maxf(_grow, 1.0)), true)
	var effort := strain > 0.0
	for i in n:
		var h := hs[i]
		draw_colored_polygon(Shapes.ellipse(Vector2(xs[i] - r * 0.4 * sx, r - h + r * 0.38 * sy), r * 0.26 * sx, r * 0.15 * sy, -0.5, 10), Color(1, 1, 1, 0.65 * a))
		var look := _lobe_look(i, n)
		_draw_face(self, Vector2(xs[i] + look * r * 0.1, r - h * 0.42), r * 0.92, sx, a, false, look, effort, _lineup[i], _cheeks(i, n))


## Its outline: a dome `r` wide (times `sx`) and `h` tall on a flat bottom
## `r` below its middle.
static func _dome(r: float, sx: float, h: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 22
	for i in n + 1:
		var t := PI + PI * i / n
		var cx := cos(t)
		var cy := sin(t)
		pts.append(Vector2(signf(cx) * pow(absf(cx), 0.8) * r * sx, r - pow(absf(cy), 1.2) * h))
	return pts


## Hiding (hide_in()): just the top of its head and its eyes peek out over
## what it's hiding in, with a few bits of it stuck on.
func _draw_peek(col: Color, r: float, a: float) -> void:
	var top := world.end.y - 12.0 * ui
	if _hide_top.is_valid():
		top = _hide_top.call(position.x)
	var surface := top - position.y  # The top of what covers it, here.
	var h := 1.45 * r
	var dy := surface - 0.95 * r - (r - h)  # Sunk so its eyes are just above the leaves.
	var pts := _dome(r, 1.0, h)
	for i in pts.size():
		pts[i].y += dy
	var above := PackedVector2Array([Vector2(-3.0 * r, surface - 3.0 * r), Vector2(3.0 * r, surface - 3.0 * r), Vector2(3.0 * r, surface), Vector2(-3.0 * r, surface)])
	for part in Geometry2D.intersect_polygons(pts, above):
		draw_colored_polygon(part, Color(col, a))
		draw_polyline(part + PackedVector2Array([part[0]]), Color(col.darkened(0.45), 0.9 * a), maxf(1.0, 1.4 * ui), true)
	_draw_face(self, Vector2(_face * r * 0.2, r - h * 0.42 + dy), r, 1.0, a, true)
	# Bits round it, and one on its head.
	if _hide_bits.is_empty():
		return
	var bit_at := [Vector2(-0.8, 0.05), Vector2(-0.3, 0.12), Vector2(0.35, 0.08), Vector2(0.85, 0.04), Vector2(0.1, -1.05)]
	for k in bit_at.size():
		var at: Vector2 = bit_at[k]
		var p := Vector2(at.x * r, surface + at.y * r)
		var c: Color = _hide_bits[(k * 3 + int(abs(position.x))) % _hide_bits.size()]
		draw_colored_polygon(Shapes.ellipse(p, 0.32 * r, 0.14 * r, 0.6 * (k - 2), 8), Color(c, a))


## Its face on `ci`: eyes either side of `mid`, `r` its radius (in `ci`'s
## pixels), `sx` how much it's stretched sideways, `a` its opacity. `peek`:
## only its eyes (the rest is in the leaves). `look`: which way its eyes look
## (-1 left). `effort`: squeezed-shut eyes and a wobbly mouth, straining.
## `kid`: whose face it is (merged, the others' faces are drawn on it).
## `cheeks`: how much of its left and right cheeks show.
func _draw_face(ci: CanvasItem, mid: Vector2, r: float, sx: float, a: float, peek := false, look := 0.0, effort := false, kid: Slimeling = null, cheeks := Vector2.ONE) -> void:
	var me := kid if kid != null else self
	var ink := Color(0.15, 0.12, 0.2, a)
	var up := -r * 0.08 if me.mouth_open else 0.0  # Looking up at the rain.
	var glance := Vector2(look * r * 0.045, 0.0)
	for side: float in [-1.0, 1.0]:
		var e := mid + Vector2(side * r * 0.36 * sx, 0.0)
		if me._dizzy > 0.0:
			ci.draw_arc(e, r * 0.13, _age * 9.0, _age * 9.0 + PI * 1.5, 8, ink, maxf(1.0, r * 0.08), true)
		elif effort:
			# > <
			ci.draw_polyline(PackedVector2Array([e + Vector2(side * r * 0.11, -r * 0.1), e + Vector2(-side * r * 0.09, 0.0), e + Vector2(side * r * 0.11, r * 0.1)]), ink, maxf(1.0, r * 0.09), true)
		elif held:
			ci.draw_polyline(PackedVector2Array([e + Vector2(-side * r * 0.12, -r * 0.1), e + Vector2(side * r * 0.08, 0.0), e + Vector2(-side * r * 0.12, r * 0.1)]), ink, maxf(1.0, r * 0.09), true)
		elif me._blink > 0.0:
			ci.draw_line(e + Vector2(-r * 0.1, 0.0), e + Vector2(r * 0.1, 0.0), ink, maxf(1.0, r * 0.08), true)
		elif me._whee > 0.0 and not peek:
			ci.draw_arc(e + Vector2(0.0, r * 0.05), r * 0.11, PI + 0.3, TAU - 0.3, 6, ink, maxf(1.0, r * 0.08), true)  # ^ ^
		else:
			ci.draw_circle(e + glance, r * 0.12, ink)
			ci.draw_circle(e + glance * 1.6 + Vector2(-r * 0.04, -r * 0.05 + up), r * 0.045, Color(1, 1, 1, a))
		var cheek := cheeks.x if side < 0.0 else cheeks.y
		if not peek and cheek > 0.0:
			ci.draw_circle(mid + Vector2(side * r * 0.62 * sx, r * 0.22), r * (0.14 if effort else 0.11), Color(1.0, 0.55, 0.65, (0.7 if effort else 0.5) * a * cheek))
	if peek:
		return
	if effort:
		var wig := PackedVector2Array()  # A tight, wobbly line: nnngh.
		for j in 7:
			wig.append(mid + Vector2((j / 6.0 - 0.5) * r * 0.3, r * (0.2 + (0.03 if j % 2 == 0 else -0.03))))
		ci.draw_polyline(wig, ink, maxf(1.0, r * 0.06), true)
	elif me.mouth_open or me._whee > 0.0:
		# Mouth wide open: catching raindrops, or wheee!
		var m := mid + Vector2(0.0, r * 0.24)
		ci.draw_colored_polygon(Shapes.ellipse(m, r * 0.12, r * (0.14 if me.mouth_open else 0.1), 0.0, 10), ink)
		ci.draw_colored_polygon(Shapes.ellipse(m + Vector2(0.0, r * 0.06), r * 0.07, r * 0.04, 0.0, 8), Color(1.0, 0.5, 0.6, a))
	else:
		ci.draw_arc(mid + Vector2(0.0, r * 0.16), r * 0.1, 0.2, PI - 0.2, 6, ink, maxf(1.0, r * 0.07), true)
