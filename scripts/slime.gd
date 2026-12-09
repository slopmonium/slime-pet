extends Node2D
## The slime: a jelly body (soft_body.gd) drawn in 3D (slime_view.gd), plus
## everything it thinks, feels and does.
##
## `position` is the middle of the bottom of its body (its "feet") in window
## pixels; it follows the body every frame. Speech and thought bubbles, the
## stats card and the "!" are 2D, drawn by `_overlay` on top of everything.
##
## The body is moved only through physics: hops are kicks of velocity, moods
## and activities change the shape it's trying to hold (soft.target), and
## landings, wall splats and dangling all come out of the simulation.

const Food := preload("res://scripts/food.gd")
const Shapes := preload("res://scripts/shapes.gd")
const Fx := preload("res://scripts/fx.gd")
const SoftBody := preload("res://scripts/soft_body.gd")
const SlimeShape := preload("res://scripts/slime_shape.gd")
const SlimeView := preload("res://scripts/slime_view.gd")

enum State { IDLE, CROUCH, AIR, HELD, SLEEP, ACT }

const COLOR_NAMES: PackedStringArray = ["Mint", "Sky", "Bubblegum", "Grape", "Lemon", "Tangerine", "Rainbow"]
const COLORS := [
	Color(0.37, 0.84, 0.63), Color(0.41, 0.74, 1.0), Color(1.0, 0.55, 0.77), Color(0.66, 0.55, 1.0),
	Color(1.0, 0.83, 0.36), Color(1.0, 0.63, 0.36), Color(1.0, 1.0, 1.0),
]
const RAINBOW := 6

const GRAVITY := 2000.0
const HALF_W := SlimeShape.HALF_W  # Half width at scale 1.
const HEIGHT := SlimeShape.HEIGHT  # Height at scale 1.
## The shape it holds while standing: a little taller than its rest shape, to
## make up for sagging under its own weight.
const STAND := Vector3(0.98, 1.2, 0.98)

# Stats drain per second. Full -> empty: hunger 3 h, happiness 6 h, energy 40 min awake.
const FULL_DECAY := 100.0 / (3.0 * 3600.0)
const HAPPY_DECAY := 100.0 / (6.0 * 3600.0)
const ENERGY_DECAY := 100.0 / (40.0 * 60.0)
const ENERGY_REGEN := 0.45  # Per second while asleep (empty -> full in ~4 min).
const TOO_FULL := 97.0  # Above this it only has room for treats (candy, berries).

const INK := Color(0.16, 0.11, 0.22)
const MOUTH := Color(0.45, 0.14, 0.24)
const TONGUE := Color(1.0, 0.5, 0.6)
const BLUSH := Color(1.0, 0.42, 0.58, 0.45)
const CARD_TEXT := Color(0.3, 0.24, 0.38)
const BLUSH_FACES: PackedStringArray = ["happy", "chew", "wheee", "content", "sing", "puff", "blow", "melt"]

# --- Set by main.gd ---
var world := Rect2(0, 0, 1280, 720)
var base_px := 1.0  # Screen scale * chosen size.
var ui := 1.0  # Screen scale, for text and bubbles.
var fx: Fx
var foods: Array[Node] = []
var cursor := Vector2(-99999, -99999)
var hovered := false
var show_stats := false

# --- Stats (0-100), saved between runs ---
var fullness := 55.0
var happiness := 75.0
var energy := 100.0
var snacks := 0
var color_index := 0

var state := State.IDLE
var px := 1.0  # Current size; eases toward base_px * growth().
var soft := SoftBody.new()
var view: SlimeView

var _points := SlimeShape.particle_points()
var _rc := 0.0  # Height of the rest shape's centre of mass above its feet.
var _rect := Rect2()  # Body bounds on screen.
var _hull := PackedVector2Array()  # Body outline on screen (convex).
var _grounded := false
var _just_landed := false
var _air_t := 0.0
var _wall_cd := 0.0

var _state_t := 0.0
var _think_t := 1.2
var _hop_chain := 0
var _chain_dir := 1.0
var _hop_v := Vector2.ZERO
var _target_food: Food = null

# Shape goals (set fresh every frame by whatever it's doing) and their smoothed values.
var _squash_goal := 1.0  # < 1 squashed, > 1 stretched tall.
var _lean_goal := 0.0  # Sideways shear of the top, per unit of height.
var _puff_goal := 1.0  # Overall size (puffing up its cheeks).
var _squash_rate := 14.0
var _sq := 1.0
var _lean := 0.0
var _puff := 1.0
var _stand := 1.0  # 1 standing on the floor, 0 in the air or held.

# Idle activities.
var _act := ""
var _last_act := ""
var _act_t := 0.0
var _act_dur := 0.0
var _act_n := 0
var _act_count := 0
var _act_phase := 0
var _act_next := 0.0
var _act_yaw := 0.0
var _act_face := ""
var _act_side := 1.0
var _look_override := Vector2.INF

# Face and moods.
var _t := 0.0
var _look := Vector2.ZERO
var _glance := Vector2.ZERO
var _glance_t := 2.0
var _blink_t := 2.0
var _blink := 0.0
var _happy_t := 0.0
var _surprise_t := 0.0
var _dizzy_t := 0.0
var _chew_t := 0.0
var _yawn_t := 0.0
var _hyper_t := 0.0
var _notice_t := 0.0
var _press_t := 0.0
var _zzz_t := 0.0
var _hearts_after_chew := 0
var _thought := ""
var _thought_t := 0.0
var _thought_cd := 40.0
var _say_text := ""
var _say_t := 0.0
var _stats_a := 0.0
var _greet := false
var _nap_queued := false  # Asked to nap mid-hop: sleeps once it lands.

var _belly: Array[Dictionary] = []
var _bubbles: Array[Dictionary] = []

# UI layout, in local coordinates (relative to `position`).
var _card := Rect2()
var _speech := Rect2()
var _thought_c := Vector2.ZERO
var _notice_c := Vector2.ZERO
var _ui_rects: Array[Rect2] = []
var _style := StyleBoxFlat.new()
var _overlay := Node2D.new()


func _ready() -> void:
	_overlay.z_index = 10
	add_child(_overlay)
	_overlay.draw.connect(_draw_overlay)
	_rc = SlimeShape.centroid(_points).y
	view = SlimeView.new()
	add_child(view)
	soft.setup(_points, Vector3(world.get_center().x, -world.end.y + _rc, 0.0), px)
	view.setup(soft)
	view.belly_canvas.draw.connect(func() -> void: _draw_belly(view.belly_canvas, view.skin_scale))
	view.face_canvas.draw.connect(func() -> void: _draw_face(view.face_canvas, view.skin_scale))
	_update_bounds()
	_read_body()


# ---------------------------------------------------------------- Public API


func place(at: Vector2) -> void:
	px = base_px * growth()
	_update_bounds()
	var hw := HALF_W * px
	at.x = clampf(at.x, world.position.x + hw, maxf(world.position.x + hw, world.end.x - hw))
	at.y = clampf(at.y, world.position.y + HEIGHT * px, world.end.y)
	soft.setup(_points, Vector3(at.x, -at.y + _rc * px * STAND.y, 0.0), px)
	_end_act()
	state = State.AIR if at.y < world.end.y - 1.0 else State.IDLE
	_read_body()
	if _greet:
		_greet = false
		_happy_t = 2.0
		_start_hop(Vector2(0.0, -560.0 * sqrt(px)))


