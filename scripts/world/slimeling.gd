class_name Slimeling
extends Toy
## A tiny slime, split off from the big one. It hops about on its own,
## bounces off the big slime, and you can pick it up and toss it (it gets a
## bit dizzy). After a couple of minutes it hops home and merges back in
## (Toy.happened "merge"). It never just fades away: tidied away, it heads
## home too.
##
## It plays with the toys that are out (`_choose`):
## - a trampoline: it bounces higher and higher, with the odd somersault;
## - a seesaw: it sits on the low end and waits for someone (the big slime or
##   another slimeling) to land on the high end, which flings it (Seesaw.rider);
##   with one already sitting, another jumps on the high end;
## - a xylophone: it hops along the bars, and each landing plays that note;
## - a leaf pile: it dives in, peeks out with just its eyes showing, then
##   pops back up in a burst of leaves;
## - a rain cloud while it rains: it sits underneath with its mouth open,
##   catching drops, and shakes itself off once it's dry.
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
## Gives up on a game after this many seconds.
const PLAN_TIME := 16.0
## A somersault (flat) takes this long.
const SPIN_TIME := 0.55

## What it's up to with the toys.
enum Plan { NONE, TRAMPOLINE, SEESAW_SIT, SEESAW_JUMP, XYLOPHONE, LEAVES, RAIN }

## Returns its color (the big slime's). Set by the slimelings activity.
var tint := Callable()
var vel := Vector2.ZERO
## Seconds until it heads home.
var home_in := 150.0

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

var _plan := Plan.NONE
var _target: Toy = null  # The toy it's playing with.
var _plan_left := 0.0  # Seconds before it gives up on it.
var _plan_cd := 3.0  # Seconds of plain hopping before it looks for a game.
var _feet_prev := INF  # Where its feet were last frame (y).
var _boings := 0  # Trampoline bounces in a row.
var _boing_max := 5
var _notes := 0  # Xylophone notes played.
var _note_max := 8
var _xdir := 1  # Which way along the xylophone it's hopping.
var _riding: Seesaw = null  # The seesaw it's sitting on.
var _ride_t := 0.0
var _diving := false  # Leaping into the leaves.
var _dives := 0
var _hide_t := 0.0  # Seconds left hiding in the leaves.
var _hide_in: Leaves = null
var _peek_t := 0.0
var _rain_off := 0.0  # Where under the cloud it sits.
var _catching := false  # Mouth open under the rain.
var _drops := 0  # Raindrops on it since it was last dry.
var _dry_t := 0.0  # Seconds since the last one.
var _shake := 0.0  # Seconds left of shaking off the rain.
var _whee := 0.0  # Seconds left of its mouth open with glee.
var _spin := 0.0  # A somersault's progress (flat), 0-1; 0 none.
var _spin_dir := 1.0


func _init() -> void:
	kind = "slimeling"
	lifetime = INF  # Goes home instead.
	play_limit = INF
	z_index = 1  # On top of the toys it climbs on.
	_hop_t = randf_range(0.4, 1.0)
	_plan_cd = randf_range(1.5, 4.0)
	_face = -1.0 if randf() < 0.5 else 1.0


func send_away() -> void:
	_going_home = true


func is_busy() -> bool:
	return true


