class_name SlimelingsActivity
extends SlimeActivity
## Splits off a few tiny slimes (slimeling.gd): it strains and wobbles, then
## pop, pop, pop! out they hop, and it's a little smaller until they come
## back. It watches them play for a while, like a proud parent. They hop home
## and merge back in by themselves later.

var _count := 0  # How many it splits off.
var _out := 0  # How many it has split off so far.
var _set := 0
var _watch := 0.0  # Seconds it watches them afterwards.
var _next := 0.0


func _init(slime: Slime) -> void:
	super(slime)
	name = "slimelings"
	toy = "slimeling"


func weight() -> float:
	if s.toys == null:
		return 0.0
	if s.toys.count("slimeling") > 0:
		return 1.0  # Keeps an eye on them.
	return 0.6 if s.needs.energy > 25.0 and s.needs.happiness > 45.0 else 0.0


func _begin() -> void:
	var already := s.toys.count("slimeling")
	_count = 0 if already > 0 else randi_range(2, 4)
	_out = 0
	_set = _toy_set("slimeling")
	_watch = randf_range(4.0, 7.0)
	_next = 0.0


func update(_delta: float) -> bool:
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
	if body.grounded and t >= _next and randf() < 0.5:
		_jump(Vector2(0.0, -randf_range(300.0, 380.0) * sqrt(px)))
		_next = t + randf_range(0.8, 1.6)
	elif t >= _next:
		_next = t + 0.5
	return t > split_t + _count * 0.16 + _watch and body.grounded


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
	kid.home_in = randf_range(18.0, 30.0)
	s.toys.add(kid, _set)
	body.soft.squeeze(-2.5)
	body.soft.wobble(side * 4.0)
	s.feelings.happy = 1.2
	_out += 1
	if _out == _count:
		s.felt_love.emit(s.head(), 2)
