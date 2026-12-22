class_name SlimeFriends
extends RefCounted
## What slimes out together do with each other (main.gd runs it while more
## than one is out):
##
## * They squish against each other instead of passing through: where their
##   outlines meet there's a flat surface between them, and each one's jelly
##   presses against it like it does against the floor (SoftBody.Surface).
##   The jelly springing back is what pushes them apart and bounces them.
##   One on the other's head slides off it. One you're holding pushes the
##   other along.
## * Pals (a slime and its visitor, Slime.pal) also play together:
##   - a hard bump becomes a squish hug (HugActivity);
##   - they greet each other with hearts when they meet, and again when
##     they've been apart a while;
##   - now and then they hop off somewhere side by side;
##   - when one plays ball, the other joins in, and they pass it back and
##     forth (PlayBallActivity aims at its pal).

## How fast pals must run into each other for a hug (screen pixels/second,
## at size 1).
const HUG_SPEED := 380.0
const HUG_TIME := Vector2(2.6, 3.6)
const HUG_REST := 10.0  # Seconds before they can hug again.
## Meeting: how far the surface between them can tilt from the line between
## their middles, and how many ways across that range it tries.
const TILT := 0.5
const TILTS := 10
## While they touch, the surface turns no faster than this (radians/second),
## so a hard bump squishes and springs back instead of riding up over the top.
const TURN := 1.5
## The thinnest one gets squashed, pinned against the floor or a wall (a
## share of its size): past that, the other gives instead.
const THIN := 0.45
const SKIN := 1.0  # Rest units the drawn body reaches past its particles.
## The one on top is nudged sideways this hard (pixels/second^2, at size 1),
## so it slides off the other's head.
const SLIDE_OFF := 900.0
const GREET_NEAR := 2.4  # Body widths between them: close enough to say hi.
const APART := 20.0  # Seconds apart before they greet again.
const FAR := 3.5  # Body widths: farther than this counts as apart.
const WANDER_EVERY := Vector2(14.0, 28.0)  # Seconds between strolls.

var _facing := {}  # Pairs that touch: [id, id] -> the way the surface faces.
var _a: Slime = null  # The pals this is about (their state resets if they change).
var _b: Slime = null
var _greeted := false
var _apart_t := 0.0
var _hug_cd := 0.0
var _wander_t := 0.0
var _follower: Slime = null  # Hops after the other in a moment.
var _follow_t := 0.0
var _follow_dir := 1.0
var _follow_hops := 0
var _ball_t := 0.0


func tick(delta: float, slimes: Array[Slime]) -> void:
	_let_go(slimes)
	for i in slimes.size():
		for j in range(i + 1, slimes.size()):
			_meet(slimes[i], slimes[j], delta)
	var a := slimes[0]
	var b := a.pal
	if b == null or b not in slimes:
		_a = null
		_b = null
		return
	if a != _a or b != _b:
		_a = a
		_b = b
		_greeted = false
		_apart_t = 0.0
		_hug_cd = 3.0
		_wander_t = randf_range(WANDER_EVERY.x, WANDER_EVERY.y)
		_follower = null
		_ball_t = 0.0
	_hug_cd -= delta
	_greet(a, b, delta)
	_wander(a, b, delta)
	_ball(a, b, delta)


## One of them is leaving: nothing presses on them until the next tick().
func part(slimes: Array[Slime]) -> void:
	_let_go(slimes)
	_facing.clear()


# ---------------------------------------------------------------- Bumping


func _let_go(slimes: Array[Slime]) -> void:
	for s in slimes:
		s.body.soft.surfaces.clear()
		s.body.squeezed = 0.0


