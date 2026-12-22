class_name HugActivity
extends SlimeActivity
## A squish hug with its pal (friends.gd): they bumped into each other hard,
## so they stick together for a few seconds, leaning in and squashed against
## each other, eyes shut happily, with hearts; then they pop apart. The two
## of them run one each (`other`): if either is pulled away, both stop. Never
## picked on its own, so it isn't in the catalog.

var pal: Slime
var other: HugActivity  # Its pal's half of the hug.
var dur := 3.0
var popped := false  # Done: it sprang away.

var _dir := 1.0  # Which side its pal is on.
var _heart_t := 0.0


func _init(slime: Slime, with: Slime, seconds: float) -> void:
	super(slime)
	name = "hug"
	pal = with
	dur = seconds


func counts_as_game() -> bool:
	return false


func _begin() -> void:
	_dir = 1.0 if pal.position.x >= s.position.x else -1.0
	_heart_t = 0.25 if _dir > 0.0 else 0.7  # They take turns with the hearts.
	s.feelings.happy = 1.5
	s.body.soft.squeeze(2.5)
	s.body.soft.wobble(-_dir * 3.0)


func update(delta: float) -> bool:
	if other == null or not is_instance_valid(pal) or pal.brain.activity != other:
		if other != null and other.popped and not popped:
			_pop()  # It sprang away first, this same moment.
		return true  # Its pal was pulled away (picked up, a snack...).
	var body := s.body
	var px := body.px
	var dx := pal.position.x - s.position.x
	if absf(dx) > 2.0:
		_dir = signf(dx)
	# Pressed together: it keeps moving in to its pal (the surface between them,
	# friends.gd, keeps them from passing through each other), squashed flat
	# where they meet.
	var touch := (body.rect.size.x + pal.body.rect.size.x) * 0.5 * 0.82
	var want := _dir * clampf((absf(dx) - touch) * 5.0, -120.0, 320.0) * sqrt(px)
	var vx := body.soft.com_vel.x
	body.soft.add_velocity(Vector3((want - vx) * minf(1.0, 10.0 * delta), 0.0, 0.0))
	var side := Vector2(body.feet.x + _dir * body.rect.size.x * 0.5, body.rect.get_center().y + body.rect.size.y * 0.1)
	body.bump(side, 50.0 * sqrt(px))
	body.squash_goal = 0.9 + sin(t * 5.0) * 0.03
	body.lean_goal = _dir * 0.2
	yaw = _dir * 0.3
	brain.face_hint = "happy"
	_look_at(pal.body.eyes())
	s.needs.cheer(3.0 * delta)
	_heart_t -= delta
	if _heart_t <= 0.0:
		_heart_t = 0.9
		var mid := (body.head() + pal.body.head()) * 0.5
		s.felt_love.emit(mid + Vector2(0.0, -10.0 * px), 1)
	if t >= dur:
		_pop()
		return true
	return false


## Springs away from its pal, with a happy wobble.
func _pop() -> void:
	popped = true
	var px := s.body.px
	s.body.soft.squeeze(-4.0)
	s.body.soft.wobble(-_dir * 5.0)
	s.feelings.happy = 1.5
	_jump(Vector2(-_dir * 230.0, -430.0) * sqrt(px))
