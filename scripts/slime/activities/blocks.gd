class_name BlocksActivity
extends SlimeActivity
## Building blocks: it tips a pile of wooden blocks out of itself, then
## fetches them one at a time on its head and stacks them into a wobbly
## tower beside it (block_tower.gd). Done, it's very pleased with itself.
##
## Knock the tower down (or pull a block out) and it comes back to it: it
## either proudly builds it up again, or sulks for a bit first.

enum Step { POUR, PICK, BRING, PLACE, ADMIRE, SULK }

const GRAVITY := 2000.0  # The slime's (soft_body.gd), pixels/second².

var _tower: BlockTower
var _step := Step.POUR
var _pour := 0  # Blocks it tips out.
var _poured := 0
var _block := -1  # The block it's after, or carrying.
var _next := 0.0  # When it may hop next.
var _step_t := 0.0  # When the step started.
var _rebuild := false  # Building it up again after it fell (proudly).
var _best := 0  # The tallest the tower got this time.
var _placed := 0


func _init(slime: Slime) -> void:
	super(slime)
	name = "blocks"
	toy = "blocks"


func weight() -> float:
	if s.toys == null or s.needs.energy < 15.0:
		return 0.0
	var tower := s.toys.first("blocks") as BlockTower
	if tower != null:
		return 1.4 if tower.missing() > 0 else 0.0
	return 0.6 if s.needs.energy > 25.0 and s.needs.happiness > 30.0 else 0.0


func _begin() -> void:
	_tower = s.toys.first("blocks") as BlockTower
	_block = -1
	_next = 0.0
	_placed = 0
	_rebuild = false
	if _tower == null:
		_tower = BlockTower.new()
		s.toys.add(_tower)
		_tower.base_x = _pick_base()
		_pour = randi_range(5, 7) + int(_skill() * 2.5)  # Taller towers with practice.
		_poured = 0
		_go(Step.POUR)
	elif _tower.fell:
		# Its tower fell down! Build it again, or sulk?
		_tower.fell = false
		_rebuild = true
		var p := 0.35 + s.needs.happiness / 200.0
		_go(Step.PICK if randf() < p else Step.SULK)
	else:
		_go(Step.PICK)
	_tower.building = _step != Step.SULK
	_best = maxi(_tower.tower().size(), _tower.peak)  # You may be about to knock it down.


