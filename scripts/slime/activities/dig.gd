class_name DigActivity
extends SlimeActivity
## Digs for treasure: it wiggles into the floor, dirt flying, and then...
## found something! Up come coins and gems, flung out to bounce and settle.
## Click them to collect them (treasure.gd).

var _dur := 0.0  # Seconds of digging.
var _finds := 0  # How many things it'll fling up.
var _pile: DirtPile
var _set := 0
var _next := 0.0


func _init(slime: Slime) -> void:
	super(slime)
	name = "dig"
	toy = "treasure"  # Clicking its treasure is joining in.


func weight() -> float:
	if s.toys == null or s.needs.energy < 30.0:
		return 0.0
	return 0.8


func _begin() -> void:
	_dur = randf_range(1.8, 2.6)
	_finds = randi_range(3, 6)
	_set = s.toys.new_set()
	_pile = DirtPile.new()
	var hw := s.body.rect.size.x * 0.5
	var x := clampf(s.body.feet.x - _side * (hw + 22.0 * s.body.px), s.world.position.x + 30.0 * s.ui, s.world.end.x - 30.0 * s.ui)
	_pile.position = Vector2(x, s.world.end.y)
	s.toys.add(_pile, _set)
	_next = 0.0


func update(delta: float) -> bool:
	var body := s.body
	var px := body.px
	if t < _dur:
		# Dig, dig, dig: squat low and wiggle, kicking dirt behind it.
		brain.face_hint = "focused"
		var wave := sin(t * TAU * 4.5)
		body.squash_goal = 0.74 + absf(wave) * 0.06
		body.squash_rate = 26.0
		body.lean_goal = -_side * 0.12 + wave * 0.1
		brain.look_override = Vector2(0.0, 0.8)
		if is_instance_valid(_pile):
			_pile.size = minf(1.0, _pile.size + delta / _dur)
			_pile.touched()
		if t >= _next:
			_next = t + 0.09
			s.dug.emit(Vector2(body.feet.x - _side * body.rect.size.x * 0.3, s.world.end.y - 4.0 * px))
		return false
	var k := t - _dur
	if k < 0.45:
		# Found something!
		s.feelings.surprise = maxf(s.feelings.surprise, 0.3)
		body.squash_goal = 1.15
		return false
	if _n < _finds:
		# Up they come, one after another.
		brain.face_hint = "happy"
		body.squash_goal = 0.9
		if k >= 0.45 + _n * 0.13:
			_fling()
		return false
	brain.face_hint = "happy"
	if _n == _finds:
		_n += 1
		s.feelings.happy = 1.5
		s.needs.cheer(3.0)
		_jump(Vector2(0.0, -360.0 * sqrt(px)))  # A hop for joy.
	return k > 0.45 + _finds * 0.13 + 1.2 and body.grounded


func _fling() -> void:
	var px := s.body.px
	var g := Treasure.new()
	g.type = Treasure.random_kind()
	g.position = Vector2(s.body.feet.x + randf_range(-0.3, 0.3) * s.body.rect.size.x, s.world.end.y - 6.0 * px)
	var dir := _side if randf() < 0.7 else -_side
	g.vel = Vector2(dir * randf_range(120.0, 420.0), -randf_range(650.0, 950.0)) * sqrt(px)
	s.toys.add(g, _set)
	s.body.soft.squeeze(-2.0)
	s.dug.emit(g.position)
	_n += 1