## Puts the surface between two slimes that touch, or will this frame: where
## the shapes they're trying to hold overlap, halfway in (the smaller one
## gives more), moving with the two of them.
func _meet(a: Slime, b: Slime, delta: float) -> void:
	var va := _vel(a)
	var vb := _vel(b)
	var near := (va - vb).length() * delta + 2.0 * SKIN * (a.body.px + b.body.px)
	var ha := Geometry2D.convex_hull(a.body.soft.screen_goals())
	var hb := Geometry2D.convex_hull(b.body.soft.screen_goals())
	var pair := [a.get_instance_id(), b.get_instance_id()]
	if not _bounds(ha).grow(near).intersects(_bounds(hb)):
		_facing.erase(pair)
		return
	# Which way it faces (from a to b): where they overlap the least.
	var along := b.body.rect.get_center() - a.body.rect.get_center()
	if a.body.grounded and b.body.grounded:
		along.y = 0.0  # Side by side on the floor.
	if along.length_squared() < 1.0:
		along = Vector2.RIGHT
	var mid := along.angle()
	var n := Vector2.RIGHT
	var gap := -INF
	for i in TILTS + 1:
		var way := Vector2.from_angle(mid + TILT * (2.0 * i / TILTS - 1.0))
		var g := -_reach(hb, -way) - _reach(ha, way)
		if g > gap:
			gap = g
			n = way
	if _facing.has(pair):
		var was: Vector2 = _facing[pair]
		n = was.rotated(clampf(was.angle_to(n), -TURN * delta, TURN * delta))
		gap = -_reach(hb, -n) - _reach(ha, n)
	gap -= SKIN * (a.body.px + b.body.px)
	if gap > near:
		_facing.erase(pair)
		return
	var ma := a.body.px * a.body.px
	var mb := b.body.px * b.body.px
	var give := b.body.px / (a.body.px + b.body.px)  # a's share of the overlap.
	var at := _reach(ha, n) + SKIN * a.body.px + gap * give
	var speed := (va * ma + vb * mb).dot(n) / (ma + mb)
	var least := _thinnest(a, ha, n)
	var most := -_thinnest(b, hb, -n)
	if least > most:
		at = (least + most) * 0.5
		speed = 0.0
	elif at < least:
		at = least
		speed = maxf(speed, 0.0)
	elif at > most:
		at = most
		speed = minf(speed, 0.0)
	_press(a, n, at - SKIN * a.body.px, speed, _reach(ha, n) - at)
	_press(b, -n, -at - SKIN * b.body.px, -speed, _reach(hb, -n) + at)
	if gap > 0.0:
		_facing.erase(pair)
		return
	_facing[pair] = n
	var closing := (va - vb).dot(n)
	if closing > 0.0:
		a.bumped_into(closing)
		b.bumped_into(closing)
	if absf(n.y) > 0.6:
		var top := a if n.y > 0.0 else b
		var under := b if top == a else a
		if not top.body.grounded:
			var side := signf(top.position.x - under.position.x)
			top.body.soft.add_velocity(Vector3((side if side != 0.0 else 1.0) * SLIDE_OFF * sqrt(top.body.px) * delta, 0.0, 0.0))
	elif a.pal == b and closing > HUG_SPEED * sqrt(minf(a.body.px, b.body.px)) and _hug_cd <= 0.0 \
			and _can_hug(a) and _can_hug(b):
		_hug(a, b)


func _press(s: Slime, n: Vector2, at: float, speed: float, depth: float) -> void:
	var f := SoftBody.Surface.new()
	f.normal = Vector3(n.x, -n.y, 0.0)
	f.offset = at
	f.speed = speed
	f.depth = maxf(depth + SKIN * s.body.px, 0.0)
	s.body.squeezed += f.depth / (2.0 * SlimeBody.HALF_W * s.body.px) * (absf(n.x) - absf(n.y))
	s.body.soft.surfaces.append(f)


## How near (along `n`) the surface can come to `s`, whose shape is `hull`:
## it keeps THIN of its size, measured from the floor or wall behind it.
func _thinnest(s: Slime, hull: PackedVector2Array, n: Vector2) -> float:
	var room := s.body.bounds()
	var back := INF
	for p in hull:
		back = minf(back, p.clamp(room.position, room.end).dot(n))
	return back + THIN * (_reach(hull, n) + _reach(hull, -n))


## How far `hull` reaches in direction `way`.
static func _reach(hull: PackedVector2Array, way: Vector2) -> float:
	var most := -INF
	for p in hull:
		most = maxf(most, p.dot(way))
	return most


static func _bounds(hull: PackedVector2Array) -> Rect2:
	var r := Rect2(hull[0], Vector2.ZERO)
	for p in hull:
		r = r.expand(p)
	return r


## Its speed, screen pixels/second (y down).
func _vel(s: Slime) -> Vector2:
	var v := s.body.soft.com_vel
	return Vector2(v.x, -v.y)



# ---------------------------------------------------------------- Hugs


func _can_hug(s: Slime) -> bool:
	var st := s.brain.state
	if st == SlimeBrain.State.SLEEP or st == SlimeBrain.State.HELD:
		return false
	var a := s.brain.activity
	return a == null or not SlimeActivityCatalog.GAMES.has(a.name)