func keep_inside() -> void:
	_update_bounds()
	var c := soft.com
	var hw := HALF_W * px
	var lo := Vector3(world.position.x + hw, -world.end.y + _rc * px, 0.0)
	var hi := Vector3(maxf(lo.x, world.end.x - hw), maxf(lo.y, -world.position.y - HEIGHT * px), 0.0)
	var inside := Vector3(clampf(c.x, lo.x, hi.x), clampf(c.y, lo.y, hi.y), c.z)
	if inside.distance_to(c) > 1.0:
		soft.teleport(inside)
		_read_body()


func growth() -> float:
	return 1.0 + minf(snacks, 40) * 0.0125  # Grows up to 1.5x after 40 snacks.


func body_color() -> Color:
	if color_index == RAINBOW:
		return Color.from_hsv(fmod(_t * 0.04, 1.0), 0.5, 1.0)
	return COLORS[color_index]


func set_color(i: int) -> void:
	color_index = clampi(i, 0, COLORS.size() - 1)
	soft.wobble(5.0)
	_happy_t = maxf(_happy_t, 0.8)
	if fx:
		fx.sparkles(_head(), 8, body_color().lightened(0.5))


func hit(p: Vector2) -> bool:
	if not _rect.grow(4.0).has_point(p) or _hull.size() < 3:
		return false
	return Geometry2D.is_point_in_polygon(p, _hull) or (p.y > _rect.end.y - 6.0 * px and absf(p.x - position.x) < _rect.size.x * 0.45)


## The mouse button went down on the slime: it dents under your finger.
func press(at: Vector2) -> void:
	_press_t = 0.12
	soft.push(_world(at, soft.com.z + 60.0 * px), 34.0 * px, Vector3(0.0, -90.0, 0.0) * sqrt(px), 220.0 * sqrt(px))


func poke() -> void:
	if state == State.SLEEP:
		_wake(true)
		return
	if state == State.HELD:
		return
	happiness = minf(100.0, happiness + 1.0)
	_happy_t = maxf(_happy_t, 0.8)
	soft.squeeze(4.0)
	if fx:
		fx.hearts(_head(), 1)
	if _act == "melt":
		_act_t = maxf(_act_t, _act_dur)  # Pops back into shape.
		_surprise_t = 0.5
	elif state == State.IDLE and _chew_t <= 0.0 and randf() < 0.4:
		_start_hop(Vector2(0.0, -380.0 * sqrt(px)))  # A little bounce of joy.


func pet() -> void:
	if state == State.HELD:
		return
	happiness = minf(100.0, happiness + 4.0)
	_happy_t = 1.6
	soft.squeeze(3.0)
	_think_t = maxf(_think_t, 1.5)
	if _thought == "love":
		_thought_t = 0.0
	if fx:
		fx.hearts(_head(), 1 if state == State.SLEEP else 2)


## The cursor is moving over the slime: the jelly ripples along with it.
func stroke(at: Vector2, mouse_vel: Vector2) -> void:
	var v := mouse_vel.limit_length(1500.0) * 0.05
	soft.push(_world(at, soft.com.z + 60.0 * px), 30.0 * px, Vector3(v.x, -v.y, 0.0))


func notice(f: Food) -> void:
	if state == State.SLEEP:
		if fullness < 50.0 or energy > 40.0:
			_wake(false)  # Smelled a snack!
		else:
			return
	if state == State.ACT and _grounded and _wants(f):
		_end_act()
	if state == State.IDLE and _wants(f):
		_notice_t = 0.6
		_target_food = f
		_think_t = 0.0


func toggle_sleep() -> void:
	if state == State.SLEEP:
		_wake(false)
	elif state == State.IDLE or state == State.CROUCH or (state == State.ACT and _grounded):
		go_to_sleep()
	elif state != State.HELD:
		_nap_queued = true


func go_to_sleep() -> void:
	if state == State.HELD or state == State.AIR:
		return
	_end_act()
	state = State.SLEEP
	_state_t = 0.0
	_thought_t = 0.0
	_zzz_t = 0.6
	_target_food = null


func grab(at: Vector2) -> void:
	if state == State.SLEEP:
		_wake(true)
	_end_act()
	_nap_queued = false
	state = State.HELD
	_surprise_t = 0.7
	_target_food = null
	_hop_chain = 0
	soft.grab(_world(at, soft.com.z))


func drag_to(mouse: Vector2, _mouse_vel: Vector2, _delta: float) -> void:
	var m := mouse.clamp(world.position, world.end)
	soft.move_grab(_world(m, soft.com.z))


func release(mouse_vel: Vector2) -> void:
	var v := mouse_vel.limit_length(2600.0)
	soft.release(Vector3(v.x, -v.y, 0.0))
	state = State.AIR
	_state_t = 0.0
	if v.length() > 900.0:
		_happy_t = 1.2  # Wheee!


func say(text: String, duration: float) -> void:
	_say_text = text
	_say_t = duration


func think(kind: String, duration: float) -> void:
	_thought = kind
	_thought_t = duration


func mood() -> String:
	if state == State.SLEEP:
		return "Sleeping..."
	if fullness < 25.0:
		return "Hungry"
	if energy < 22.0:
		return "Sleepy"
	if happiness < 30.0:
		return "Lonely"
	if _hyper_t > 0.0:
		return "Sugar rush!"
	match _act:
		"dance":
			return "Dancing!"
		"bubbles":
			return "Blowing bubbles"
		"melt":
			return "Melting... ahh"
	if happiness > 80.0 and fullness > 50.0:
		return "Very happy!"
	return "Content"


func save_to(cfg: ConfigFile) -> void:
	cfg.set_value("pet", "fullness", fullness)
	cfg.set_value("pet", "happiness", happiness)
	cfg.set_value("pet", "energy", energy)
	cfg.set_value("pet", "snacks", snacks)
	cfg.set_value("pet", "color", color_index)


func load_from(cfg: ConfigFile) -> void:
	fullness = clampf(float(cfg.get_value("pet", "fullness", fullness)), 0.0, 100.0)
	happiness = clampf(float(cfg.get_value("pet", "happiness", happiness)), 0.0, 100.0)
	energy = clampf(float(cfg.get_value("pet", "energy", energy)), 0.0, 100.0)
	snacks = maxi(0, int(cfg.get_value("pet", "snacks", 0)))
	color_index = clampi(int(cfg.get_value("pet", "color", 0)), 0, COLORS.size() - 1)


## Catches the stats up after the app was closed. It never starves while
## you're away: hunger and happiness stop dropping at a floor.
func time_away(seconds: float) -> void:
	if seconds < 60.0:
		return
	seconds = minf(seconds, 14.0 * 86400.0)
	fullness = maxf(fullness - seconds * FULL_DECAY, minf(fullness, 20.0))
	happiness = maxf(happiness - seconds * HAPPY_DECAY, minf(happiness, 40.0))
	energy = 100.0  # It napped while you were gone.
	if seconds > 3.0 * 3600.0:
		_greet = true
		say("You're back!", 4.0)


func collect_regions(out: Array[PackedVector2Array]) -> void:
	# A rounded box around the body, snapped to a grid so the region doesn't
	# change every frame while the slime just sits there breathing.
	var r := Shapes.snap_rect(_rect.grow(6.0 * px), 8.0)
	out.append(Shapes.chamfer_rect(r, minf(r.size.x, r.size.y) * 0.3))
	for ur in _ui_rects:
		out.append(Shapes.rect(Shapes.snap_rect(Rect2(ur.position + position, ur.size), 4.0)))


