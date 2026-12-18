class_name SlimeFriends
extends RefCounted
## What slimes out together do with each other (main.gd runs it while more
## than one is out):
##
## * They bump instead of passing through each other: pushed apart, sharing
##   their speed by size, dented where they meet. One landing on the other's
##   head bounces off it. One you're holding pushes the other along.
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
## How much of the narrower one's width they sink into each other before
## they push apart (jelly gives a little).
const GIVE := 0.1
const BOUNCE := 0.25  # Share of their closing speed they bounce apart with.
const GREET_NEAR := 2.4  # Body widths between them: close enough to say hi.
const APART := 20.0  # Seconds apart before they greet again.
const FAR := 3.5  # Body widths: farther than this counts as apart.
const WANDER_EVERY := Vector2(14.0, 28.0)  # Seconds between strolls.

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
	for i in slimes.size():
		for j in range(i + 1, slimes.size()):
			_collide(slimes[i], slimes[j])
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


# ---------------------------------------------------------------- Bumping


func _collide(a: Slime, b: Slime) -> void:
	var ra := a.body.rect
	var rb := b.body.rect
	if not ra.intersects(rb):
		return
	var left := a if ra.get_center().x <= rb.get_center().x else b
	var right := b if left == a else a
	var rl := left.body.rect
	var rr := right.body.rect
	var vl := _vel(left)
	var vr := _vel(right)
	# One on top of the other (the bottom of one above the other's middle):
	# the one above bounces off the other's head, and slides off sideways.
	var top: Slime = null
	if rl.end.y < rr.get_center().y:
		top = left
	elif rr.end.y < rl.get_center().y:
		top = right
	if top != null:
		var under := right if top == left else left
		var vt := _vel(top)
		if vt.y > 60.0:
			var side := signf(top.body.rect.get_center().x - under.body.rect.get_center().x)
			if side == 0.0:
				side = 1.0 if randf() < 0.5 else -1.0
			var at := Vector2(top.position.x, top.body.rect.end.y)
			top.nudged(Vector2.ZERO, Vector2(side * 160.0 * sqrt(top.body.px), -vt.y * 1.55), at, 0.0)
			under.nudged(Vector2.ZERO, Vector2.ZERO, at, vt.y)
		return
	var pen := rl.end.x - rr.position.x - GIVE * minf(rl.size.x, rr.size.x)
	if pen <= 0.0:
		return
	var ml := _mass(left)
	var mr := _mass(right)
	var at := Vector2((rl.end.x + rr.position.x) * 0.5, (maxf(rl.position.y, rr.position.y) + minf(rl.end.y, rr.end.y)) * 0.5)
	var closing := vl.x - vr.x
	var dvl := 0.0
	var dvr := 0.0
	if closing > 0.0:
		var j := (1.0 + BOUNCE) * closing / (1.0 / ml + 1.0 / mr)
		dvl = -j / ml
		dvr = j / mr
	left.nudged(Vector2(-pen * mr / (ml + mr), 0.0), Vector2(dvl, 0.0), at, closing)
	right.nudged(Vector2(pen * ml / (ml + mr), 0.0), Vector2(dvr, 0.0), at, closing)
	if left.pal == right and closing > HUG_SPEED * sqrt(minf(left.body.px, right.body.px)) and _hug_cd <= 0.0 \
			and _can_hug(left) and _can_hug(right):
		_hug(left, right)


## Its speed, screen pixels/second (y down).
func _vel(s: Slime) -> Vector2:
	var v := s.body.soft.com_vel
	return Vector2(v.x, -v.y)


## Its weight, for sharing a bump: by size. One you're holding doesn't
## budge.
func _mass(s: Slime) -> float:
	if s.brain.state == SlimeBrain.State.HELD:
		return 1.0e6
	return s.body.px * s.body.px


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
