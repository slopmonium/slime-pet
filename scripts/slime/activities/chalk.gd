class_name ChalkActivity
extends SlimeActivity
## Chalk doodles: it brings out a stick of chalk and, holding it out on a
## stretchy jelly arm, draws a row of doodles along the floor (doodle.gd): a
## heart, a star, a flower, a house, a cat, itself, sometimes a little
## picture of you. Pick up the chalk and draw something yourself, and it
## comes over and adds a smiley to it. With practice its lines get neater.

enum Step { TAKE, GOTO, DRAW, ADMIRE, WATCH }

const GAP := 70.0  # Between doodles (pixels at ui 1).

var _chalk: Chalk
var _step := Step.TAKE
var _step_t := 0.0
var _next := 0.0  # When it may hop next.
var _plan: Array[String] = []  # Doodles still to draw.
var _dir := 1.0  # Which way along the floor its row of doodles goes.
var _row_x := 0.0  # Where the next one goes.
var _doodle: Doodle  # The one it's drawing.
var _spot := Vector2.ZERO  # Where the doodle goes (its bottom middle).
var _what := ""  # What it's drawing ("smiley" for yours).
var _for: Doodle  # Your doodle it's adding a smiley to.
var _drawn := 0


func _init(slime: Slime) -> void:
	super(slime)
	name = "chalk"
	toy = "chalk"


func weight() -> float:
	if s.toys == null or s.needs.energy < 10.0:
		return 0.0
	if _needs_smiley() != null:
		return 3.0  # You drew something!
	if s.toys.first("chalk") != null:
		return 0.9
	return 0.5 if s.needs.happiness > 30.0 else 0.0


func _begin() -> void:
	_chalk = s.toys.first("chalk") as Chalk
	_doodle = null
	_for = null
	_drawn = 0
	_next = 0.0
	_spot = Vector2.ZERO
	var shapes: Array = Doodle.SHAPES.duplicate()
	shapes.erase("you")
	shapes.shuffle()
	_plan.clear()
	for i in randi_range(2, 3):
		_plan.append(shapes[i])
	if randf() < 0.4:
		_plan.insert(randi() % (_plan.size() + 1), "you")  # A picture of you!
	var feet := s.body.feet.x
	_dir = 1.0 if s.world.end.x - feet > feet - s.world.position.x else -1.0
	_row_x = feet + _dir * (s.body.rect.size.x * 0.5 + 60.0 * s.ui)
	if _chalk == null:
		_go(Step.TAKE)
	elif _chalk.held:
		_go(Step.WATCH)  # You're drawing: it comes to watch.
	else:
		_hold()
		_plan_next()


func update(delta: float) -> bool:
	var body := s.body
	var px := body.px
	var since := t - _step_t
	if _step == Step.TAKE:
		# A squeeze, and out comes a stick of chalk, on a little arm.
		brain.face_hint = "focused"
		body.squash_goal = 0.86
		if since < 0.5:
			return false
		_chalk = Chalk.new()
		_chalk.position = _shoulder() + Vector2(_dir * 16.0 * s.ui, -6.0 * s.ui)
		s.toys.add(_chalk)
		body.soft.squeeze(-2.0)
		_hold()
		_plan_next()
		return false
	if not is_instance_valid(_chalk) or _chalk.gone:
		return body.grounded
	_chalk.touched()
	if _chalk.held:
		# You've taken the chalk: it watches what you draw.
		if _step != Step.WATCH:
			_go(Step.WATCH)
		brain.face_hint = "happy"
		_look_at(_chalk.position)
		body.squash_goal = 0.94 + sin(t * 6.0) * 0.03
		return false
	if _step == Step.WATCH:
		if since < 0.4:
			return false
		_hold()
		if not _plan_next():
			return body.grounded
		return false
	if t > 60.0 and _step != Step.DRAW:
		return body.grounded
	match _step:
		Step.GOTO:
			brain.face_hint = "happy"
			var side := _side_of_spot()
			var stand := _spot.x - side * (body.rect.size.x * 0.5 + 30.0 * s.ui)
			_look_at(_spot + Vector2(0.0, -20.0 * s.ui))
			if absf(stand - body.feet.x) < 10.0 * px and body.grounded:
				_start_drawing()
			elif body.grounded and t >= _next:
				_hop_toward(stand)
				_next = t + randf_range(0.1, 0.25)
			if since > 8.0:
				_start_drawing()  # Close enough.
		Step.DRAW:
			if not is_instance_valid(_doodle) or _doodle.gone:
				# Rubbed out before it was finished! Never mind.
				if not _plan_next():
					return body.grounded
				return false
			brain.face_hint = "focused"
			var speed := 70.0 * (1.0 + 0.6 * _skill()) * s.ui
			_doodle.shown = minf(_doodle.shown + speed * delta, _doodle.total())
			_doodle.touched()
			_chalk.position = _chalk.position.lerp(_doodle.tip(), 1.0 - exp(-28.0 * delta))
			_look_at(_chalk.position)
			body.lean_goal = _side_of_spot() * 0.08 + sin(t * 11.0) * 0.02
			body.squash_goal = 0.97 + sin(t * 7.0) * 0.02
			if _doodle.is_done():
				_finished()
		Step.ADMIRE:
			brain.face_hint = "happy"
			body.lean_goal = 0.0
			if is_instance_valid(_doodle):
				_look_at(_doodle.bounds().get_center())
			_chalk.position = _chalk.position.lerp(_rest_point(), 1.0 - exp(-10.0 * delta))
			if since > 0.9:
				if not _plan_next():
					return body.grounded
	if _step == Step.GOTO:
		_chalk.position = _chalk.position.lerp(_rest_point(), 1.0 - exp(-14.0 * delta))
	return false