# ---------------------------------------------------------------- Update


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_t += delta
	_state_t += delta
	px = lerpf(px, base_px * growth(), 1.0 - exp(-2.5 * delta))
	_squash_goal = 1.0
	_lean_goal = 0.0
	_puff_goal = 1.0
	_squash_rate = 14.0
	_act_face = ""
	_look_override = Vector2.INF
	_tick_stats(delta)
	_tick_timers(delta)
	match state:
		State.IDLE:
			_do_idle(delta)
		State.CROUCH:
			_do_crouch()
		State.AIR:
			_do_air()
		State.HELD:
			pass  # Dangles from your cursor; the physics does the rest.
		State.SLEEP:
			_do_sleep(delta)
		State.ACT:
			_do_act(delta)
	if _press_t > 0.0:
		_squash_goal = 0.85
	if _yawn_t > 0.0:
		_squash_goal = 1.0 + sin(clampf(1.3 - _yawn_t, 0.0, 1.0) * PI) * 0.2
	_try_eat()
	_update_look(delta)

	_shape_body(delta)
	var fall_speed := -soft.com_vel.y
	soft.step(delta)
	_read_body()
	_after_physics(delta, fall_speed)

	_update_belly(delta)
	_update_view()
	_layout_ui()
	_overlay.queue_redraw()


func _tick_stats(delta: float) -> void:
	fullness = maxf(0.0, fullness - delta * FULL_DECAY)
	happiness = maxf(0.0, happiness - delta * HAPPY_DECAY * (2.5 if fullness < 20.0 else 1.0))
	if state != State.SLEEP:
		energy = maxf(0.0, energy - delta * ENERGY_DECAY * (0.5 if _hyper_t > 0.0 else 1.0))


func _tick_timers(delta: float) -> void:
	var was_chewing := _chew_t > 0.0
	_happy_t = maxf(0.0, _happy_t - delta)
	_surprise_t = maxf(0.0, _surprise_t - delta)
	_dizzy_t = maxf(0.0, _dizzy_t - delta)
	_chew_t = maxf(0.0, _chew_t - delta)
	_yawn_t = maxf(0.0, _yawn_t - delta)
	_hyper_t = maxf(0.0, _hyper_t - delta)
	_notice_t = maxf(0.0, _notice_t - delta)
	_press_t = maxf(0.0, _press_t - delta)
	_say_t = maxf(0.0, _say_t - delta)
	_thought_t = maxf(0.0, _thought_t - delta)
	_wall_cd = maxf(0.0, _wall_cd - delta)
	if was_chewing and _chew_t <= 0.0:
		_happy_t = 1.6  # Yum!
		if fx and _hearts_after_chew > 0:
			fx.hearts(_head(), _hearts_after_chew)
		_hearts_after_chew = 0
	_stats_a = move_toward(_stats_a, 1.0 if show_stats else 0.0, delta * 6.0)

	_blink = maxf(0.0, _blink - delta)
	_blink_t -= delta
	if _blink_t <= 0.0:
		_blink = 0.15
		_blink_t = 0.3 if randf() < 0.15 else randf_range(2.0, 6.0)

	_thought_cd -= delta
	if _thought_cd <= 0.0:
		_thought_cd = randf_range(30.0, 60.0)
		if state == State.IDLE and not hovered and _say_t <= 0.0:
			if fullness < 30.0:
				think("food", 4.0)
			elif energy < 25.0:
				think("sleep", 4.0)
			elif happiness < 35.0:
				think("love", 4.0)


func _do_idle(delta: float) -> void:
	_squash_goal = 1.0 + sin(_t * 2.4) * 0.02  # Breathing.
	if not _grounded and _air_t > 0.15:
		state = State.AIR  # Knocked off its feet.
		_state_t = 0.0
		return
	if _chew_t > 0.0 or _yawn_t > 0.0 or _notice_t > 0.0:
		return
	if hovered and _target_food == null:
		return  # Holds still while you pet it or read its stats.
	_think_t -= delta * (2.2 if _hyper_t > 0.0 else 1.0)
	if _think_t <= 0.0:
		_decide()


func _decide() -> void:
	var f := _nearest_food(true)
	if f != null:
		_target_food = f
		_hop_toward(f)
		return
	_target_food = null
	if _nearest_food() != null and _thought_t <= 0.0 and randf() < 0.4:
		think("full", 3.0)  # Too full to eat right now.
	if energy < 12.0:
		go_to_sleep()
		return
	if _hop_chain > 0:
		_hop_chain -= 1
		_hop(_chain_dir, randf_range(0.45, 0.8))
		return
	var r := randf()
	if r < 0.14:
		_glance = Vector2(randf_range(-1.0, 1.0), randf_range(-0.5, 0.5))  # Look around.
		_think_t = randf_range(1.5, 3.5)
		return
	if r < 0.22 and happiness > 55.0:
		_happy_t = 1.0  # Happy wiggle.
		soft.wobble(7.0)
		soft.squeeze(2.5)
		_think_t = randf_range(1.0, 2.5)
		return
	if r < 0.32 and happiness > 40.0 and absf(cursor.x - position.x) < 500.0 * ui and absf(cursor.x - position.x) > 80.0 * px:
		_chain_dir = signf(cursor.x - position.x)  # Come say hi to the cursor.
		_hop_chain = 1
		_hop(_chain_dir, 0.7)
		return
	if r < 0.66:
		var act := _pick_activity()
		if act != "":
			_start_act(act)
			return
	_chain_dir = _pick_dir()
	_hop_chain = randi_range(0, 2)
	_hop(_chain_dir, randf_range(0.45, 1.0))


func _pick_dir() -> float:
	var margin := 160.0 * px
	if position.x < world.position.x + margin:
		return 1.0
	if position.x > world.end.x - margin:
		return -1.0
	return -1.0 if randf() < 0.5 else 1.0


## There's always room for dessert: treats get eaten even when it's full.
func _wants(f: Food) -> bool:
	if not is_instance_valid(f) or f.eaten:
		return false
	return fullness < TOO_FULL or f.kind == Food.Kind.CANDY or f.kind == Food.Kind.BERRY


func _nearest_food(only_wanted := false) -> Food:
	var best: Food = null
	var best_d := INF
	for node in foods:
		if not is_instance_valid(node):
			continue
		var f := node as Food
		if f == null or f.eaten or (only_wanted and not _wants(f)):
			continue
		var d := absf(f.position.x - position.x)
		if d < best_d:
			best_d = d
			best = f
	return best


func _hop(dir: float, power: float) -> void:
	var k := sqrt(px)
	var mood_k := 1.0
	if energy < 25.0 or fullness < 15.0:
		mood_k = 0.75
	if _hyper_t > 0.0:
		mood_k = 1.25
	var vy := lerpf(430.0, 680.0, power) * k * mood_k
	var vx := dir * lerpf(80.0, 230.0, power) * k * mood_k
	_start_hop(Vector2(vx, -vy))


func _hop_toward(f: Food) -> void:
	# Aim the jump so it lands on the snack, or reaches up to it if you're
	# holding it in the air.
	var rise := position.y - HEIGHT * px * 0.5 - f.position.y
	var vy := clampf(sqrt(2.0 * GRAVITY * maxf(rise, 40.0 * px)), 480.0 * sqrt(px), 1250.0)
	var flight := vy / GRAVITY * (1.0 if rise > 60.0 * px else 2.0)
	var vx := clampf((f.position.x - position.x) / flight, -480.0, 480.0)
	_hop_chain = 0
	_start_hop(Vector2(vx, -vy))


## Crouches, then jumps with velocity `v` (screen pixels/second, y down).
func _start_hop(v: Vector2) -> void:
	_hop_v = v
	state = State.CROUCH
	_state_t = 0.0


func _do_crouch() -> void:
	_squash_goal = 0.72
	if _state_t >= 0.12:
		_launch(_hop_v)
		state = State.AIR
		_state_t = 0.0