func reach() -> float:
	return RADIUS * ui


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
	if not held:
		home_in -= delta
		if home_in <= 0.0:
			_going_home = true
		_keep_playing(delta)
	if _jelly != null:
		_tick_3d(delta)
		_after_move()
		return
	if held:
		return
	var r := RADIUS * ui
	if is_instance_valid(_riding):
		position = _riding.end_at(_riding.down) - Vector2(0.0, r)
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
		elif vel.y > 260.0 * ui:
			_squash(clampf(vel.y / (1400.0 * ui), 0.15, 0.5))
			_splash_down(Vector2(position.x, fy), vel.y * 0.6)  # Splish.
			if vel.y > 1300.0 * ui:
				_dizzy = 1.6  # Thrown down hard.
			vel.y = -vel.y * BOUNCE
			vel.x *= 0.7
			_spin = 0.0
		else:
			if not was:
				_squash(0.2)
			vel = Vector2.ZERO
			_grounded = true
			_spin = 0.0
	if position.x - r < world.position.x:
		position.x = world.position.x + r
		vel.x = absf(vel.x) * BOUNCE
	elif position.x + r > world.end.x:
		position.x = world.end.x - r
		vel.x = -absf(vel.x) * BOUNCE
	if position.y - r < world.position.y:
		position.y = world.position.y + r
		vel.y = absf(vel.y) * BOUNCE
	_meet_big_slime()
	if is_queued_for_deletion():
		return
	_after_move()
	if _grounded and _ready_to_hop():
		_hop_t -= delta
		if _hop_t <= 0.0:
			_next_move()


## Whether it may hop off on its own now.
func _ready_to_hop() -> bool:
	return _dizzy <= 0.0 and _hide_t <= 0.0 and _shake <= 0.0 and not is_instance_valid(_riding)


## Bounces off the big slime, or (on its way home) merges into it.
func _meet_big_slime() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var info := slime_body()
	var box: Rect2 = info[0]
	if not box.has_area():
		return
	var moved := [position]
	var n := push_out_of(box, position, RADIUS * ui, moved)
	if n == Vector2.ZERO:
		return
	if _going_home:
		_unseat()
		happened.emit(&"merge", position, 1.0)
		queue_free()
		return
	if is_instance_valid(_riding):
		return  # Sitting tight.
	var rel := vel - (info[1] as Vector2)
	var into := rel.dot(n)
	if _jelly != null:
		_jelly.shift(moved[0] - position)
		_from_jelly()
		if into < 0.0:
			_jelly.soft.add_velocity(_to_world(-n * into * 1.6))  # Boing.
			_jelly.bump(position - n * RADIUS * ui, -into)
		return
	position = moved[0]
	if into < 0.0:
		vel -= n * into * 1.6  # Boing.
		_squash(0.25)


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
	_launch(v)


## Jumps with velocity `v` (pixels/second, y down).
func _launch(v: Vector2) -> void:
	if absf(v.x) > 20.0:
		_face = signf(v.x)
	if _jelly != null:
		_jelly.launch(Vector2(v.x - _jelly.soft.com_vel.x, v.y))  # Springs up out of its crouch by itself.
		return
	vel = v
	_grounded = false
	_squash(-0.3)


## A hop toward `x` on the floor: a small one when it's close.
func _hop_to(x: float) -> void:
	var dx := x - position.x
	var v := Vector2(clampf(dx * 1.8, -360.0, 360.0), -randf_range(330.0, 450.0)) * sqrt(ui)
	if absf(dx) < 40.0 * ui:
		v.y *= 0.75
	_launch(v)
	_hop_t = randf_range(0.15, 0.35)


## A leap that comes down with its feet on `to`, rising `rise` pixels above
## the higher of where it is and where it's going.
func _leap(to: Vector2, rise: float) -> void:
	var g := GRAVITY if _jelly == null else JELLY_GRAVITY
	var feet := position.y + RADIUS * ui
	var top := minf(feet, to.y) - rise
	var vy := sqrt(2.0 * g * (feet - top))
	var flight := vy / g + sqrt(2.0 * maxf(to.y - top, 0.0) / g)
	_launch(Vector2(clampf((to.x - position.x) / flight, -800.0, 800.0), -vy))


## A somersault, `dir` 1 clockwise.
func _flip(dir: float) -> void:
	if _jelly != null:
		_jelly.flip(dir)
	else:
		_spin = 0.001
		_spin_dir = dir


func _box() -> Toybox:
	return get_parent() as Toybox


