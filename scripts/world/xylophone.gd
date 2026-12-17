class_name Xylophone
extends Toy
## A little xylophone on short legs: eight rainbow bars on a wooden frame,
## longest (lowest, C) on the left to shortest (C an octave up) on the right.
## Hit a bar and it rings (Tones.bar(), the only sound in the game; the
## Sound setting mutes it) and a note floats up (Toy.happened "note"). The
## slime plays tunes on it with its jelly arm (xylophone.gd in activities/).
## Click a bar to play it yourself: your notes are kept (`yours`), with when
## you played them, so the slime can play them back to you. Slimelings hop
## along the bars (surface_at(), landed_on(), and their game, KidPlay).

const WIDTH := 150.0  # Across the bars (pixels at ui 1).
const BARS := 8
const COLORS: Array[Color] = [Color(1.0, 0.42, 0.42), Color(1.0, 0.6, 0.3), Color(1.0, 0.82, 0.3), Color(0.55, 0.85, 0.35),
		Color(0.3, 0.78, 0.7), Color(0.38, 0.62, 1.0), Color(0.6, 0.48, 0.95), Color(1.0, 0.5, 0.75)]
const FRAME := Color(0.55, 0.36, 0.22)
const LEGS := 12.0  # How high the frame stands (pixels at ui 1).
const VOLUME_DB := -5.0
const TILT := deg_to_rad(40.0)  # How far the frame is tipped back toward you.

## Your notes, oldest first: [bar, when (its age, seconds)].
var yours: Array = []

var _ring: PackedFloat32Array  # How hard each bar is still ringing (0-1).
var _players: Array[AudioStreamPlayer] = []


func _init() -> void:
	kind = "xylophone"
	built_from_parts = true
	grabbable = false
	lifetime = 40.0
	play_limit = 140.0
	_ring.resize(BARS)


func _ready() -> void:
	for i in BARS:
		var p := AudioStreamPlayer.new()
		p.stream = Tones.bar(i)
		p.volume_db = VOLUME_DB
		add_child(p)
		_players.append(p)


## Seconds since it came out (the clock `yours` is timed by).
func clock() -> float:
	return _age


## Where the middle of bar `i` is, along the top (window pixels).
func bar_top(i: int) -> Vector2:
	var x := position.x + lerpf(-0.43, 0.43, i / float(BARS - 1)) * WIDTH * ui
	return Vector2(x, position.y - (LEGS + 4.0) * ui - _bar_len(i) * 0.5)


## How long bar `i` is, front to back as seen (pixels).
func _bar_len(i: int) -> float:
	return lerpf(46.0, 24.0, i / float(BARS - 1)) * ui


## The bar under `p`, or -1.
func bar_at(p: Vector2) -> int:
	var half := WIDTH * ui / (BARS - 1) * 0.5
	for i in BARS:
		var c := bar_top(i)
		if absf(p.x - c.x) <= half and absf(p.y - c.y) <= _bar_len(i) * 0.5 + 8.0 * ui:
			return i
	return -1


## Hits bar `i`: it rings. `by_you`: you played it (it's kept in `yours`).
## The bar under `x` for something standing on it (a slimeling), or -1.
func bar_under(x: float) -> int:
	if gone or absf(x - position.x) > WIDTH * ui * 0.43 + 9.0 * ui:
		return -1
	var first := bar_top(0).x
	return clampi(roundi((x - first) / (bar_top(1).x - first)), 0, BARS - 1)


## A slimeling can stand on the bars.
func surface_at(x: float, feet: float) -> float:
	var i := bar_under(x)
	if i < 0:
		return INF
	var top := bar_top(i).y
	return top if feet <= top else INF


## Something came down on a bar: ding!
func landed_on(at: Vector2, _impact: float, _by: Toy) -> Vector2:
	var i := bar_under(at.x)
	if i >= 0 and absf(bar_top(i).y - at.y) < 6.0 * ui:
		strike(i)
	return Vector2.ZERO


func kid_game(kid: Slimeling) -> KidGame:
	return KidPlay.new(self, kid)


## A slimeling's game (kid_game.gd): it gets on at the nearer end and hops
## along the bars (each landing plays one, landed_on()), turning at the
## ends, then jumps off.
class KidPlay extends KidGame:
	var notes := 0
	var most := randi_range(6, 12)
	var dir := 1

	func next_move() -> void:
		var xy := toy as Xylophone
		var u := xy.ui
		var on := xy.bar_under(kid.position.x)
		if on >= 0 and absf(xy.bar_top(on).y - kid.feet()) < 4.0 * u:
			if notes >= most:
				kid.leap_onto(Vector2(xy.position.x + dir * (Xylophone.WIDTH * 0.5 + 40.0) * u, kid.world.end.y), 25.0 * u)  # Off the end.
				done = true
				kid.wait(0.6)
				return
			var next := on + dir
			if next < 0 or next >= Xylophone.BARS:
				dir = -dir
				next = on + dir
			if randf() < 0.15:
				next = on  # The same note again.
			kid.leap_onto(xy.bar_top(next), 16.0 * u)
			kid.wait(randf_range(0.2, 0.45))
			return
		# Gets on at the nearer end.
		var first := 0 if kid.position.x < xy.position.x else Xylophone.BARS - 1
		dir = 1 if first == 0 else -1
		var bar := xy.bar_top(first)
		var spot := bar.x - dir * 45.0 * u
		if kid.near(spot, 22.0 * u):
			kid.leap_onto(bar, 30.0 * u)
			kid.wait(0.5)
		else:
			kid.hop_to(spot)

	func landed(at: Vector2, _speed: float, bounce: Vector2) -> Vector2:
		var xy := toy as Xylophone
		var i := xy.bar_under(at.x)
		if i >= 0 and absf(xy.bar_top(i).y - at.y) < 6.0 * xy.ui:
			notes += 1
		return bounce