func _launch(v: Vector2) -> void:
	soft.add_velocity(Vector3(v.x, -v.y, 0.0) - Vector3(0.0, soft.com_vel.y, 0.0))
	soft.squeeze(-3.0)  # Springs up out of the crouch.
	energy = maxf(0.0, energy - 0.25)


func _do_air() -> void:
	var v := soft.com_vel
	_squash_goal = 1.0 + clampf(absf(v.y) / 2600.0, 0.0, 0.22)
	_lean_goal = clampf(-v.x * 0.0008, -0.3, 0.3)
	if _grounded and _state_t > 0.2 and _air_t <= 0.0:
		_settle()  # Put down gently (never really left the floor).


func _settle() -> void:
	state = State.IDLE
	_state_t = 0.0
	if _nap_queued:
		_nap_queued = false
		go_to_sleep()
		return
	_think_t = randf_range(0.12, 0.3) if _hop_chain > 0 else randf_range(1.0, 3.5)
	if energy < 25.0 or fullness < 20.0:
		_think_t *= 1.6
	if is_instance_valid(_target_food):
		_think_t = 0.15


func _on_land(fall_speed: float) -> void:
	if state == State.HELD:
		return
	var impact := fall_speed / sqrt(px)
	if impact > 700.0 and fx:
		fx.drops(Vector2(position.x, world.end.y - 4.0 * px), body_color(), int(clampf(impact / 250.0, 2.0, 9.0)), impact * 0.35)
	if impact > 1500.0:
		_dizzy_t = 2.4
	if impact > 950.0 and state == State.AIR:
		soft.add_velocity(Vector3(0.0, fall_speed * 0.22, 0.0))  # Thrown hard: bounce!
		return
	if state == State.AIR:
		_settle()


func _hit_wall(speed: float, side: float) -> void:
	_wall_cd = 0.3
	if speed > 600.0 and fx:
		var x := world.end.x if side > 0.0 else world.position.x
		fx.drops(Vector2(x, soft.com.y * -1.0), body_color(), 4, speed * 0.3)


func _do_sleep(delta: float) -> void:
	energy = minf(100.0, energy + delta * ENERGY_REGEN)
	_squash_goal = 0.86 + sin(_t * 1.5) * 0.035
	_squash_rate = 4.0
	_zzz_t -= delta
	if _zzz_t <= 0.0:
		_zzz_t = 1.4
		if fx:
			fx.zzz(_head() + Vector2(HALF_W * px * 0.5, 0.0))
	if energy >= 100.0 and _state_t > 25.0:
		_wake(false)  # Rested (a nap lasts at least a little while).


func _wake(startled: bool) -> void:
	state = State.IDLE
	if startled:
		_surprise_t = 0.8
		soft.squeeze(-4.0)
	else:
		_yawn_t = 1.3
	_think_t = randf_range(1.0, 2.0)


func _try_eat() -> void:
	if state == State.SLEEP or _chew_t > 0.4:
		return
	var hw := _rect.size.x * 0.5
	var h := _rect.size.y
	var mouth := _mouth()
	for node in foods:
		if not is_instance_valid(node):
			continue
		var f := node as Food
		if f == null or not _wants(f):
			continue
		var d := f.position - mouth
		if absf(d.x) < hw * 0.85 + f.radius * 0.6 and absf(d.y) < h * 0.6 + f.radius * 0.6:
			_eat(f)
			return


func _eat(f: Food) -> void:
	var kind: int = f.kind
	var from := _to_rest(f.position)
	from = from.clamp(Vector2(-46.0, -24.0), Vector2(46.0, 38.0))
	_belly.append({"kind": kind, "t": 0.0, "from": from, "rot": f.ang})
	f.consume()
	if _target_food == f:
		_target_food = null
	if state == State.ACT and _grounded:
		_end_act()
	_chew_t = 1.5
	soft.squeeze(5.0)
	soft.wobble(4.0)
	_notice_t = 0.0
	var e: Dictionary = Food.EFFECTS[kind]
	fullness = minf(100.0, fullness + e["full"])
	happiness = minf(100.0, happiness + e["happy"])
	energy = minf(100.0, energy + e["energy"])
	snacks += 1
	_hearts_after_chew = 2 if happiness > 60.0 else 1
	if _thought == "food":
		_thought_t = 0.0
	if not fx:
		return
	match kind:
		Food.Kind.COOKIE:
			fx.crumbs(_mouth(), Color(0.84, 0.58, 0.32), 7)
		Food.Kind.APPLE:
			fx.crumbs(_mouth(), Color(1.0, 0.95, 0.8), 4)
		Food.Kind.CANDY:
			_hyper_t = 25.0
			fx.sparkles(_head(), 6, Color(1.0, 0.6, 0.8))
		Food.Kind.BERRY:
			var choices := range(COLORS.size()).filter(func(i: int) -> bool: return i != color_index)
			set_color(choices.pick_random())


func _update_look(delta: float) -> void:
	var eye := Vector2(position.x, _rect.position.y + _rect.size.y * 0.45)
	var target := _glance
	var focus := Vector2.INF
	if _look_override != Vector2.INF:
		target = _look_override
	elif is_instance_valid(_target_food) and not _target_food.eaten:
		focus = _target_food.position
	elif state == State.HELD:
		target = Vector2(clampf(soft.com_vel.x / 900.0, -1.0, 1.0), 0.5)
	elif cursor.distance_to(eye) < 700.0 * ui:
		focus = cursor
	else:
		var f := _nearest_food()
		if f != null:
			focus = f.position
	if focus != Vector2.INF:
		var d := focus - eye
		target = d / maxf(d.length(), 1.0) * clampf(d.length() / (120.0 * px), 0.0, 1.0)
	_look = _look.lerp(target, 1.0 - exp(-7.0 * delta))
	_glance_t -= delta
	if _glance_t <= 0.0:
		_glance = Vector2(randf_range(-1.0, 1.0), randf_range(-0.4, 0.5)) if randf() < 0.6 else Vector2.ZERO
		_glance_t = randf_range(1.5, 4.0)


func _update_belly(delta: float) -> void:
	for b in _belly:
		b.t += delta
	_belly = _belly.filter(func(b: Dictionary) -> bool: return b.t < 4.0)
	if not _belly.is_empty() and randf() < delta * 5.0:
		_bubbles.append({"x": randf_range(-0.45, 0.45), "y": 0.12, "r": randf_range(1.2, 2.4), "v": randf_range(0.2, 0.4)})
	for bb in _bubbles:
		bb.y += bb.v * delta
	_bubbles = _bubbles.filter(func(bb: Dictionary) -> bool: return bb.y < 0.8)


# ---------------------------------------------------------------- Activities
# Things it does on its own when it's bored. Each one runs for a few seconds,
# steering the body with shape goals and kicks, and picks its own face.


func _pick_activity() -> String:
	var dx := absf(cursor.x - position.x)
	var cursor_near := dx < 520.0 * ui and dx > 110.0 * px and cursor.y > world.end.y - 420.0 * ui and cursor.y < world.end.y
	var w := {
		"dance": 3.0 if happiness > 55.0 and energy > 30.0 else 0.0,
		"stretch": 2.0 if energy > 50.0 else 3.0,
		"melt": 1.5 if energy > 40.0 else 3.0,
		"spin": 2.0 if happiness > 45.0 and energy > 25.0 else 0.0,
		"bubbles": 2.0,
		"boing": 2.0 if energy > 40.0 else 0.0,
		"pounce": 3.0 if cursor_near and energy > 30.0 else 0.0,
		"look": 1.5,
	}
	if _hyper_t > 0.0:
		for k: String in ["dance", "boing", "spin"]:
			w[k] = float(w[k]) * 2.5
	if w.has(_last_act):
		w[_last_act] = 0.0
	var total := 0.0
	for k: String in w:
		total += float(w[k])
	var r := randf() * total
	for k: String in w:
		r -= float(w[k])
		if r < 0.0 and float(w[k]) > 0.0:
			return k
	return ""