## How high (y) the ground is under it: the floor, or the bars of a
## xylophone or the seat of a seesaw it's on (or coming down on).
func _ground_y() -> float:
	if is_instance_valid(_riding):
		return _riding.end_at(_riding.down).y
	var fy := world.end.y
	var box := _box()
	if box == null:
		return fy
	for t in box.all("xylophone"):
		var xy := t as Xylophone
		var i := _bar_under(xy)
		if i >= 0:
			var top := xy.bar_top(i).y
			if _feet_prev <= top + 4.0 * ui:
				fy = minf(fy, top)
	return fy


## The xylophone bar under it, or -1.
func _bar_under(xy: Xylophone) -> int:
	if xy == null or xy.gone or absf(position.x - xy.position.x) > Xylophone.WIDTH * ui * 0.43 + 9.0 * ui:
		return -1
	var first := xy.bar_top(0).x
	var step := xy.bar_top(1).x - first
	return clampi(roundi((position.x - first) / step), 0, Xylophone.BARS - 1)


## Its feet came down at `at`, falling at `speed`: the toys there react.
## Returns true if it took off again (off a trampoline).
func _land(at: Vector2, speed: float) -> bool:
	var box := _box()
	if box == null or held:
		return false
	if at.y < world.end.y - 3.0 * ui:
		for t in box.all("xylophone"):
			var i := _bar_under(t as Xylophone)
			if i >= 0 and absf((t as Xylophone).bar_top(i).y - at.y) < 6.0 * ui:
				(t as Xylophone).strike(i)  # Ding!
				if _plan == Plan.XYLOPHONE:
					_notes += 1
				return false
		return false
	for t in box.all("trampoline"):
		var tr := t as Trampoline
		if not tr.held and not tr.gone and tr.is_over(at.x, 4.0 * ui):
			_boing(tr, speed)
			return true
	for t in box.all("leaves"):
		var l := t as Leaves
		if l.gone:
			continue
		if l.height_at(at.x) > 4.0 * ui and (_diving or speed > 900.0 * ui):
			_hide(l, at)
			return false
		l.stepped_on(at, speed * 0.6 / sqrt(ui))  # A little rustle.
	return false


## Bounces back up off a trampoline's mat, higher each time.
func _boing(tr: Trampoline, speed: float) -> void:
	tr.spring_under(speed / sqrt(ui))
	var px := sqrt(ui)
	if _plan == Plan.TRAMPOLINE and _target == tr:
		_boings += 1
	else:
		_boings = 1
	var done := _plan != Plan.TRAMPOLINE or _boings >= _boing_max
	var up := minf(480.0 + 120.0 * _boings, 1150.0) * px
	var vx := clampf((tr.position.x - position.x) * 1.5, -140.0, 140.0) * px + randf_range(-40.0, 40.0) * px
	if done:
		var out := signf(position.x - tr.position.x)
		if out == 0.0:
			out = _face
		vx = out * 280.0 * px  # Off it hops.
		up = 520.0 * px
		_end_plan()
	_launch(Vector2(vx, -up))
	_whee = 0.5
	if not done and _boings >= 2 and randf() < 0.4:
		_flip(1.0 if randf() < 0.5 else -1.0)


## Dives into the leaves at `at`: a rustle, and it hides there.
func _hide(l: Leaves, at: Vector2) -> void:
	_diving = false
	l.stepped_on(at, 560.0)  # They fly up a little and settle round it.
	_hide_in = l
	_hide_t = randf_range(1.8, 3.2)
	_peek_t = 0.4
	vel = Vector2.ZERO
	_spin = 0.0


## Pops back up out of the leaves: they go flying.
func _pop_out() -> void:
	var at := Vector2(position.x, world.end.y)
	_hide_t = 0.0
	if is_instance_valid(_hide_in):
		_hide_in.stepped_on(at, 950.0)
	_hide_in = null
	_launch(Vector2(randf_range(-60.0, 60.0), -randf_range(560.0, 680.0)) * sqrt(ui))
	_whee = 0.8
	_dives += 1
	if _plan == Plan.LEAVES and _dives >= 2 or randf() < 0.4:
		_end_plan()