func update(_delta: float) -> bool:
	var body := s.body
	var px := body.px
	if _step != Step.POUR and (not is_instance_valid(_tower) or _tower.gone):
		return true
	var since := t - _step_t
	match _step:
		Step.POUR:
			# Out they tumble, one after another.
			brain.face_hint = "focused" if since < 0.5 else "happy"
			body.squash_goal = 0.82
			if _poured < _pour and since >= 0.5 + _poured * 0.14:
				_tip_one()
			if _poured >= _pour and since > 0.5 + _pour * 0.14 + 0.7:
				_go(Step.PICK)
		Step.PICK:
			_check_fallen()
			if _block >= 0 and not _tower.is_loose(_block, _tower.tower()):
				_block = -1
			if _block < 0:
				_block = _nearest_loose()
				if _block < 0:
					if _any_moving():
						return false  # Waits for the blocks to settle.
					_go(Step.ADMIRE)
					return false
			var at := _tower.block_pos(_block)
			brain.face_hint = "happy"
			_look_at(at)
			var reach := body.rect.size.x * 0.5 + _tower.half_size(_block).x + 8.0 * px
			if absf(at.x - body.feet.x) < reach and at.y > body.rect.position.y:
				_tower.carry(_block, _on_head)
				body.soft.squeeze(-2.0)
				_go(Step.BRING)
			elif body.grounded and t >= _next:
				var dir := signf(at.x - body.feet.x)
				if _across(at.x):
					_over_the_tower(at.x)
				else:
					_hop_toward(at.x - dir * (reach - 10.0 * px))
				_next = t + randf_range(0.1, 0.25)
			if since > 10.0:
				return body.grounded  # Can't get at it.
		Step.BRING:
			_check_fallen()
			if not _tower.is_carried(_block):
				_go(Step.PICK)  # You took it!
				return false
			var stand := _stand_x()
			brain.face_hint = "focused"
			_look_at(Vector2(_tower.base_x, _tower.surface(_tower.base_x, 10.0 * px) - 20.0 * px))
			var close := absf(body.feet.x - _tower.base_x) < body.rect.size.x * 0.5 + 200.0 * px
			if body.grounded and (absf(stand - body.feet.x) < 14.0 * px or (close and _in_the_way(stand))):
				# Right here will do (rather than shove a block into its tower).
				var wobble := lerpf(5.0, 1.0, _skill())  # Steadier with practice.
				_tower.place(_block, _tower.base_x + randf_range(-wobble, wobble) * px)
				_go(Step.PLACE)
			elif body.grounded and t >= _next:
				_hop_toward(stand)
				_next = t + randf_range(0.1, 0.25)
			if since > 10.0:
				return body.grounded
		Step.PLACE:
			# Up it goes... careful... careful...
			var dir := signf(_tower.base_x - body.feet.x)
			brain.face_hint = "focused"
			body.lean_goal = dir * 0.12
			body.squash_goal = 1.06
			_look_at(_tower.block_pos(_block))
			if not _tower.is_placing(_block) and since > 0.35:
				_placed += 1
				_block = -1
				_best = maxi(_best, _tower.tower().size())
				_go(Step.PICK)
				_next = t + 0.2
		Step.ADMIRE:
			# Ta-da!
			var top := _tower.surface(_tower.base_x, 10.0 * px)
			_look_at(Vector2(_tower.base_x, top))
			brain.face_hint = "happy"
			body.squash_goal = 1.1 + sin(since * 8.0) * 0.03
			if _n == 0 and since > 0.3:
				_n = 1
				s.feelings.happy = 2.0
				s.needs.cheer(4.0 if _rebuild else 3.0)
				s.felt_love.emit(s.head(), 3 if _rebuild else 2)
				_jump(Vector2(0.0, -(420.0 if _rebuild else 340.0) * sqrt(px)))
			elif _n == 1 and _rebuild and since > 1.1 and body.grounded:
				_n = 2
				_jump(Vector2(0.0, -360.0 * sqrt(px)))  # Again! Look!
			return since > 2.0 and body.grounded
		Step.SULK:
			# Hmph.
			var away := signf(body.feet.x - _tower.base_x)
			brain.face_hint = "sad"
			body.squash_goal = 0.84
			body.lean_goal = away * 0.08
			brain.look_override = Vector2(away * 0.8, 0.55)
			return since > 3.5 and body.grounded
	return t > 90.0 and body.grounded


func finish() -> void:
	if not is_instance_valid(_tower):
		return
	if _block >= 0 and (_tower.is_carried(_block) or _tower.is_placing(_block)):
		var v := s.body.soft.com_vel
		_tower.drop(_block, Vector2(v.x, -v.y))
	if _tower.tower().size() >= 3:
		_tower.built()
	else:
		_tower.building = false
	_tower.fell = false  # It has had its say about that.


func _go(step: Step) -> void:
	_step = step
	_step_t = t
	_n = 0


## Where to build: a little way off to one side, away from the nearer wall.
func _pick_base() -> float:
	var body := s.body
	var gap := body.rect.size.x * 0.5 + 60.0 * body.px
	var lo := s.world.position.x + 50.0 * body.px
	var hi := s.world.end.x - 50.0 * body.px
	var x := body.feet.x + _side * gap
	if x < lo or x > hi:
		x = body.feet.x - _side * gap
	return clampf(x, lo, hi)


## Where it stands to put a block on: right beside the tower, on its side.
func _stand_x() -> float:
	var body := s.body
	var side := signf(body.feet.x - _tower.base_x)
	if side == 0.0:
		side = _side
	var x := _tower.base_x + side * (body.rect.size.x * 0.5 + 34.0 * body.px)
	if x < s.world.position.x + body.rect.size.x * 0.5 or x > s.world.end.x - body.rect.size.x * 0.5:
		x = _tower.base_x - side * (body.rect.size.x * 0.5 + 34.0 * body.px)
	return x