func _start_act(act: String) -> void:
	state = State.ACT
	_state_t = 0.0
	_act = act
	_last_act = act
	_act_t = 0.0
	_act_n = 0
	_act_phase = 0
	_act_next = 0.0
	_act_side = -1.0 if randf() < 0.5 else 1.0
	match act:
		"dance":
			_act_dur = randf_range(4.5, 6.5)
		"melt":
			_act_dur = randf_range(3.5, 6.0)
		"bubbles":
			_act_count = randi_range(1, 3)
		"boing":
			_act_count = randi_range(3, 4)
			_act_next = 0.1


func _end_act() -> void:
	if _act == "":
		return
	_act = ""
	_act_yaw = 0.0
	if state == State.ACT:
		state = State.IDLE if _grounded else State.AIR
		_state_t = 0.0
		_think_t = randf_range(2.0, 5.0)


func _do_act(delta: float) -> void:
	_act_t += delta
	if _grounded and _nearest_food(true) != null:
		_end_act()  # Snack time beats everything.
		return
	var done := false
	match _act:
		"dance":
			done = _act_dance()
		"stretch":
			done = _act_stretch()
		"melt":
			done = _act_melt()
		"spin":
			done = _act_spin()
		"bubbles":
			done = _act_bubbles()
		"boing":
			done = _act_boing()
		"pounce":
			done = _act_pounce()
		"look":
			done = _act_look()
		_:
			done = true
	if done:
		_end_act()


## Bops to a beat, swaying side to side and humming little notes.
func _act_dance() -> bool:
	var beat := _act_t * 2.2
	var ph := beat * TAU
	_squash_goal = 1.0 - 0.1 * (0.5 + 0.5 * cos(ph))
	_lean_goal = sin(ph * 0.5) * 0.3
	_act_yaw = sin(ph * 0.5) * 0.35
	_act_face = "sing"
	if int(beat) != _act_n:
		_act_n = int(beat)
		soft.squeeze(1.5)
		if _act_n % 2 == 0 and fx:
			_act_side = -_act_side
			fx.note(_head() + Vector2(_act_side * HALF_W * px * 0.6, 4.0 * px))
	if _act_t > _act_dur:
		_happy_t = 1.2
		return true
	return false


## Reaches up as tall as it can, wiggles, and flops back down.
func _act_stretch() -> bool:
	var t := _act_t
	_act_face = "content"
	if t < 0.35:
		_squash_goal = 0.85
	elif t < 1.8:
		_squash_goal = 1.42
		_squash_rate = 6.0
		if t > 0.9:
			_lean_goal = sin((t - 0.9) * 7.0) * 0.12
	else:
		_squash_goal = 0.94 if t < 2.2 else 1.0
		_act_face = ""
		if _act_n == 0:
			_act_n = 1
			soft.squeeze(3.0)
			if energy < 60.0 and randf() < 0.6:
				_yawn_t = 1.3
	return t > 2.8


## Relaxes into a puddle for a while, then pops back into shape.
func _act_melt() -> bool:
	var t := _act_t
	if t < _act_dur:
		_squash_goal = 0.42 + sin(t * 1.6) * 0.02
		_squash_rate = 2.5
		_act_face = "melt"
		return false
	_squash_goal = 1.12
	_squash_rate = 18.0
	_act_face = "happy"
	if _act_n == 0:
		_act_n = 1
		soft.squeeze(-5.0)
	return t > _act_dur + 0.6


## A little hop with a full twirl.
func _act_spin() -> bool:
	var t := _act_t
	_act_face = "wheee"
	if t < 0.12:
		_squash_goal = 0.8
		return false
	if _act_n == 0:
		_act_n = 1
		_launch(Vector2(0.0, -470.0 * sqrt(px)))
	_act_yaw = ease(clampf((t - 0.12) / 0.75, 0.0, 1.0), -1.8) * TAU
	if t > 0.9 and _act_n == 1:
		_act_n = 2
		if fx:
			fx.sparkles(_head(), 5)
	if t > 1.25 and _grounded:
		_act_yaw = 0.0  # A full turn is the same as no turn.
		_happy_t = 1.0
		return true
	return t > 3.0


## Puffs up its cheeks and blows soap bubbles (click them to pop them!).
func _act_bubbles() -> bool:
	var cycle := 1.9
	var k := int(_act_t / cycle)
	var ct := fmod(_act_t, cycle)
	if k >= _act_count:
		_act_face = "content"
		return _act_t > _act_count * cycle + 0.5
	if ct < 0.9:
		_puff_goal = 1.0 + 0.1 * ct / 0.9
		_act_face = "puff"
	elif ct < 1.15:
		_puff_goal = 0.95
		_act_face = "blow"
		if _act_n == k:
			_act_n += 1
			soft.squeeze(-1.5)
			if fx:
				var r := randf_range(7.0, 12.0) * px
				fx.bubble(_mouth() + Vector2(_look.x * 6.0 * px, -r * 0.6), r)
	else:
		_act_face = "content"
		_look_override = Vector2(_look.x * 0.5, -1.0)  # Watches it float away.
	return false


## Bounces in place, higher each time.
func _act_boing() -> bool:
	_act_face = "happy"
	if _act_phase == 0:
		_squash_goal = 0.74
		if _act_t >= _act_next:
			_act_phase = 1
			_act_n += 1
			_launch(Vector2(0.0, -(360.0 + 110.0 * _act_n) * sqrt(px)))
		return false
	_squash_goal = 1.12
	if _just_landed:
		if _act_n >= _act_count:
			_happy_t = 1.2
			if fx:
				fx.hearts(_head(), 1)
			return true
		_act_phase = 0
		_act_next = _act_t + 0.08
	return _act_t > 8.0


## Crouches, wiggles... and pounces at your cursor.
func _act_pounce() -> bool:
	var t := _act_t
	_act_face = "focused"
	if t < 1.2:
		_squash_goal = 0.78
		_lean_goal = sin(t * 24.0) * 0.1 * clampf(t * 2.0, 0.0, 1.0)
		return false
	var dx := clampf(cursor.x - position.x, -600.0 * ui, 600.0 * ui)
	_happy_t = 1.0
	_act = ""
	state = State.AIR
	_state_t = 0.0
	_launch(Vector2(dx / 0.62, -620.0 * sqrt(px)))
	return false


## Turns to peek one way, then the other (it is 3D now, after all).
func _act_look() -> bool:
	var t := _act_t
	if t < 1.3:
		_act_yaw = 0.8 * _act_side
		_look_override = Vector2(_act_side, -0.1)
	elif t < 2.8:
		_act_yaw = -0.8 * _act_side
		_look_override = Vector2(-_act_side, -0.1)
	else:
		_act_yaw = 0.0
	return t > 3.4


# ---------------------------------------------------------------- Body


func _update_bounds() -> void:
	soft.box_min = Vector3(world.position.x, -world.end.y, -100000.0)
	soft.box_max = Vector3(world.end.x, -world.position.y, 100000.0)