## Lets go of the seesaw it's sitting on.
func _unseat() -> void:
	if is_instance_valid(_riding) and _riding.rider == self:
		_riding.rider = null
	_riding = null


## The seesaw it's sitting on flung it with velocity `v`. Wheee!
func fling(v: Vector2) -> void:
	_riding = null
	_end_plan()
	_plan_cd = randf_range(1.0, 3.0)
	_launch(v)
	_flip(signf(v.x) if v.x != 0.0 else 1.0)
	_whee = 1.4
	_hop_t = 0.4


func rained_on(_at: Vector2, _cloud: Toy) -> void:
	_drops += 1
	_dry_t = 0.0
	if _catching and _drops % 5 == 0:
		_squash(0.15)  # Gulp.
		if _jelly != null:
			_jelly.soft.squeeze(1.2)


## Runs its game: timers, the seesaw ride, hiding, the rain.
func _keep_playing(delta: float) -> void:
	_plan_cd = maxf(0.0, _plan_cd - delta)
	if _plan != Plan.NONE:
		_plan_left -= delta
		if _plan_left <= 0.0 or not _plan_ok():
			_end_plan()
	if is_instance_valid(_riding):
		_ride_t -= delta
		_face = -_riding.down  # Watching the high end.
		if _riding.held or _riding.gone or _ride_t <= 0.0 or _going_home:
			var out := _riding.down
			_unseat()
			_end_plan()
			_launch(Vector2(out * 160.0, -380.0) * sqrt(ui))  # Hops off.
	elif _riding != null:
		_riding = null
	if _hide_t > 0.0:
		_hide_t -= delta
		_peek_t -= delta
		if _peek_t <= 0.0:
			_face = -_face  # Peeking about.
			_peek_t = randf_range(0.4, 0.9)
		if _hide_t <= 0.0 or _going_home or not is_instance_valid(_hide_in):
			_pop_out()
	_dry_t += delta
	_catching = false
	if _plan == Plan.RAIN and is_instance_valid(_target):
		_catching = absf(position.x - (_target.position.x + _rain_off)) < 24.0 * ui and _dry_t < 0.6
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		if _shake < 0.4 and _shake + delta >= 0.4:
			happened.emit(&"splash", position + Vector2(0.0, -RADIUS * ui * 0.3), 1.5)
	elif _drops >= 5 and _dry_t > 0.8 and _on_ground():
		_drops = 0
		_shake = 0.8  # Shakes itself dry.
		happened.emit(&"splash", position + Vector2(0.0, -RADIUS * ui * 0.3), 2.0)
	if _spin > 0.0:
		_spin = minf(_spin + delta / SPIN_TIME, 1.0)
		if _spin >= 1.0:
			_spin = 0.0
	rotation = _spin * TAU * _spin_dir if _jelly == null else 0.0


## After it moved: lands on a seesaw's high end, remembers where its feet were.
func _after_move() -> void:
	if is_queued_for_deletion() or held:
		_feet_prev = INF
		return
	var feet := position.y + RADIUS * ui
	var box := _box()
	if box != null and vel.y > 60.0 * ui and _feet_prev < INF and not is_instance_valid(_riding):
		for t in box.all("seesaw"):
			var saw := t as Seesaw
			if saw.held or saw.gone:
				continue
			var top := saw.end_at(-saw.down)
			if absf(position.x - top.x) < 18.0 * ui and _feet_prev <= top.y + 3.0 * ui and feet >= top.y:
				saw.slam(maxf(vel.y / sqrt(ui), Seesaw.SLAM_SPEED))  # Ka-thunk!
				var back := signf(position.x - saw.position.x)
				_launch(Vector2(back * 120.0, -360.0) * sqrt(ui))
				_whee = 0.6
				if _plan == Plan.SEESAW_JUMP:
					_end_plan()
				break
	_feet_prev = feet