func _hug(a: Slime, b: Slime) -> void:
	_hug_cd = HUG_REST
	var seconds := randf_range(HUG_TIME.x, HUG_TIME.y)
	var ha := HugActivity.new(a, b, seconds)
	var hb := HugActivity.new(b, a, seconds)
	ha.other = hb
	hb.other = ha
	a.brain.hop_chain = 0
	b.brain.hop_chain = 0
	a.brain.start_activity(ha)
	b.brain.start_activity(hb)
	var mid := (a.body.head() + b.body.head()) * 0.5
	a.felt_love.emit(mid, 2)
	if not a.speech.is_saying() and not b.speech.is_saying():
		(a if randf() < 0.5 else b).say(["Hug!", "Squish!", "Gotcha!", "Hehe!"].pick_random(), 1.5)


## Whether hugging (the act it's in).
static func hugging(s: Slime) -> bool:
	return s.brain.activity is HugActivity


# ---------------------------------------------------------------- Hello


func _greet(a: Slime, b: Slime, delta: float) -> void:
	var w := maxf(a.body.rect.size.x, b.body.rect.size.x)
	var d := absf(a.position.x - b.position.x)
	if not _greeted and d > GREET_NEAR * w:
		# Just come to visit: it hurries over to say hi.
		var guest := a if a.host != null else b
		var other := b if guest == a else a
		if _free(guest):
			guest.brain.chain_dir = signf(other.position.x - guest.position.x)
			guest.brain.hop_chain = 1
			guest.brain.hop(guest.brain.chain_dir, 0.85)
		return
	if d > FAR * w:
		_apart_t += delta
		return
	if d > GREET_NEAR * w or (_greeted and _apart_t < APART):
		return
	for s: Slime in [a, b]:
		if s.brain.state == SlimeBrain.State.SLEEP or s.brain.state == SlimeBrain.State.HELD:
			return
	_greeted = true
	_apart_t = 0.0
	for s: Slime in [a, b]:
		var other := b if s == a else a
		s.gaze.glance = Vector2(signf(other.position.x - s.position.x), -0.15)
		s.feelings.happy = 1.5
		s.felt_love.emit(s.body.head(), 2)
		if _free(s):
			s.brain.start_hop(Vector2(0.0, -360.0 * sqrt(s.body.px)))  # A little hop for joy.


## Standing about with nothing on: free to say hi or go for a stroll.
func _free(s: Slime) -> bool:
	return s.brain.state == SlimeBrain.State.IDLE and s.brain.activity == null and s.body.grounded \
		and not s.hovered and s.brain.target_food == null and s.brain.hop_chain == 0 \
		and s.feelings.chew <= 0.0 and s.needs.energy > 15.0


# ---------------------------------------------------------------- Strolls


func _wander(a: Slime, b: Slime, delta: float) -> void:
	if _follower != null:
		_follow_t -= delta
		if _follow_t <= 0.0:
			var f := _follower
			_follower = null
			if _free(f):
				f.brain.chain_dir = _follow_dir
				f.brain.hop_chain = _follow_hops - 1
				f.brain.hop(_follow_dir, 0.6)
		return
	var w := maxf(a.body.rect.size.x, b.body.rect.size.x)
	if absf(a.position.x - b.position.x) > FAR * w or not (_free(a) and _free(b)):
		return
	_wander_t -= delta
	if _wander_t > 0.0:
		return
	_wander_t = randf_range(WANDER_EVERY.x, WANDER_EVERY.y)
	# Off toward the side with more room (either way, if there's plenty).
	var world := a.world
	var mid := (a.position.x + b.position.x) * 0.5
	var room_l := mid - world.position.x
	var room_r := world.end.x - mid
	var dir := 1.0 if room_r > room_l else -1.0
	if minf(room_l, room_r) > 600.0 * a.ui and randf() < 0.5:
		dir = -dir
	# The one in front leads; the other hops after it.
	var lead := a if (a.position.x - b.position.x) * dir > 0.0 else b
	var hops := randi_range(2, 4)
	lead.brain.chain_dir = dir
	lead.brain.hop_chain = hops - 1
	lead.brain.hop(dir, 0.6)
	_follower = b if lead == a else a
	_follow_t = 0.3
	_follow_dir = dir
	_follow_hops = hops


# ---------------------------------------------------------------- Ball


## One's playing ball: the other comes and joins in.
func _ball(a: Slime, b: Slime, delta: float) -> void:
	_ball_t -= delta
	if _ball_t > 0.0:
		return
	_ball_t = 0.5
	for s: Slime in [a, b]:
		var other := b if s == a else a
		if other.brain.activity_name() == "ball" and _free(s) and s.needs.energy > 20.0 and randf() < 0.6:
			s.brain.offer_toy("ball")