## Turns this frame's goals into the shape the jelly tries to hold.
func _shape_body(delta: float) -> void:
	_update_bounds()
	soft.scale = px
	_stand = move_toward(_stand, 1.0 if _grounded and state != State.HELD else 0.0, delta * 5.0)
	_sq = lerpf(_sq, _squash_goal, 1.0 - exp(-_squash_rate * delta))
	_lean = lerpf(_lean, _lean_goal, 1.0 - exp(-10.0 * delta))
	_puff = lerpf(_puff, _puff_goal, 1.0 - exp(-8.0 * delta))
	var base := Vector3.ONE.lerp(STAND, _stand)
	var sy := base.y * _sq * _puff
	var sx := base.x / sqrt(_sq) * _puff
	soft.target = Basis(Vector3(sx, 0.0, 0.0), Vector3(_lean * sy, sy, 0.0), Vector3(0.0, 0.0, sx))
	var turn := 0.0
	if state != State.SLEEP and state != State.HELD:
		turn = clampf(_look.x, -1.0, 1.0) * 0.4
	soft.yaw = turn + _act_yaw
	soft.upright = 3.0 if state == State.HELD else 6.0


func _read_body() -> void:
	_rect = soft.screen_rect()
	position = Vector2(soft.com.x, _rect.end.y)
	_hull = Geometry2D.convex_hull(soft.screen_points())


func _after_physics(delta: float, fall_speed: float) -> void:
	var was := _grounded
	_grounded = soft.floor_contacts >= 3
	_just_landed = false
	if _grounded:
		if not was and _air_t > 0.08:
			_just_landed = true
			_on_land(maxf(fall_speed, 0.0))
		_air_t = 0.0
	else:
		_air_t += delta
	if absf(soft.wall_impact) > 250.0 and _wall_cd <= 0.0 and state != State.HELD:
		_hit_wall(absf(soft.wall_impact), signf(soft.wall_impact))


func _update_view() -> void:
	view.sync(soft, body_color(), Vector4(world.position.x, world.end.x, -world.end.y, -world.position.y))
	var d := world.end.y - _rect.end.y
	var k := clampf(1.0 - d / (260.0 * px), 0.0, 1.0)
	view.set_shadow(soft.com.x, -world.end.y, _rect.size.x * 0.5 * (0.55 + 0.45 * k), 4.5 * px, 0.16 * k)


func _world(p: Vector2, z := 0.0) -> Vector3:
	return Vector3(p.x, -p.y, z)


## Screen point -> the matching spot on the rest shape (rest units, y up).
func _to_rest(p: Vector2) -> Vector2:
	var r := Basis(soft.rot).inverse() * (_world(p, soft.com.z) - soft.com) / soft.scale
	return Vector2(r.x, r.y)


## A point on the front of the body, on screen. u = -1..1 across,
## v = 0 (feet) .. 1 (top), on the rest shape.
func _body_point(u: float, v: float) -> Vector2:
	var y := v * HEIGHT
	var z := sqrt(maxf(0.0, pow(SlimeShape.radius_at(y), 2.0) - pow(u * HALF_W, 2.0)))
	var w := soft.body_to_world(Vector3(u * HALF_W, y - _rc, z))
	return Vector2(w.x, -w.y)


func _head() -> Vector2:
	return Vector2(position.x, _rect.position.y)


func _mouth() -> Vector2:
	return _body_point(0.0, 0.33)


# ---------------------------------------------------------------- Face & belly
# Drawn with 2D calls into two skin textures (belly under the glossy
# highlights, face over them), which the body shader wraps onto the front of
# the 3D body. Coordinates are skin pixels; k = pixels per unit.


## A face point: u = -1..1 across, v = 0 (feet) .. 1 (top), plus the gaze.
func _fp(u: float, v: float) -> Vector2:
	var p := view.skin_point(Vector2(u * HALF_W, v * HEIGHT - _rc))
	return p + Vector2(_look.x * 3.5, _look.y * 3.0) * view.skin_scale


func _draw_belly(ci: CanvasItem, k: float) -> void:
	# Snacks being digested, seen through the jelly, plus a few bubbles.
	var col := body_color()
	var tint := Color.WHITE.lerp(col, 0.45)
	var center := Vector2(0.0, 0.36 * HEIGHT - _rc)
	for b in _belly:
		var t: float = b.t
		var arrive := clampf(t / 0.3, 0.0, 1.0)
		var p: Vector2 = (b.from as Vector2).lerp(center, ease(arrive, -2.0))
		p += Vector2(sin(t * 2.0) * 2.0, cos(t * 1.7) * 1.5)
		var size := Food.BASE_RADIUS * (1.0 - ease(clampf(t / 4.0, 0.0, 1.0), 2.2)) * 0.85
		if size > 0.3:
			tint.a = 0.75 * (1.0 - clampf((t - 3.0), 0.0, 1.0))
			Food.draw_food(ci, b.kind, view.skin_point(p), size * k, b.rot + t * 0.6, tint)
	var bubble_col := col.lightened(0.6)
	for bb in _bubbles:
		var p := view.skin_point(Vector2(bb.x * 0.8 * HALF_W, bb.y * HEIGHT - _rc))
		bubble_col.a = 0.55 * (1.0 - bb.y)
		ci.draw_arc(p, bb.r * k, 0.0, TAU, 10, bubble_col, 1.0 * k, true)


func _face_kind() -> String:
	if _dizzy_t > 0.0:
		return "dizzy"
	if state == State.SLEEP:
		return "sleep"
	if _surprise_t > 0.0 or _notice_t > 0.0:
		return "surprised"
	if state == State.HELD:
		return "wheee"
	if _chew_t > 0.0:
		return "chew"
	if _yawn_t > 0.0:
		return "yawn"
	if _act_face != "":
		return _act_face
	if _happy_t > 0.0:
		return "happy"
	if fullness < 20.0 or happiness < 25.0:
		return "sad"
	if energy < 22.0:
		return "tired"
	return "normal"