func _on_ground() -> bool:
	return _jelly.grounded if _jelly != null else _grounded


# ---------------------------------------------------------------- Games


func _end_plan() -> void:
	if _plan != Plan.NONE:
		_plan_cd = randf_range(2.0, 5.0)
	_plan = Plan.NONE
	_target = null
	_diving = false


## Whether its game can go on.
func _plan_ok() -> bool:
	var t := _target
	if not is_instance_valid(t) or t.gone or t.held or t.is_queued_for_deletion():
		return false
	match _plan:
		Plan.RAIN:
			return (t as RainCloud).is_raining()
		Plan.SEESAW_SIT:
			var saw := t as Seesaw
			return not is_instance_valid(saw.load) and (not is_instance_valid(saw.rider) or saw.rider == self)
		Plan.SEESAW_JUMP:
			var saw := t as Seesaw
			return is_instance_valid(saw.rider) and saw.rider != self
		Plan.LEAVES:
			return _hide_t > 0.0 or _peak(t as Leaves).y > 8.0 * ui
	return true


## Picks a game with one of the toys that are out (or none).
func _choose() -> void:
	var box := _box()
	if box == null:
		return
	var opts: Array = []  # [plan, toy, weight]
	for t in box.all("trampoline"):
		opts.append([Plan.TRAMPOLINE, t, 1.0])
	for t in box.all("seesaw"):
		var saw := t as Seesaw
		if is_instance_valid(saw.rider):
			opts.append([Plan.SEESAW_JUMP, t, 4.0])  # Its sibling's waiting!
		elif not is_instance_valid(saw.load):
			opts.append([Plan.SEESAW_SIT, t, 1.2])
	for t in box.all("xylophone"):
		opts.append([Plan.XYLOPHONE, t, 1.0])
	for t in box.all("leaves"):
		if _peak(t as Leaves).y > 12.0 * ui:
			opts.append([Plan.LEAVES, t, 1.0])
	for t in box.all("cloud"):
		if (t as RainCloud).is_raining():
			opts.append([Plan.RAIN, t, 4.0])
	var total := 0.0
	for o in opts:
		if (o[1] as Toy).held or (o[1] as Toy).gone:
			o[2] = 0.0
		total += o[2]
	if total <= 0.0:
		_plan_cd = randf_range(2.0, 4.0)
		return
	total += 0.6  # Or just hop about.
	var pick := randf() * total
	for o in opts:
		pick -= o[2]
		if pick < 0.0:
			_plan = o[0]
			_target = o[1]
			_plan_left = PLAN_TIME
			_boings = 0
			_boing_max = randi_range(4, 7)
			_notes = 0
			_note_max = randi_range(6, 12)
			_dives = 0
			_rain_off = randf_range(-22.0, 22.0) * ui
			return
	_plan_cd = randf_range(2.0, 4.0)


