class_name SlimeBrain
extends RefCounted
## Decides what the slime does: a state machine (State pattern). Each state
## object in states/ runs one kind of behaviour every frame; this class holds
## what they share and the transitions between them. When it's bored, the
## idle state picks an activity (activities/) from the catalog.

enum State { IDLE, CROUCH, AIR, HELD, SLEEP, ACT }

const GRAVITY := 2000.0

var state := State.IDLE
var state_time := 0.0  # Seconds in the current state.
var think_t := 1.2  # Seconds (when idle) until it decides what to do next.
var hop_chain := 0  # Hops still to do in a row.
var chain_dir := 1.0
var hop_v := Vector2.ZERO  # The hop it's crouching for.
var target_food: Food = null  # The snack it's going for.
var nap_queued := false  # Asked to nap mid-hop: sleeps once it lands.
var activity: SlimeActivity = null
var last_activity := ""
var toy_offered := ""  # You played with a toy (this kind) mid-hop: it plays once it lands.
var play_queued := ""  # You picked this from the Play menu mid-hop: it starts once it lands.
var boinged := false  # Its landing just now was on a trampoline: it's already bouncing back up.

# Set fresh every frame by the current activity.
var face_hint := ""  # Expression it wants ("" = whatever it feels).
var look_override := Vector2.INF  # Where it wants to look (INF = wherever).

var _s: Slime
var _states: Array[SlimeState] = []
var _catalog: SlimeActivityCatalog
var _thought_cd := 40.0


func _init(slime: Slime) -> void:
	_s = slime
	_states.resize(State.size())
	_states[State.IDLE] = IdleState.new(slime)
	_states[State.CROUCH] = CrouchState.new(slime)
	_states[State.AIR] = AirState.new(slime)
	_states[State.HELD] = SlimeState.new(slime)  # Dangles from your cursor; the physics does the rest.
	_states[State.SLEEP] = SleepState.new(slime)
	_states[State.ACT] = ActState.new(slime)
	_catalog = SlimeActivityCatalog.new(slime)


func change(to: State) -> void:
	state = to
	state_time = 0.0
	_states[to].enter()


func begin_frame(delta: float) -> void:
	state_time += delta
	face_hint = ""
	look_override = Vector2.INF


func update(delta: float) -> void:
	_states[state].update(delta)


## Which way the body should face: toward what it's looking at, plus any
## turn its activity makes.
func yaw() -> float:
	var turn := 0.0
	if state != State.SLEEP and state != State.HELD:
		turn = clampf(_s.gaze.look.x, -1.0, 1.0) * 0.4
	return turn + (activity.yaw if activity else 0.0)


func activity_name() -> String:
	return activity.name if activity else ""


## Now and then, when it has nothing better to do, a thought bubble shows
## what it needs. Comes less often when it's left alone.
func muse(delta: float) -> void:
	_thought_cd -= delta * _s.attention.rate()
	if _thought_cd <= 0.0:
		_thought_cd = randf_range(30.0, 60.0)
		if state == State.IDLE and not _s.hovered and not _s.speech.is_saying():
			var needs := _s.needs
			if needs.fullness < 30.0:
				_s.think("food", 4.0)
			elif needs.energy < 25.0:
				_s.think("sleep", 4.0)
			elif needs.happiness < 35.0:
				_s.think("love", 4.0)


## Makes it wait at least `seconds` before its next idle decision.
func delay_next(seconds: float) -> void:
	think_t = maxf(think_t, seconds)


# ---------------------------------------------------------------- Activities


func pick_activity() -> SlimeActivity:
	return _catalog.pick(last_activity)


func start_activity(a: SlimeActivity) -> void:
	if activity != null:
		activity.finish()
		_s.favourites.ended(activity.name, _catalog.is_game(activity.name) and activity.counts_as_game())
	change(State.ACT)
	activity = a
	last_activity = a.name
	_s.favourites.began(a.name)
	a.start()


func end_activity() -> void:
	if activity == null:
		return
	var a := activity
	activity = null
	a.finish()
	_s.favourites.ended(a.name, _catalog.is_game(a.name) and a.counts_as_game())
	if state == State.ACT:
		change(State.IDLE if _s.body.grounded else State.AIR)
		think_t = randf_range(2.0, 5.0)


## It spent `delta` seconds more on activity `a`: practice, if it's a game.
func practised(a: SlimeActivity, delta: float) -> void:
	if _catalog.is_game(a.name) and _s.skills.practise(a.name, delta):
		_s.improved(a.name)


## The Play menu's name for game `activity_name` ("" if it isn't a game).
func game_title(activity_name: String) -> String:
	return SlimeActivityCatalog.GAMES.get(activity_name, "")


## Jumps straight out of its activity (a pounce), with no pause afterwards.
func leap_out_of_activity() -> void:
	var a := activity
	activity = null
	if a != null:
		a.finish()
		_s.favourites.ended(a.name, _catalog.is_game(a.name) and a.counts_as_game())
	change(State.AIR)


# ---------------------------------------------------------------- Hopping


func hop(dir: float, power: float) -> void:
	var k := sqrt(_s.body.px)
	var mood_k := 1.0
	if _s.needs.energy < 25.0 or _s.needs.fullness < 15.0:
		mood_k = 0.75
	if _s.feelings.hyper > 0.0:
		mood_k = 1.25
	var vy := lerpf(430.0, 680.0, power) * k * mood_k
	var vx := dir * lerpf(80.0, 230.0, power) * k * mood_k
	start_hop(Vector2(vx, -vy))


