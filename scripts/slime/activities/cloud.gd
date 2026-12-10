class_name CloudActivity
extends SlimeActivity
## Rain cloud: it puffs up its cheeks and blows out a little rain cloud,
## then plays in the rain: it hops about splashing in the puddles, and
## stands under the rain for a shower, eyes closed, before shaking itself
## dry. It follows the cloud if you move it.

var _cloud: RainCloud
var _dur := 0.0
var _next := 0.0
var _showered := 0.0  # Seconds spent in the rain.
var _shower_for := 0.0  # How long it'll stand in the rain.
var _stepped_out := false
var _splashes := 0


func _init(slime: Slime) -> void:
	super(slime)
	name = "cloud"
	toy = "cloud"


func weight() -> float:
	if s.toys == null or s.needs.energy < 15.0:
		return 0.0
	var c := s.toys.first("cloud") as RainCloud
	if c != null:
		return 1.5 if c.is_raining() or not c.puddles().is_empty() else 0.0
	return 0.7 if s.needs.happiness > 30.0 else 0.0


func _begin() -> void:
	_cloud = s.toys.first("cloud") as RainCloud
	_dur = randf_range(14.0, 20.0)
	_next = 0.0 if _cloud != null else 1.1
	_showered = 0.0
	_shower_for = randf_range(3.5, 5.5)
	_stepped_out = false
	_splashes = 0


func update(delta: float) -> bool:
	var body := s.body
	var px := body.px
	if _cloud == null:
		# Puffs up its cheeks... and blows out a cloud, which floats up and
		# off to one side.
		brain.face_hint = "puff"
		body.puff_goal = 1.0 + 0.2 * smoothstep(0.0, 0.9, t)
		if t < 0.9:
			return false
		_cloud = RainCloud.new()
		_cloud.position = s.head() + Vector2(0.0, -10.0 * px)
		_cloud.vel = Vector2(_side * randf_range(200.0, 320.0), -460.0) * px
		s.toys.add(_cloud)
		body.soft.squeeze(-3.0)
		s.feelings.happy = 1.0
		_next = t + 0.8
		return false
	if not is_instance_valid(_cloud) or _cloud.gone:
		return body.grounded and t > 1.5
	var wet := s.feelings.wet > 0.0
	if wet:
		_showered += delta
	if _showered > _shower_for:
		if wet:
			# That'll do: out of the rain...
			brain.face_hint = "happy"
			if body.grounded and not _stepped_out:
				_stepped_out = true
				var away := signf(body.feet.x - _cloud.position.x)
				_hop_toward(body.feet.x + (away if away != 0.0 else _side) * 150.0 * px)
			return false
		if body.grounded:
			brain.play("shake")  # ...and shake off.
		return false
	if wet and body.grounded and not _cloud.held:
		# A shower! Eyes closed, a happy little sway.
		brain.face_hint = "content"
		body.squash_goal = 0.95 + sin(t * 3.0) * 0.03
		body.lean_goal = sin(t * 2.2) * 0.06
		brain.look_override = Vector2(0.0, -0.6)
		if absf(_cloud.position.x - body.feet.x) > body.rect.size.x * 0.35 and t >= _next:
			_hop_toward(_cloud.position.x)  # Shuffles along under it.
			_next = t + 0.5
		return false
	_look_at(_cloud.position)
	brain.face_hint = "happy"
	if t >= _dur and body.grounded:
		return true
	if not body.grounded or t < _next:
		return false
	var puddles := _cloud.puddles()
	if not puddles.is_empty() and (_splashes < 3 or not _cloud.is_raining()):
		# Splash! Into a puddle: a hop to it, then a jump in place.
		var x: float = puddles[randi() % mini(2, puddles.size())]
		if absf(x - body.feet.x) < 20.0 * px:
			_jump(Vector2(0.0, -randf_range(480.0, 600.0)) * sqrt(px))
			s.feelings.happy = 1.0
			_splashes += 1
			_next = t + randf_range(0.3, 0.6)
		else:
			_hop_toward(x)
			_next = t + randf_range(0.15, 0.3)
	elif _cloud.is_raining():
		_hop_toward(_cloud.position.x)  # Under the rain.
		_next = t + randf_range(0.2, 0.4)
	else:
		return t > 1.5  # Nothing left to play in.
	return false
