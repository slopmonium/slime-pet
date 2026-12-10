class_name BirdActivity
extends SlimeActivity
## A bird comes to visit (bird.gd). The slime spots it flying in and then
## holds very, very still, watching it hop about and peck, so as not to scare
## it away. If it keeps still long enough, the bird flies up and perches on
## its head, and it's overjoyed (but daren't move). A snack's crumbs bring
## the bird closer; a fast cursor, or the slime being picked up, frightens it
## off. With practice it gets calmer, and the bird trusts it sooner.

var _bird: Bird
var _bye_t := -1.0  # When the bird left (seconds since start), or -1.
var _love_t := 0.0  # When it next feels a little heart.


func _init(slime: Slime) -> void:
	super(slime)
	name = "bird"
	toy = "bird"


func weight() -> float:
	if s.toys == null:
		return 0.0
	if s.toys.first("bird") != null:
		return 3.0  # It's still here! Keep still...
	return 0.45 if s.needs.happiness > 25.0 and s.needs.energy > 10.0 else 0.0


func _begin() -> void:
	_bye_t = -1.0
	_love_t = 3.0
	_bird = s.toys.first("bird") as Bird
	if _bird == null:
		# Here it comes, from the side with more room.
		var w := s.world
		var feet := s.body.feet.x
		var side := 1.0 if w.end.x - feet > feet - w.position.x else -1.0
		_bird = Bird.new()
		_bird.stay = randf_range(30.0, 50.0)
		s.toys.add(_bird)
		var x := clampf(feet + side * randf_range(110.0, 170.0) * s.body.px, w.position.x + 20.0 * s.ui, w.end.x - 20.0 * s.ui)
		var from := Vector2(w.end.x + 30.0 * s.ui if side > 0.0 else w.position.x - 30.0 * s.ui, w.end.y - randf_range(220.0, 320.0) * s.ui)
		_bird.arrive(from, x)
	_bird.perch = func() -> Vector2: return s.hold_point()
	_bird.trust_rate = lerpf(1.0 / 10.0, 1.0 / 4.0, _skill())  # Calmer with practice.


func update(_delta: float) -> bool:
	var body := s.body
	if not is_instance_valid(_bird) or _bird.mode == Bird.Mode.LEAVE:
		# Off it goes.
		if _bye_t < 0.0:
			_bye_t = t
			var frightened := is_instance_valid(_bird) and _bird.scared
			if frightened:
				s.say("Aww...", 1.6)
			else:
				s.say(["Bye bye!", "Come again!"].pick_random(), 1.6)
				s.needs.cheer(1.0)
		brain.face_hint = "sad" if is_instance_valid(_bird) and _bird.scared else "happy"
		if is_instance_valid(_bird):
			_look_at(_bird.head())
		return t - _bye_t > 2.0 and body.grounded
	_bird.touched()
	# Very, very still: no hops, barely breathing, eyes on the bird.
	body.squash_goal = 1.0
	body.lean_goal = 0.0
	if _bird.mode == Bird.Mode.HEAD:
		brain.face_hint = "content"
		brain.look_override = Vector2(sin(t * 0.7) * 0.2, -1.0)
		s.feelings.happy = maxf(s.feelings.happy, 0.8)
		if t >= _love_t:
			_love_t = t + randf_range(4.0, 7.0)
			s.felt_love.emit(s.head(), 1)
			s.needs.cheer(1.5)
	else:
		brain.face_hint = "happy" if _bird.mode == Bird.Mode.FLY or _bird.trust > 0.5 else "content"
		_look_at(_bird.head())
	if t > 80.0:
		_bird.leave(false)  # Time to go, little bird.
	return false


func finish() -> void:
	if is_instance_valid(_bird):
		_bird.perch = Callable()  # It won't stay on a head that's off doing something else.