## Its next hop: toward (or in) its game, or about.
func _next_move() -> void:
	if _going_home:
		_hop()
		return
	if _plan == Plan.NONE and _plan_cd <= 0.0:
		_choose()
	match _plan:
		Plan.TRAMPOLINE:
			var tr := _target as Trampoline
			if tr.is_over(position.x, 12.0 * ui):
				_launch(Vector2(0.0, -520.0 * sqrt(ui)))  # The first bounce: the mat does the rest.
				_hop_t = 0.6
			else:
				_hop_to(tr.position.x)
		Plan.SEESAW_SIT:
			var saw := _target as Seesaw
			var seat := saw.end_at(saw.down)
			if absf(position.x - seat.x) < 16.0 * ui:
				_riding = saw  # Sits down, and waits.
				saw.rider = self
				_ride_t = randf_range(8.0, 12.0)
				_plan_left = INF
				vel = Vector2.ZERO
				_squash(0.25)
			else:
				_hop_to(seat.x)
		Plan.SEESAW_JUMP:
			var saw := _target as Seesaw
			var top := saw.end_at(-saw.down)
			var spot := top.x - saw.down * 50.0 * ui  # Out past the high end.
			if absf(position.x - spot) < 22.0 * ui:
				_leap(top, 45.0 * ui)
				_hop_t = 0.8
			else:
				_hop_to(spot)
		Plan.XYLOPHONE:
			_play_xylophone(_target as Xylophone)
		Plan.LEAVES:
			var l := _target as Leaves
			var peak := _peak(l)
			var dx := peak.x - position.x
			if absf(dx) < 45.0 * ui:
				_hop_to(position.x - signf(dx if dx != 0.0 else _face) * 70.0 * ui)  # Backs up for a run-up.
			elif absf(dx) < 150.0 * ui:
				_leap(Vector2(peak.x, world.end.y), 85.0 * ui)  # Dive!
				_diving = true
				_hop_t = 0.6
			else:
				_hop_to(peak.x)
		Plan.RAIN:
			var x := _target.position.x + _rain_off
			if absf(position.x - x) > 14.0 * ui:
				_hop_to(x)
			else:
				_face = -_face if randf() < 0.3 else _face
				if randf() < 0.35:
					_launch(Vector2(0.0, -260.0 * sqrt(ui)))  # Splish.
				else:
					_squash(0.12)
				_hop_t = randf_range(0.6, 1.3)
		_:
			_hop()


func _play_xylophone(xy: Xylophone) -> void:
	var on := _bar_under(xy)
	if on >= 0 and absf(xy.bar_top(on).y - (position.y + RADIUS * ui)) < 4.0 * ui:
		if _notes >= _note_max:
			var off := xy.position.x + _xdir * (Xylophone.WIDTH * 0.5 + 40.0) * ui
			_leap(Vector2(off, world.end.y), 25.0 * ui)  # Off the end.
			_end_plan()
			_hop_t = 0.6
			return
		var next := on + _xdir
		if next < 0 or next >= Xylophone.BARS:
			_xdir = -_xdir
			next = on + _xdir
		if randf() < 0.15:
			next = on  # The same note again.
		_leap(xy.bar_top(next), 16.0 * ui)
		_hop_t = randf_range(0.2, 0.45)
		return
	# Gets on at the nearer end.
	var first := 0 if position.x < xy.position.x else Xylophone.BARS - 1
	_xdir = 1 if first == 0 else -1
	var bar := xy.bar_top(first)
	var spot := bar.x - _xdir * 45.0 * ui
	if absf(position.x - spot) < 22.0 * ui:
		_leap(bar, 30.0 * ui)
		_hop_t = 0.5
	else:
		_hop_to(spot)


## The top of the tallest pile of leaves (x, height in pixels).
func _peak(l: Leaves) -> Vector2:
	var best := Vector2(position.x, 0.0)
	var x := world.position.x + 30.0 * ui
	while x < world.end.x - 30.0 * ui:
		var h := l.height_at(x)
		if h > best.y + 0.5:
			best = Vector2(x, h)
		x += 12.0 * ui
	return best


## A squash (+) or stretch (-) of the flat drawing.
func _squash(amount: float) -> void:
	_sq_v += amount * 14.0
	_sq = clampf(_sq + amount * 0.5, -0.45, 0.5)


func grab(at: Vector2) -> void:
	vel = Vector2.ZERO
	_unseat()
	_end_plan()
	_hide_t = 0.0
	_hide_in = null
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


# ---------------------------------------------------------------- Other toys


func solids() -> Array[ToyPhysics.Solid]:
	return [_solid(position, RADIUS * ui * 0.95, vel, 0.6, 0.3)]  # Squishy: hardly bounces.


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
		_jelly.bump(position - from * RADIUS * ui, speed)  # The jelly dents in there.
	_from_jelly()