## Where a carried block rides: on its head (or hat).
func _on_head() -> Vector2:
	return s.hold_point() + Vector2(0.0, 2.0 * s.body.px)


## Tips a block out of the top of its head, away from where it'll build.
func _tip_one() -> void:
	var px := s.body.px
	var away := signf(s.body.feet.x - _tower.base_x)
	var dir := away if away != 0.0 else _side
	var v := Vector2(dir * randf_range(60.0, 320.0), -randf_range(480.0, 700.0)) * sqrt(px)
	_tower.add_block(s.top() + Vector2(0.0, -12.0 * px), v)
	s.body.soft.squeeze(-1.5)
	s.body.soft.wobble(dir * 2.0)
	_poured += 1


## Whether getting to `x` means going past the tower.
func _across(x: float) -> bool:
	var here := signf(s.body.feet.x - _tower.base_x)
	return _tower.tower().size() > 0 and here != 0.0 and signf(x - _tower.base_x) != here


## Gets over the tower toward `x`: back up for a run-up, then one big leap,
## high enough that it clears the top all the way across.
func _over_the_tower(x: float) -> void:
	var body := s.body
	var px := body.px
	var dir := signf(x - _tower.base_x)
	var room := body.rect.size.x * 0.5 + 34.0 * px  # Half of it and half of a plank, with a little room.
	var d := room * 1.5
	var from := _tower.base_x - dir * d
	if absf(body.feet.x - from) > 16.0 * px:
		_hop_toward(from)
		return
	var tall := s.world.end.y - _tower.surface(_tower.base_x, 10.0 * px)
	var h := (tall + 20.0 * px) / (1.0 - pow(room / d, 2.0))
	h = minf(h, body.feet.y - s.world.position.y - body.rect.size.y)
	var vy := sqrt(2.0 * GRAVITY * h)
	var air := 2.0 * vy / GRAVITY
	_jump(Vector2((_tower.base_x + dir * d - body.feet.x) / air, -vy))
	s.feelings.happy = 1.0


## Whether a loose block lies between it and `x`: going there, it would
## shove it along the floor.
func _in_the_way(x: float) -> bool:
	var half := s.body.rect.size.x * 0.5
	var dir := signf(x - s.body.feet.x)
	var lead := s.body.feet.x + dir * half  # Its front edge now...
	var reach := x + dir * half  # ...and when it gets there.
	var lo := minf(lead, reach)
	var hi := maxf(lead, reach)
	var tower := _tower.tower()
	for i in _tower.count():
		if i == _block or not _tower.is_loose(i, tower):
			continue
		var p := _tower.block_pos(i)
		var w := _tower.half_size(i).x
		if p.y > s.body.rect.position.y and p.x + w > lo and p.x - w < hi:
			return true
	return false


## The loose block nearest to it, or -1. One past the tower counts as further.
func _nearest_loose() -> int:
	var tower := _tower.tower()
	var best := -1
	var best_d := INF
	for i in _tower.count():
		if not _tower.is_loose(i, tower):
			continue
		var p := _tower.block_pos(i)
		if p.y < s.world.position.y + 40.0 * s.body.px:
			continue
		var d := absf(p.x - s.body.feet.x) + (600.0 if _across(p.x) else 0.0)
		if d < best_d:
			best_d = d
			best = i
	return best


func _any_moving() -> bool:
	return _tower.is_settling()


## Its tower fell down while it was building (you knocked it!).
func _check_fallen() -> void:
	var now := _tower.tower().size()
	if _best >= 3 and now <= _best - 3:
		_best = now
		s.feelings.surprise = 0.6
		_rebuild = true
		if randf() > 0.35 + s.needs.happiness / 200.0:
			if _block >= 0 and _tower.is_carried(_block):
				_tower.drop(_block, Vector2.ZERO)
			_block = -1
			_tower.building = false
			_go(Step.SULK)
