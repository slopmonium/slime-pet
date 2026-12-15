class_name XylophoneActivity
extends SlimeActivity
## Xylophone: it sets up a little xylophone beside itself (xylophone.gd in
## world/) and plays tunes on it, bonking the bars with its jelly arm and
## bopping along. Now and then it hits a wrong note (less often with
## practice) and winces. Play some notes yourself (click the bars) and it
## listens, then plays them back to you, rhythm and all; get it right... it
## always does, and it's very pleased with itself.

enum Step { SETUP, PLAY, PAUSE, LISTEN, ECHO, BOW }

## Tunes, as bars (0 = C ... 7 = high C) and rests (-1), one beat each.
const TUNES := {
	"Twinkle twinkle": [0, 0, 4, 4, 5, 5, 4, -1, 3, 3, 2, 2, 1, 1, 0],
	"Mary had a little lamb": [2, 1, 0, 1, 2, 2, 2, -1, 1, 1, 1, -1, 2, 4, 4],
	"Ode to joy": [2, 2, 3, 4, 4, 3, 2, 1, 0, 0, 1, 2, 2, -1, 1, 1],
	"Hot cross buns": [2, 1, 0, -1, 2, 1, 0, -1, 0, 0, 0, 0, 1, 1, 1, 1, 2, 1, 0],
	"Scales": [0, 1, 2, 3, 4, 5, 6, 7, -1, 7, 6, 5, 4, 3, 2, 1, 0],
}
const BEAT := 0.34  # Seconds a beat.
const STRIKE := 0.09  # How long the arm takes to come down on a bar.
const YOUR_PAUSE := 1.6  # You've stopped playing once you've paused this long.

var _xylo: Xylophone
var _step := Step.SETUP
var _step_t := 0.0
var _side_to := 1.0  # Which side of it the xylophone is.
var _notes: Array = []  # What it's playing: [bar, at (seconds into it)].
var _i := 0  # The next note.
var _play_t := 0.0  # Seconds into what it's playing.
var _hand_bar := 3.0  # Over which bar its hand is (eases between them).
var _lift := 1.0  # How far up its hand is (1 = raised, 0 = on the bar).
var _tunes := 0
var _max_tunes := 0
var _heard := 0  # How many of your notes it has heard.
var _echoes := 0


func _init(slime: Slime) -> void:
	super(slime)
	name = "xylophone"
	toy = "xylophone"


func weight() -> float:
	if s.toys == null or s.needs.energy < 12.0:
		return 0.0
	if s.toys.first("xylophone") != null:
		return 1.5
	return 0.45 if s.needs.happiness > 25.0 else 0.0


func _begin() -> void:
	_xylo = s.toys.first("xylophone") as Xylophone
	_tunes = 0
	_echoes = 0
	_max_tunes = randi_range(2, 3)
	_lift = 1.0
	if _xylo != null:
		_heard = _xylo.yours.size()
		_side_to = signf(_xylo.position.x - s.body.feet.x)
		if _side_to == 0.0:
			_side_to = 1.0
		s.arm = _arm
	_go(Step.SETUP if _xylo == null else Step.PAUSE)


func update(delta: float) -> bool:
	var body := s.body
	var since := t - _step_t
	if _step == Step.SETUP:
		return _setup(since)
	if not is_instance_valid(_xylo) or _xylo.gone:
		return true
	_xylo.touched()
	_look_at(_xylo.bar_top(roundi(_hand_bar)))
	# Your notes: it stops to listen.
	if _xylo.yours.size() > _heard and _step != Step.ECHO:
		_heard = _xylo.yours.size()
		_go(Step.LISTEN)
	match _step:
		Step.PAUSE:
			brain.face_hint = "happy"
			_ease_hand(delta, 3.5, 1.0)
			if t > 70.0 or _tunes >= _max_tunes and since > 0.8:
				_go(Step.BOW)
			elif since > 1.0:
				_start_tune()
		Step.PLAY, Step.ECHO:
			brain.face_hint = "sing" if _step == Step.PLAY and _i % 6 < 3 else "happy"
			_play(delta)
		Step.LISTEN:
			brain.face_hint = "content"
			body.squash_goal = 0.95 + sin(t * 9.0) * 0.03
			_ease_hand(delta, 3.5, 1.0)
			var last: float = _xylo.yours.back()[1] if not _xylo.yours.is_empty() else -INF
			if _xylo.clock() - last > YOUR_PAUSE:
				_echo_yours()
		Step.BOW:
			brain.face_hint = "happy"
			body.squash_goal = 0.8 if since < 0.5 else 1.0
			_ease_hand(delta, 3.5, 1.0)
			if since > 0.9:
				return true
	return false


## Sets up the xylophone beside it.
func _setup(since: float) -> bool:
	var body := s.body
	brain.face_hint = "focused"
	body.squash_goal = 0.8
	if since < 0.5:
		return false
	var ui := s.toys.ui
	var hw := Xylophone.WIDTH * 0.5 * ui
	var room_r := s.world.end.x - body.feet.x
	var room_l := body.feet.x - s.world.position.x
	var need := body.rect.size.x * 0.5 + hw * 2.0 + 30.0 * ui
	_side_to = _side if minf(room_r, room_l) > need else (1.0 if room_r > room_l else -1.0)
	_xylo = Xylophone.new()
	var x := body.feet.x + _side_to * (body.rect.size.x * 0.5 + hw + 12.0 * ui)
	_xylo.position = Vector2(clampf(x, s.world.position.x + hw + 12.0, s.world.end.x - hw - 12.0), s.world.end.y)
	s.toys.add(_xylo)
	_heard = 0
	_hand_bar = 0.0 if _side_to > 0.0 else Xylophone.BARS - 1.0
	s.arm = _arm
	body.soft.squeeze(-3.0)
	s.feelings.happy = 1.0
	_go(Step.PAUSE)
	return false