func catches_rain() -> bool:
	return not held and _hide_t <= 0.0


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
	b.place(position + Vector2(0.0, RADIUS * ui), _jelly_size())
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
	# Its floor: the floor, or the xylophone bars or seesaw seat it's on.
	b.world = Rect2(world.position, Vector2(world.size.x, _ground_y() - world.position.y)) if not held else world
	b.px = _jelly_size()
	b.reset_goals()
	if _shake > 0.0:
		b.lean_goal = sin(_age * 42.0) * 0.3 * minf(_shake / 0.3, 1.0)  # Shaking off the rain.
	if _catching:
		b.squash_goal = 1.06 + sin(_age * 9.0) * 0.03  # Stretching up for the drops.
	b.shape(delta, held, _face * LOOK_YAW)
	b.step(delta, held)
	_from_jelly()
	if not held:
		if is_instance_valid(_riding):
			var seat := _riding.end_at(_riding.down)
			b.shift(Vector2((seat.x - position.x) * minf(1.0, 15.0 * delta), 0.0))  # Stays on the seat.
			_from_jelly()
		_meet_big_slime()
		if _jelly != null and b.grounded and _ready_to_hop():
			_hop_t -= delta
			if _hop_t <= 0.0:
				_next_move()
	if _jelly == null or is_queued_for_deletion():
		return
	var col: Color = tint.call() if tint.is_valid() else Color(0.37, 0.84, 0.63)
	_view.modulate.a = alpha()
	_view.visible = _hide_t <= 0.0  # Hiding in the leaves: the flat peek drawing shows instead.
	_view.show_body(b, col)


## Its size in pixels per rest unit of the slime's shape: as wide as the flat
## one. It pops out small, overshoots and settles.
func _jelly_size() -> float:
	var pop := minf(_age * 5.0, 1.0)
	return RADIUS * ui / SlimeBody.HALF_W * (0.3 + 0.7 * pop + sin(pop * PI) * 0.25)


## Keeps `position` (the middle of the flat one, RADIUS above its feet) and
## `vel` up to date with the jelly, for the hand and everyone else.
func _from_jelly() -> void:
	var s := _jelly.soft
	position = Vector2(s.com.x, _jelly.feet.y - RADIUS * ui)
	vel = Vector2(s.com_vel.x, -s.com_vel.y)


func _on_landed(fall_speed: float) -> void:
	if not held and _land(Vector2(position.x, _jelly.feet.y), fall_speed):
		return  # Took off again (a trampoline).
	if fall_speed > 260.0 * ui:
		_splash_down(Vector2(position.x, _jelly.feet.y), fall_speed * 0.6)  # Splish.
	if fall_speed > 1300.0 * ui:
		_dizzy = 1.6  # Thrown down hard.
	if fall_speed > 500.0 * ui and not held:
		_jelly.bounce(fall_speed * 0.22)  # Boing.


static func _to_world(v: Vector2) -> Vector3:
	return Vector3(v.x, -v.y, 0.0)


## Paints its face onto the 3D body's face skin (slime_view.gd), in skin
## pixels: the same face as the flat one.
func _draw_face_skin() -> void:
	if _jelly == null:
		return
	var k := _view.skin_scale
	var mid := _view.skin_point(Vector2(0.0, EYE_HEIGHT * SlimeBody.HEIGHT - _jelly.rc))
	_draw_face(_view.face_canvas, mid, SlimeBody.HALF_W * k, 1.0, 1.0)


# ---------------------------------------------------------------- Drawing


func _draw() -> void:
	if _jelly != null and _hide_t <= 0.0:
		return  # It's 3D: _view draws it.
	var a := alpha()
	var col: Color = tint.call() if tint.is_valid() else Color(0.37, 0.84, 0.63)
	var pop := minf(_age * 5.0, 1.0)
	var r := RADIUS * ui * (0.3 + 0.7 * pop + sin(pop * PI) * 0.25)
	var sy := 1.0 - _sq
	var sx := 1.0 / sqrt(maxf(sy, 0.3))
	if _hide_t > 0.0:
		_draw_peek(col, r, a)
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


