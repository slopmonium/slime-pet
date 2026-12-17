class_name SlimelingsActivity
extends SlimeActivity
## Splits off a few tiny slimes (slimeling.gd): it strains and wobbles, then
## pop, pop, pop! out they hop, and it's a little smaller until they come
## back. It watches them play for a while, like a proud parent. They hop home
## and merge back in by themselves a couple of minutes later. One waiting on
## a seesaw's low end gets a hand: it leaps onto the high end and flings it.

var _count := 0  # How many it splits off.
var _out := 0  # How many it has split off so far.
var _set := 0
var _watch := 0.0  # Seconds it watches them afterwards.
var _next := 0.0
var _helps := 0  # Leaps onto a seesaw for them so far.
var _help_t := 0.0  # Seconds spent getting to the seesaw for them.


func _init(slime: Slime) -> void:
	super(slime)
	name = "slimelings"
	toy = "slimeling"


func weight() -> float:
	if s.toys == null:
		return 0.0
	if s.toys.count("slimeling") > 0:
		return 0.3  # Keeps an eye on them, now and then (they're out a while).
	return 0.6 if s.needs.energy > 25.0 and s.needs.happiness > 45.0 else 0.0


func _begin() -> void:
	var already := s.toys.count("slimeling")
	_count = 0 if already > 0 else randi_range(2, 4)
	_out = 0
	_set = _toy_set("slimeling")
	_watch = randf_range(4.0, 7.0)
	_next = 0.0
	_helps = 0
	_help_t = 0.0


## Only a split counts as a game for its fondness (favourites.gd): watching
## the slimelings it already split off is just keeping an eye on them, and
## you not joining in then shouldn't put it off the game.
func counts_as_game() -> bool:
	return _count > 0


func update(delta: float) -> bool:
	var body := s.body
	var px := body.px
	var split_t := 0.9 if _count > 0 else 0.0
	if t < split_t:
		# Straining... wobble, wobble...
		brain.face_hint = "focused"
		body.squash_goal = 0.84
		body.lean_goal = sin(t * 30.0) * 0.08 * t
		return false
	if _out < _count:
		if t >= split_t + _out * 0.16:
			_split()
		return false
	# Watches them hop about, bouncing along happily.
	var kids := s.toys.all("slimeling")
	if kids.is_empty():
		return body.grounded and t > split_t + 0.5
	var near: Toy = kids[0]
	for k in kids:
		if k.position.distance_to(body.feet) < near.position.distance_to(body.feet):
			near = k
	_look_at(near.position)
	brain.face_hint = "happy"
	body.squash_goal = 1.0 + sin(t * 6.0) * 0.04
	var saw := _waiting_seesaw()
	if saw != null and _helps < 3 and _help_t < 12.0:
		_help_t += delta
		if body.grounded and t >= _next:
			_help_on(saw)
		return false
	if body.grounded and t >= _next and randf() < 0.5:
		_jump(Vector2(0.0, -randf_range(300.0, 380.0) * sqrt(px)))
		_next = t + randf_range(0.8, 1.6)
	elif t >= _next:
		_next = t + 0.5
	return t > split_t + _count * 0.16 + _watch and body.grounded


## A seesaw with a slimeling sitting on its low end, waiting to be flung.
func _waiting_seesaw() -> Seesaw:
	for t in s.toys.all("seesaw"):
		var saw := t as Seesaw
		if saw.load is Slimeling and not saw.held and not saw.gone:
			return saw
	return null


## Hops over to the seesaw's high end and leaps onto it from just past it.
func _help_on(saw: Seesaw) -> void:
	var body := s.body
	var top := saw.end_at(-saw.down)
	var half := body.rect.size.x * 0.5
	var spot := clampf(top.x - saw.down * 45.0 * s.toys.ui, s.world.position.x + half, maxf(s.world.position.x + half, s.world.end.x - half))
	if absf(body.feet.x - spot) > 30.0 * s.toys.ui:
		_hop_toward(spot)
		_next = t + 0.5
		return
	var vy := sqrt(2.0 * SlimeBrain.GRAVITY * ((Seesaw.STAND * 2.0 + 30.0) * s.toys.ui + body.rect.size.y * 0.8))
	var flight := 2.0 * vy / SlimeBrain.GRAVITY * 0.92
	_jump(Vector2(clampf((top.x - body.feet.x) / flight, -900.0, 900.0), -vy))
	body.soft.squeeze(-3.0)
	_helps += 1
	_next = t + flight + 0.6
	_watch = maxf(_watch, t + 2.0)  # Stays to see it fly.


## Pop! A slimeling hops out of its side.
func _split() -> void:
	var body := s.body
	var px := body.px
	var side := -1.0 if _out % 2 == 0 else 1.0
	if _out == 0:
		side = _side
	var kid := Slimeling.new()
	kid.tint = s.body_color
	kid.position = body.body_point(side * 0.75, 0.55)
	kid.vel = Vector2(side * randf_range(160.0, 320.0), -randf_range(380.0, 560.0)) * sqrt(px)
	kid.home_in = randf_range(120.0, 180.0)
	s.toys.add(kid, _set)
	body.soft.squeeze(-2.5)
	body.soft.wobble(side * 4.0)
	s.feelings.happy = 1.2
	_out += 1
	if _out == _count:
		s.felt_love.emit(s.head(), 2)