func strike(i: int, by_you := false) -> void:
	if i < 0 or i >= BARS or gone:
		return
	_ring[i] = 1.0
	var p := _players[i] if i < _players.size() else null
	if p != null:
		p.play()
	happened.emit(&"note", bar_top(i) + Vector2(0.0, -_bar_len(i) * 0.5), i)
	touched(by_you)
	if by_you:
		yours.append([i, _age])
		if yours.size() > 16:
			yours.pop_front()


func tick(delta: float) -> void:
	for i in BARS:
		_ring[i] = maxf(0.0, _ring[i] - delta * 3.0)
	var hw := WIDTH * 0.5 * ui + 10.0 * ui
	position.x = clampf(position.x, world.position.x + hw, world.end.x - hw)
	position.y = world.end.y


func click(at: Vector2) -> void:
	strike(bar_at(at), true)


func is_busy() -> bool:
	for r in _ring:
		if r > 0.0:
			return true
	return false


func reach() -> float:
	return WIDTH * 0.5 * ui


func hit(p: Vector2, slop: float) -> bool:
	var d := p - position
	return absf(d.x) <= WIDTH * 0.5 * ui + 8.0 * ui + slop and d.y < 2.0 * ui + slop and d.y > -(LEGS + 50.0) * ui - slop


func collect_regions(out: Array[PackedVector2Array]) -> void:
	if alpha() <= 0.0:
		return
	var r := Rect2(position + Vector2(-WIDTH * 0.5 * ui - 10.0 * ui, -(LEGS + 50.0) * ui), Vector2(WIDTH * ui + 20.0 * ui, (LEGS + 52.0) * ui))
	out.append(Shapes.rect(Rect2((r.position / 2.0).round() * 2.0, (r.size / 2.0).round() * 2.0)))


func _draw() -> void:
	_draw_parts()


## Its shapes (Flat3D): a wooden frame on four legs, tipped back toward
## you (TILT) so you see the bars' tops, two round rails coming together
## toward the short end, and the bars lying across them on little pins.
## Each bar's middle is where bar_top() says.
func parts() -> Array[Flat3D.Part]:
	var pop := minf(_age * 5.0, 1.0)
	var k := 0.3 + 0.7 * pop + sin(pop * PI) * 0.2
	var u := ui * k
	var out: Array[Flat3D.Part] = []
	var turn := Basis(Vector3.RIGHT, TILT)
	var back := turn * Vector3.FORWARD  # Up the slope, away from you.
	var up := turn * Vector3.UP
	var per := _per_pixel()
	var front := Vector3(0.0, (LEGS + 4.0) * u, 0.0)
	var bw := WIDTH * u / (BARS - 1) * 0.78
	var half := WIDTH * 0.5 * u
	# The rails: one near the front, one under the bars' far ends.
	var rail_r := 2.2 * u
	var drop := -up * (2.0 * u + rail_r)
	var near_l := front + Vector3(-half - 9.0 * u, 0, 0) + back * 5.0 * u * per + drop
	var near_r := front + Vector3(half + 9.0 * u, 0, 0) + back * 5.0 * u * per + drop
	var far_l := front + Vector3(-half - 9.0 * u, 0, 0) + back * (_bar_len(0) * k - 6.0 * u) * per + drop
	var far_r := front + Vector3(half + 9.0 * u, 0, 0) + back * (_bar_len(BARS - 1) * k - 6.0 * u) * per + drop
	# Legs, splayed a little, from the floor to under each rail's ends.
	for end: Vector3 in [far_l, far_r, near_l, near_r]:
		var foot := Vector3(end.x + signf(end.x) * 3.0 * u, 0.0, end.z)
		out.append(Flat3D.rod(foot, end, 1.6 * u, FRAME.darkened(0.15)))
	out.append(Flat3D.rod(far_l, far_r, rail_r, FRAME))
	out.append(Flat3D.rod(near_l, near_r, rail_r, FRAME))
	# The frame is all under the bars: drawn flat, it goes first (the front
	# rail's middle is nearer you than the bars' middles, up the slope).
	for part in out:
		part.bias = -200.0
	for i in BARS:
		var len := _bar_len(i) * k * per
		var shake := sin(_age * 70.0 + i) * _ring[i] * 1.2 * u
		var x := lerpf(-0.43, 0.43, i / float(BARS - 1)) * WIDTH * u
		var mid := Vector3(x + shake, front.y, front.z) + back * len * 0.5 - up * _ring[i] * 1.2 * u
		var col := COLORS[i].lerp(Color.WHITE, snappedf(_ring[i], 0.1) * 0.35)
		out.append(Flat3D.box(mid, Vector3(bw, 3.6 * u, len), col, turn, 0.4))
		# Pins where it rests on the rails.
		for f in [5.0 * u * per, len - 6.0 * u * per]:
			var pin := Flat3D.ball(Vector3(x + shake, front.y, front.z) + back * f + up * 1.9 * u, 1.1 * u, Color(0.9, 0.9, 0.95))
			pin.outline = false
			pin.bias = 100.0
			out.append(pin)
	return out


## 3D length along the slope for each pixel of length as drawn.
static func _per_pixel() -> float:
	return 1.0 / (sin(TILT) + cos(TILT) * tan(Flat3D.ELEVATION))