## Hiding in the leaves: just the top of its head and its eyes peek out over
## the pile, with a few leaves stuck on.
func _draw_peek(col: Color, r: float, a: float) -> void:
	var pile := 12.0 * ui
	if is_instance_valid(_hide_in):
		pile = maxf(_hide_in.height_at(position.x), pile)
	var surface := world.end.y - pile - position.y  # The top of the leaves, here.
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
	# Leaves round it, and one on its head.
	var leaf_at := [Vector2(-0.8, 0.05), Vector2(-0.3, 0.12), Vector2(0.35, 0.08), Vector2(0.85, 0.04), Vector2(0.1, -1.05)]
	for k in leaf_at.size():
		var at: Vector2 = leaf_at[k]
		var p := Vector2(at.x * r, surface + at.y * r)
		var c: Color = Leaves.COLORS[(k * 3 + int(abs(position.x))) % Leaves.COLORS.size()]
		draw_colored_polygon(Shapes.ellipse(p, 0.32 * r, 0.14 * r, 0.6 * (k - 2), 8), Color(c, a))


## Its face on `ci`: eyes either side of `mid`, `r` its radius (in `ci`'s
## pixels), `sx` how much it's stretched sideways, `a` its opacity. `peek`:
## only its eyes (the rest is in the leaves).
func _draw_face(ci: CanvasItem, mid: Vector2, r: float, sx: float, a: float, peek := false) -> void:
	var ink := Color(0.15, 0.12, 0.2, a)
	var up := -r * 0.08 if _catching else 0.0  # Looking up at the rain.
	for side: float in [-1.0, 1.0]:
		var e := mid + Vector2(side * r * 0.36 * sx, 0.0)
		if _dizzy > 0.0:
			ci.draw_arc(e, r * 0.13, _age * 9.0, _age * 9.0 + PI * 1.5, 8, ink, maxf(1.0, r * 0.08), true)
		elif held:
			ci.draw_polyline(PackedVector2Array([e + Vector2(-side * r * 0.12, -r * 0.1), e + Vector2(side * r * 0.08, 0.0), e + Vector2(-side * r * 0.12, r * 0.1)]), ink, maxf(1.0, r * 0.09), true)
		elif _blink > 0.0:
			ci.draw_line(e + Vector2(-r * 0.1, 0.0), e + Vector2(r * 0.1, 0.0), ink, maxf(1.0, r * 0.08), true)
		elif _whee > 0.0 and not peek:
			ci.draw_arc(e + Vector2(0.0, r * 0.05), r * 0.11, PI + 0.3, TAU - 0.3, 6, ink, maxf(1.0, r * 0.08), true)  # ^ ^
		else:
			ci.draw_circle(e, r * 0.12, ink)
			ci.draw_circle(e + Vector2(-r * 0.04, -r * 0.05 + up), r * 0.045, Color(1, 1, 1, a))
		if not peek:
			ci.draw_circle(mid + Vector2(side * r * 0.62 * sx, r * 0.22), r * 0.11, Color(1.0, 0.55, 0.65, 0.5 * a))
	if peek:
		return
	if _catching or _whee > 0.0:
		# Mouth wide open: catching raindrops, or wheee!
		var m := mid + Vector2(0.0, r * 0.24)
		ci.draw_colored_polygon(Shapes.ellipse(m, r * 0.12, r * (0.14 if _catching else 0.1), 0.0, 10), ink)
		ci.draw_colored_polygon(Shapes.ellipse(m + Vector2(0.0, r * 0.06), r * 0.07, r * 0.04, 0.0, 8), Color(1.0, 0.5, 0.6, a))
	else:
		ci.draw_arc(mid + Vector2(0.0, r * 0.16), r * 0.1, 0.2, PI - 0.2, 6, ink, maxf(1.0, r * 0.07), true)