func hop_toward(f: Food) -> void:
	# Aim the jump so it lands on the snack, or reaches up to it if you're
	# holding it in the air.
	var px := _s.body.px
	var feet := _s.body.feet
	var rise := feet.y - SlimeBody.HEIGHT * px * 0.5 - f.position.y
	var vy := clampf(sqrt(2.0 * GRAVITY * maxf(rise, 40.0 * px)), 480.0 * sqrt(px), 1250.0)
	var flight := vy / GRAVITY * (1.0 if rise > 60.0 * px else 2.0)
	var vx := clampf((f.position.x - feet.x) / flight, -480.0, 480.0)
	hop_chain = 0
	start_hop(Vector2(vx, -vy))


## Crouches, then jumps with velocity `v` (screen pixels/second, y down).
func start_hop(v: Vector2) -> void:
	hop_v = v
	change(State.CROUCH)


## Back on its feet after a hop or a throw.
func settle() -> void:
	change(State.IDLE)
	if nap_queued:
		nap_queued = false
		go_to_sleep()
		return
	if play_queued != "":
		var queued := play_queued
		play_queued = ""
		play(queued)
		if state == State.ACT:
			return
	if toy_offered != "":
		var kind := toy_offered
		toy_offered = ""
		offer_toy(kind)
		if state == State.ACT:
			return
	think_t = randf_range(0.12, 0.3) if hop_chain > 0 else randf_range(1.0, 3.5)
	if _s.needs.energy < 25.0 or _s.needs.fullness < 20.0:
		think_t *= 1.6
	if is_instance_valid(target_food):
		think_t = 0.15


func on_land(fall_speed: float) -> void:
	if state == State.HELD:
		return
	var px := _s.body.px
	var impact := fall_speed / sqrt(px)
	boinged = false
	_s.landed.emit(Vector2(_s.body.feet.x, _s.world.end.y - 4.0 * px), impact)
	if boinged:
		boinged = false
		return  # Boing! (Slime.boinged()): it's on its way back up.
	if impact > 1500.0:
		_s.feelings.dizzy = 2.4
	if impact > 950.0 and state == State.AIR:
		_s.body.bounce(fall_speed * 0.22)  # Thrown hard: bounce!
		return
	if state == State.AIR:
		settle()


# ---------------------------------------------------------------- Sleep


func toggle_sleep() -> void:
	if state == State.SLEEP:
		wake(false)
	elif state == State.IDLE or state == State.CROUCH or (state == State.ACT and _s.body.grounded):
		go_to_sleep()
	elif state != State.HELD:
		nap_queued = true


func go_to_sleep() -> void:
	if state == State.HELD or state == State.AIR:
		return
	end_activity()
	change(State.SLEEP)
	_s.speech.hush()
	target_food = null


func wake(startled: bool) -> void:
	change(State.IDLE)
	if startled:
		_s.feelings.surprise = 0.8
		_s.body.soft.squeeze(-4.0)
	else:
		_s.feelings.yawn = 1.3
	think_t = randf_range(1.0, 2.0)


# ---------------------------------------------------------------- Reactions


## A snack appeared, or you let go of one.
func notice(f: Food) -> void:
	if state == State.SLEEP:
		if _s.needs.fullness < 50.0 or _s.needs.energy > 40.0:
			wake(false)  # Smelled a snack!
		else:
			return
	var go := _s.appetite.wants(f) and _s.appetite.can_reach(f)
	if state == State.ACT and _s.body.grounded and go:
		end_activity()
	if state == State.IDLE and _s.appetite.wants(f):
		_s.feelings.notice = 0.6
		target_food = f if go else null
		think_t = 0.0
		if not go:
			_s.think("food", 3.0)  # It's hanging up there: it asks you for it.


## You picked up or threw one of its toys (`kind`): it comes to play, if
## it's free (or as soon as it lands).
func offer_toy(kind: String) -> void:
	if state == State.CROUCH or state == State.AIR:
		toy_offered = kind
		return
	if state != State.IDLE or _s.feelings.chew > 0.0 or is_instance_valid(target_food):
		return
	var a := _catalog.for_toy(kind)
	if a != null and a.weight() > 0.0:
		_s.feelings.notice = 0.0
		hop_chain = 0
		start_activity(a)


## The game whose toys are of `kind` ("" if none).
func game_for_toy(kind: String) -> String:
	var a := _catalog.for_toy(kind)
	return a.name if a != null else ""


## You asked it to play `activity_name` (the Play menu): it drops whatever
## it's doing (or wakes up) and gets going, unless it's worn out.
func play(activity_name: String) -> void:
	var a := _catalog.find(activity_name)
	if a == null or state == State.HELD:
		return
	if _s.needs.energy < 8.0:
		if state != State.SLEEP:
			_s.think("sleep", 3.0)  # Too tired to play.
		return
	if state == State.SLEEP:
		wake(false)
	if state == State.CROUCH or state == State.AIR:
		play_queued = activity_name
		return
	end_activity()
	target_food = null
	hop_chain = 0
	_s.feelings.yawn = 0.0
	_s.feelings.notice = 0.0
	start_activity(a)


func poked() -> void:
	if activity and activity.on_poke():
		return
	if state == State.IDLE and _s.feelings.chew <= 0.0 and randf() < 0.4:
		start_hop(Vector2(0.0, -380.0 * sqrt(_s.body.px)))  # A little bounce of joy.


func grabbed() -> void:
	if state == State.SLEEP:
		wake(true)
	end_activity()
	nap_queued = false
	change(State.HELD)
	_s.feelings.surprise = 0.7
	target_food = null
	hop_chain = 0
	toy_offered = ""
	play_queued = ""


func thrown() -> void:
	change(State.AIR)


## Placed somewhere new (in the air or on the floor).
func placed(in_air: bool) -> void:
	end_activity()
	change(State.AIR if in_air else State.IDLE)