func finish() -> void:
	s.arm = Callable()
	if is_instance_valid(_chalk):
		_chalk.arm = Callable()  # It drops the chalk.
		_chalk.vel = Vector2.ZERO


## Picks what to draw next: a smiley for your doodle if there's one waiting,
## else the next doodle in its row. Returns false when it's done.
func _plan_next() -> bool:
	_doodle = null
	_for = _needs_smiley()
	if _for != null:
		_what = "smiley"
		_spot = _smiley_spot(_for)
		_go(Step.GOTO)
		return true
	while not _plan.is_empty():
		var x := _row_x
		_row_x += _dir * GAP * s.ui
		if x < s.world.position.x + 30.0 * s.ui or x > s.world.end.x - 30.0 * s.ui:
			_plan.clear()
			break
		if _crowded(x):
			continue
		_what = _plan.pop_front()
		_spot = Vector2(x, s.world.end.y - 3.0 * s.ui)
		_go(Step.GOTO)
		return true
	_go(Step.ADMIRE)
	return false


func _start_drawing() -> void:
	var wobble := lerpf(2.6, 0.5, _skill()) * s.ui  # Neater with practice.
	if _what == "smiley" and is_instance_valid(_for):
		_doodle = _for
		_doodle.shown = _doodle.total()
		var at := _spot - _doodle.position
		for line in Doodle.shape("smiley", 0.85 * s.ui):
			for i in line.size():
				line[i] += at
			_doodle.add_stroke(line, wobble * 0.6)
		_doodle.smiled = true
	else:
		_doodle = Doodle.new()
		_doodle.position = _spot
		_doodle.shown = 0.0
		s.toys.add(_doodle, _chalk.set_id)
		for line in Doodle.shape(_what, s.ui):
			_doodle.add_stroke(line, wobble)
	_chalk.color = _doodle.color
	_go(Step.DRAW)


## Done drawing one: it's pleased (very, with a picture of you, or a smiley
## for yours).
func _finished() -> void:
	_drawn += 1
	s.body.soft.squeeze(2.0)
	s.feelings.happy = maxf(s.feelings.happy, 1.0)
	if _what == "you" or _what == "smiley":
		s.felt_love.emit(s.head(), 2)
		s.needs.cheer(2.0)
	_go(Step.ADMIRE)


## Where the smiley for your doodle `d` goes (its bottom middle): beside it,
## on the side nearer the slime if there's room, or else on top of it.
func _smiley_spot(d: Doodle) -> Vector2:
	var box := d.bounds()
	var k := s.ui
	var near := 1.0 if s.body.feet.x > box.get_center().x else -1.0
	var y := minf(box.position.y + 26.0 * k, s.world.end.y - 3.0 * k)
	var tries: Array[Vector2] = []
	for side: float in [near, -near]:
		tries.append(Vector2(box.end.x + 18.0 * k if side > 0.0 else box.position.x - 18.0 * k, y))
	tries.append(Vector2(box.get_center().x, maxf(box.position.y - 4.0 * k, s.world.end.y - Chalk.BAND * k)))
	for p in tries:
		var smiley := Rect2(p + Vector2(-11.0, -22.0) * k, Vector2(22.0, 22.0) * k)
		if p.x < s.world.position.x + 20.0 * k or p.x > s.world.end.x - 20.0 * k:
			continue
		var clear := true
		for toy_: Toy in s.toys.all("doodle"):
			if toy_ != d and (toy_ as Doodle).bounds().grow(3.0 * k).intersects(smiley):
				clear = false
				break
		if clear:
			return p
	return tries[-1]


## Your doodle that still needs its smiley, if any.
func _needs_smiley() -> Doodle:
	if s.toys == null:
		return null
	for toy_: Toy in s.toys.all("doodle"):
		var d := toy_ as Doodle
		if d.by_you and not d.smiled and d.total() > 20.0 * s.ui:
			var chalk := s.toys.first("chalk") as Chalk
			if chalk == null or not chalk.held:
				return d
	return null


## Whether there's a doodle at `x` already.
func _crowded(x: float) -> bool:
	for toy_: Toy in s.toys.all("doodle"):
		var box := (toy_ as Doodle).bounds()
		if x > box.position.x - 26.0 * s.ui and x < box.end.x + 26.0 * s.ui:
			return true
	return false


## It takes the chalk in its jelly hand.
func _hold() -> void:
	if _chalk.held:
		return
	_chalk.arm = func() -> Array:
		return [_shoulder(), s.body_color(), 5.5 * s.body.px, s.body.rect]
	s.arm = _chalk.arm_shape


## Where its arm comes out: its side, facing what it's drawing.
func _shoulder() -> Vector2:
	var r := s.body.rect
	var side := _side_of_spot()
	return Vector2(r.get_center().x + side * r.size.x * 0.4, r.get_center().y + r.size.y * 0.27)


## Where it holds the chalk when it isn't drawing.
func _rest_point() -> Vector2:
	var r := s.body.rect
	var side := _side_of_spot()
	return Vector2(r.get_center().x + side * (r.size.x * 0.5 + 14.0 * s.ui), r.get_center().y + r.size.y * 0.3)


## Which side of it the doodle is on (1 right, -1 left).
func _side_of_spot() -> float:
	if _step == Step.TAKE or _spot == Vector2.ZERO:
		return _dir
	var d := _spot.x - s.body.feet.x
	return signf(d) if absf(d) > 4.0 else _dir


func _go(step: Step) -> void:
	_step = step
	_step_t = t