## Picks a tune and starts it (a wrong note here and there, fewer with
## practice).
func _start_tune() -> void:
	var title: String = TUNES.keys().pick_random()
	var bars: Array = TUNES[title]
	var wrong := lerpf(0.12, 0.02, _skill())
	_notes.clear()
	for k in bars.size():
		var b: int = bars[k]
		if b < 0:
			continue
		if randf() < wrong:
			b = clampi(b + (1 if randf() < 0.5 else -1), 0, Xylophone.BARS - 1)
		_notes.append([b, k * BEAT, b != bars[k]])
	_tunes += 1
	_begin_notes(Step.PLAY)
	if randf() < 0.5:
		s.say(title + "!", 1.2)


## Plays your notes back, with your rhythm (a little tidied up).
func _echo_yours() -> void:
	var yours: Array = _xylo.yours
	var start := yours.size() - 1
	# Your phrase: back from your last note to the first pause in it.
	while start > 0 and float(yours[start][1]) - float(yours[start - 1][1]) < YOUR_PAUSE:
		start -= 1
	_notes.clear()
	var at := 0.0
	for k in range(start, yours.size()):
		if k > start:
			at += clampf(float(yours[k][1]) - float(yours[k - 1][1]), 0.14, 0.8)
		_notes.append([int(yours[k][0]), at, false])
	_echoes += 1
	_max_tunes = maxi(_max_tunes, _tunes + 1)  # You're playing: it plays on.
	s.say("My turn!", 1.0)
	_begin_notes(Step.ECHO)


func _begin_notes(step: Step) -> void:
	_i = 0
	_play_t = -0.25
	_go(step)


## One frame of playing `_notes`: the hand moves over the next bar in time
## and comes down on it on the beat.
func _play(delta: float) -> void:
	var body := s.body
	_play_t += delta
	body.squash_goal = 1.0 - 0.06 * absf(sin(_play_t * PI / BEAT))  # Bopping along.
	if _i >= _notes.size():
		_ease_hand(delta, _hand_bar, 1.0)
		var end := float(_notes.back()[1]) if not _notes.is_empty() else 0.0
		if _play_t > end + 0.6:
			_finished()
		return
	var note: Array = _notes[_i]
	var due: float = note[1]
	var to := float(note[0])
	var left := due - _play_t
	# Over to the bar, raised; then down onto it.
	_hand_bar = lerpf(_hand_bar, to, 1.0 - exp(-18.0 * delta))
	_lift = clampf(left / STRIKE, 0.0, 1.0) if left < STRIKE else move_toward(_lift, 1.0, delta * 9.0)
	if left <= 0.0:
		_hand_bar = to
		_lift = 0.0
		_xylo.strike(int(to))
		body.soft.squeeze(0.6)
		if note[2]:
			s.feelings.surprise = maxf(s.feelings.surprise, 0.4)  # Oops, wrong one.
			brain.face_hint = "sad"
		_i += 1


func _finished() -> void:
	if _step == Step.ECHO:
		s.say(["Like that?", "Ta-da!", "Again!"].pick_random(), 1.3)
		s.feelings.happy = 1.6
		s.needs.cheer(2.5)
		s.felt_love.emit(s.head(), 2)
	else:
		s.feelings.happy = 1.1
		s.needs.cheer(1.2)
	_go(Step.PAUSE)


## Eases the hand toward bar `bar`, lifted by `lift`.
func _ease_hand(delta: float, bar: float, lift: float) -> void:
	_hand_bar = lerpf(_hand_bar, bar, 1.0 - exp(-6.0 * delta))
	_lift = move_toward(_lift, lift, delta * 4.0)


## Where its hand is: over a bar, raised by `_lift`.
func _hand() -> Vector2:
	var lo := floori(_hand_bar)
	var hi := mini(lo + 1, Xylophone.BARS - 1)
	var p := _xylo.bar_top(lo).lerp(_xylo.bar_top(hi), _hand_bar - lo)
	return p + Vector2(0.0, -(4.0 + 22.0 * _lift) * s.toys.ui)


## Its arm: from its side, up and over to the bar it's playing.
func _arm() -> Array:
	if not is_instance_valid(_xylo):
		return []
	var body := s.body
	var r := body.rect
	var px := body.px
	var shoulder := Vector2(r.get_center().x + _side_to * r.size.x * 0.28, r.get_center().y + r.size.y * 0.15)
	var hand := _hand()
	var pts := PackedVector2Array()
	var radii := PackedFloat32Array()
	# An arch over to the bar, flatter when the bar is close by.
	var reach := clampf(absf(hand.x - shoulder.x) / (60.0 * px), 0.3, 1.0)
	var arch := Vector2(0.0, -(14.0 + 10.0 * _lift) * px * reach)
	for i in 9:
		var u := i / 8.0
		pts.append(shoulder.lerp(hand, u) + arch * sin(u * PI))
		radii.append(lerpf(6.5, 4.2, u) * px if i < 8 else 6.0 * px)  # A round blob for a mallet.
	return [pts, radii]


func finish() -> void:
	s.arm = Callable()


func _go(step: Step) -> void:
	_step = step
	_step_t = t