func _draw_face(ci: CanvasItem, k: float) -> void:
	var le := _fp(-0.36, 0.5)
	var re := _fp(0.36, 0.5)
	var m := _fp(0.0, 0.33)
	var kind := _face_kind()
	var lw := 2.4 * k

	var blush := kind in BLUSH_FACES or happiness > 85.0 or (kind == "sleep" and _happy_t > 0.0)
	if blush:
		var big := 1.35 if kind == "puff" else 1.0
		var col := Color(BLUSH, 0.6) if kind == "puff" else BLUSH
		for side: float in [-1.0, 1.0]:
			ci.draw_colored_polygon(Shapes.ellipse(_fp(side * 0.6, 0.4), 5.2 * k * big, 2.8 * k * big, 0.0, 16), col)

	match kind:
		"happy", "chew", "wheee", "content", "sing":
			for e: Vector2 in [le, re]:
				ci.draw_arc(e + Vector2(0, 2.5 * k), 4.4 * k, PI + 0.5, TAU - 0.5, 10, INK, lw, true)
		"sleep":
			for e: Vector2 in [le, re]:
				ci.draw_arc(e + Vector2(0, -1.5 * k), 4.4 * k, 0.5, PI - 0.5, 10, INK, lw, true)
		"dizzy":
			for e: Vector2 in [le, re]:
				_draw_spiral(ci, e, k)
		"surprised":
			_draw_eye(ci, le, 1.25, 1.0, k)
			_draw_eye(ci, re, 1.25, 1.0, k)
		"tired", "melt":
			for e: Vector2 in [le, re]:
				ci.draw_colored_polygon(Shapes.half_ellipse(e + Vector2(0, -1.0 * k), 4.6 * k, 5.0 * k), INK)
				ci.draw_circle(e + Vector2(1.5 * k, 1.0 * k), 1.2 * k, Color(1, 1, 1, 0.8))
		"yawn":
			for e: Vector2 in [le, re]:
				ci.draw_line(e + Vector2(-4.0, 0.0) * k, e + Vector2(4.0, 0.0) * k, INK, lw, true)
		"puff", "blow":
			# Squeezed shut: > <
			for side: float in [-1.0, 1.0]:
				var e := le if side < 0.0 else re
				var tip := e + Vector2(-side * 2.5 * k, 0.0)
				ci.draw_polyline(PackedVector2Array([tip + Vector2(side * 5.0, -3.5) * k, tip, tip + Vector2(side * 5.0, 3.5) * k]), INK, lw, true)
		"focused":
			_draw_eye(ci, le, 1.05, 0.85, k)
			_draw_eye(ci, re, 1.05, 0.85, k)
			# Determined brows, low on the inside.
			ci.draw_line(le + Vector2(-5.0, -9.5) * k, le + Vector2(3.5, -7.0) * k, INK, 2.0 * k, true)
			ci.draw_line(re + Vector2(5.0, -9.5) * k, re + Vector2(-3.5, -7.0) * k, INK, 2.0 * k, true)
		_:
			var open := 1.0
			if _blink > 0.0:
				open = 1.0 - sin((1.0 - _blink / 0.15) * PI)
			_draw_eye(ci, le, 1.0, open, k)
			_draw_eye(ci, re, 1.0, open, k)
			if kind == "sad":
				ci.draw_line(le + Vector2(-4.5, -9.0) * k, le + Vector2(3.5, -11.5) * k, INK, 1.8 * k, true)
				ci.draw_line(re + Vector2(4.5, -9.0) * k, re + Vector2(-3.5, -11.5) * k, INK, 1.8 * k, true)

	match kind:
		"happy", "wheee":
			_draw_open_mouth(ci, m, 5.0 * k)
		"chew":
			if sin(_t * 20.0) > 0.0:
				ci.draw_colored_polygon(Shapes.ellipse(m, 3.0 * k, 2.4 * k, 0.0, 12), MOUTH)
			else:
				ci.draw_arc(m + Vector2(0, -2.0 * k), 3.2 * k, 0.4, PI - 0.4, 8, INK, 2.0 * k, true)
		"surprised":
			ci.draw_colored_polygon(Shapes.ellipse(m, 3.0 * k, 3.8 * k, 0.0, 14), MOUTH)
		"yawn":
			var open := sin(clampf(1.3 - _yawn_t, 0.0, 1.0) * PI)
			ci.draw_colored_polygon(Shapes.ellipse(m + Vector2(0, 1.0 * k), 4.0 * k, (1.5 + 5.0 * open) * k, 0.0, 14), MOUTH)
		"sleep":
			var breath := 0.5 + 0.5 * sin(_t * 1.5)
			ci.draw_colored_polygon(Shapes.ellipse(m, 1.8 * k, (1.0 + breath) * k, 0.0, 10), MOUTH)
		"sad":
			ci.draw_arc(m + Vector2(0, 3.0 * k), 3.4 * k, PI + 0.5, TAU - 0.5, 8, INK, 2.0 * k, true)
		"dizzy", "melt":
			var wave := PackedVector2Array()
			var speed := 6.0 if kind == "dizzy" else 2.0
			for i in 9:
				var x := (i / 8.0 - 0.5) * 9.0 * k
				wave.append(m + Vector2(x, sin(i * 1.6 + _t * speed) * 1.3 * k))
			ci.draw_polyline(wave, INK, 1.8 * k, true)
		"tired":
			ci.draw_line(m + Vector2(-2.5, 0.0) * k, m + Vector2(2.5, 0.0) * k, INK, 2.0 * k, true)
		"sing":
			var open := 0.5 + 0.5 * sin(_t * 9.0)
			ci.draw_colored_polygon(Shapes.ellipse(m + Vector2(0, 0.5 * k), 3.0 * k, (1.6 + 2.4 * open) * k, 0.0, 14), MOUTH)
		"puff":
			ci.draw_line(m + Vector2(-1.6, 0.0) * k, m + Vector2(1.6, 0.0) * k, INK, 2.0 * k, true)
		"blow":
			ci.draw_arc(m, 2.1 * k, 0.0, TAU, 12, INK, 1.8 * k, true)
		"focused":
			ci.draw_line(m + Vector2(-2.8, 0.5) * k, m + Vector2(2.8, -0.3) * k, INK, 2.0 * k, true)
		_:
			ci.draw_arc(m + Vector2(0, -2.6 * k), 3.6 * k, 0.35, PI - 0.35, 10, INK, 2.0 * k, true)


func _draw_eye(ci: CanvasItem, c: Vector2, scale: float, open: float, k: float) -> void:
	var rx := 4.6 * k * scale
	var ry := 6.4 * k * scale * open
	if ry < 1.2 * k:
		ci.draw_line(c - Vector2(rx, 0.0), c + Vector2(rx, 0.0), INK, 2.2 * k, true)
		return
	ci.draw_colored_polygon(Shapes.ellipse(c, rx, ry, 0.0, 20), INK)
	ci.draw_circle(c + Vector2(rx * 0.3, -ry * 0.38), rx * 0.42, Color(1, 1, 1, 0.95))
	ci.draw_circle(c + Vector2(-rx * 0.32, ry * 0.36), rx * 0.18, Color(1, 1, 1, 0.7))


func _draw_open_mouth(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_colored_polygon(Shapes.half_ellipse(c + Vector2(0, -r * 0.35), r, r), MOUTH)
	ci.draw_colored_polygon(Shapes.half_ellipse(c + Vector2(0, r * 0.2), r * 0.55, r * 0.4), TONGUE)


func _draw_spiral(ci: CanvasItem, c: Vector2, k: float) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var f := i / 23.0
		var a := f * TAU * 2.2 + _t * 7.0
		pts.append(c + Vector2(cos(a), sin(a)) * f * 5.2 * k)
	ci.draw_polyline(pts, INK, 1.8 * k, true)


# ---------------------------------------------------------------- Bubbles & card


## Top of the body, in local coordinates.
func _top() -> Vector2:
	return _head() - position


## Works out where the bubbles go (in local coordinates), kept on screen.
func _layout_ui() -> void:
	_ui_rects.clear()
	var top := _top()
	var hw := HALF_W * px
	_card = Rect2()
	_speech = Rect2()
	if _stats_a > 0.01:
		var size := Vector2(150.0, 104.0) * ui
		_card = _fit(Rect2(top + Vector2(-size.x * 0.5, -14.0 * ui - size.y), size))
		_ui_rects.append(_card.grow(6.0 * ui))
	elif _say_t > 0.0:
		var font := ThemeDB.fallback_font
		var fs := int(14.0 * ui)
		var text_size := font.get_multiline_string_size(_say_text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
		var size := text_size + Vector2(24.0, 16.0) * ui
		_speech = _fit(Rect2(top + Vector2(-size.x * 0.5, -16.0 * ui - size.y), size))
		_ui_rects.append(Rect2(_speech.position, _speech.size + Vector2(0, 12.0 * ui)).grow(4.0 * ui))
	elif _thought_t > 0.0:
		_thought_c = top + Vector2(hw * 0.75, -30.0 * ui)
		var r := 17.0 * ui
		var box := _fit(Rect2(_thought_c - Vector2(r, r), Vector2(r, r) * 2.0))
		_thought_c = box.get_center()
		_ui_rects.append(box.merge(Rect2(top + Vector2(0.0, -12.0 * ui), Vector2(hw * 0.6, 12.0 * ui))).grow(4.0 * ui))
	if _notice_t > 0.0:
		_notice_c = top + Vector2(0.0, -16.0 * ui)
		_ui_rects.append(Rect2(_notice_c - Vector2(10.0, 26.0) * ui, Vector2(20.0, 30.0) * ui))
	var d := world.end.y - position.y
	if d < 260.0 * px:
		var w := maxf(_rect.size.x * 0.55, hw) * 1.1
		_ui_rects.append(Rect2(Vector2(-w, d - 6.0 * px), Vector2(w * 2.0, 7.0 * px)))


func _fit(r: Rect2) -> Rect2:
	var g := r
	g.position += position
	var lo := world.position + Vector2.ONE * 6.0
	var hi := world.end - g.size - Vector2.ONE * 6.0
	g.position = g.position.clamp(lo, hi.max(lo))
	g.position -= position
	return g


func _draw_overlay() -> void:
	var ci := _overlay
	var col := body_color()
	var font := ThemeDB.fallback_font
	var edge := col.darkened(0.45)
	if _notice_t > 0.0:
		var pop := 1.0 + sin(clampf((0.6 - _notice_t) / 0.2, 0.0, 1.0) * PI) * 0.4
		var fs := int(22.0 * ui * pop)
		var p := _notice_c + Vector2(-0.25 * fs, 0.0)
		ci.draw_string_outline(font, p, "!", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(6.0 * ui), Color.WHITE)
		ci.draw_string(font, p, "!", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.45, 0.3))

	if _card.has_area():
		_draw_card(ci, _card, edge, _stats_a)
	elif _speech.has_area():
		_draw_speech(ci, edge, minf(1.0, _say_t * 3.0))
	elif _thought_t > 0.0:
		_draw_thought(ci, edge, minf(1.0, _thought_t * 3.0))


func _bubble_style(a: float, edge: Color) -> StyleBoxFlat:
	_style.bg_color = Color(1.0, 0.99, 0.97, 0.95 * a)
	_style.border_color = Color(edge, 0.7 * a)
	_style.set_border_width_all(maxi(1, int(2.0 * ui)))
	_style.set_corner_radius_all(int(12.0 * ui))
	_style.shadow_color = Color(0, 0, 0, 0.15 * a)
	_style.shadow_size = int(4.0 * ui)
	_style.shadow_offset = Vector2(0, 2.0 * ui)
	_style.anti_aliasing = true
	return _style


func _draw_speech(ci: CanvasItem, edge: Color, a: float) -> void:
	var r := _speech
	var tail_x := clampf(_top().x, r.position.x + 14.0 * ui, r.end.x - 14.0 * ui)
	var tail := PackedVector2Array([Vector2(tail_x - 7.0 * ui, r.end.y - 2.0), Vector2(tail_x + 7.0 * ui, r.end.y - 2.0), Vector2(tail_x, r.end.y + 10.0 * ui)])
	ci.draw_colored_polygon(tail, Color(edge, 0.7 * a))
	_bubble_style(a, edge).draw(ci.get_canvas_item(), r)
	var inner := PackedVector2Array([tail[0] + Vector2(2.0 * ui, -2.0), tail[1] + Vector2(-2.0 * ui, -2.0), tail[2] + Vector2(0, -3.0 * ui)])
	ci.draw_colored_polygon(inner, Color(1.0, 0.99, 0.97, 0.95 * a))
	var font := ThemeDB.fallback_font
	var fs := int(14.0 * ui)
	var y := r.position.y + 8.0 * ui + font.get_ascent(fs)
	ci.draw_multiline_string(font, Vector2(r.position.x, y), _say_text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, -1, Color(CARD_TEXT, a))


func _draw_thought(ci: CanvasItem, edge: Color, a: float) -> void:
	var c := _thought_c
	var r := 17.0 * ui
	var fill := Color(1.0, 0.99, 0.97, 0.95 * a)
	var line := Color(edge, 0.6 * a)
	var top := _top()
	for i in 2:
		var p := top.lerp(c, 0.3 + i * 0.25) + Vector2(0, -4.0 * ui)
		var pr := (2.5 + i * 1.5) * ui
		ci.draw_circle(p, pr + 1.5 * ui, line)
		ci.draw_circle(p, pr, fill)
	ci.draw_circle(c, r + 1.5 * ui, line)
	ci.draw_circle(c, r, fill)
	match _thought:
		"food", "full":
			Food.draw_food(ci, Food.Kind.APPLE, c + Vector2(0, 1.5 * ui), 8.0 * ui, 0.0, Color(1, 1, 1, a))
			if _thought == "full":
				var no := Color(0.88, 0.2, 0.25, a)
				ci.draw_arc(c, 12.0 * ui, 0.0, TAU, 24, no, 2.5 * ui, true)
				ci.draw_line(c + Vector2(-8.5, -8.5) * ui, c + Vector2(8.5, 8.5) * ui, no, 2.5 * ui, true)
		"sleep":
			ci.draw_circle(c + Vector2(-2.0, 1.0) * ui, 8.0 * ui, Color(1.0, 0.85, 0.35, a))
			ci.draw_circle(c + Vector2(2.0, -2.0) * ui, 7.0 * ui, fill)
			ci.draw_string(ThemeDB.fallback_font, c + Vector2(3.0, -1.0) * ui, "z", HORIZONTAL_ALIGNMENT_LEFT, -1, int(11.0 * ui), Color(0.55, 0.5, 0.85, a))
		"love":
			ci.draw_colored_polygon(Shapes.heart(c + Vector2(0, -1.0 * ui), 9.0 * ui), Color(1.0, 0.4, 0.6, a))


func _draw_card(ci: CanvasItem, r: Rect2, edge: Color, a: float) -> void:
	_bubble_style(a, edge).draw(ci.get_canvas_item(), r)
	var font := ThemeDB.fallback_font
	var text := Color(CARD_TEXT, a)
	var x := r.position.x + 12.0 * ui
	ci.draw_string(font, Vector2(x, r.position.y + 21.0 * ui), mood(), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24.0 * ui, int(14.0 * ui), text)
	var rows := [happiness, fullness, energy]
	var bar_cols := [Color(1.0, 0.45, 0.62), Color(1.0, 0.62, 0.3), Color(0.45, 0.7, 1.0)]
	for i in 3:
		var cy := r.position.y + (38.0 + i * 17.0) * ui
		var icon := Vector2(x + 6.0 * ui, cy)
		var ic := Color(1, 1, 1, a)
		match i:
			0:
				ci.draw_colored_polygon(Shapes.heart(icon, 6.5 * ui), bar_cols[0] * ic)
			1:
				Food.draw_food(ci, Food.Kind.APPLE, icon + Vector2(0, 1.0 * ui), 5.5 * ui, 0.0, ic)
			2:
				var bolt := PackedVector2Array([Vector2(1.5, -7.0), Vector2(-4.0, 1.0), Vector2(-0.5, 1.0), Vector2(-1.5, 7.0), Vector2(4.0, -1.5), Vector2(0.5, -1.5)])
				for j in bolt.size():
					bolt[j] = icon + bolt[j] * ui
				ci.draw_colored_polygon(bolt, Color(1.0, 0.8, 0.25, a))
		var bar := Rect2(x + 18.0 * ui, cy - 4.0 * ui, r.size.x - 42.0 * ui, 8.0 * ui)
		ci.draw_rect(bar, Color(0.3, 0.2, 0.4, 0.12 * a))
		var fill := bar
		fill.size.x *= clampf(rows[i] / 100.0, 0.0, 1.0)
		if fill.size.x > 0.5:
			ci.draw_rect(fill, Color(bar_cols[i], a))
	var eaten := "1 snack eaten" if snacks == 1 else "%d snacks eaten" % snacks
	ci.draw_string(font, Vector2(x, r.end.y - 9.0 * ui), eaten, HORIZONTAL_ALIGNMENT_LEFT, -1, int(11.0 * ui), Color(text, 0.6 * a))
