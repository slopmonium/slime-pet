class_name Xylophone
extends Toy
## A little xylophone on short legs: eight rainbow bars on a wooden frame,
## longest (lowest, C) on the left to shortest (C an octave up) on the right.
## Hit a bar and it rings (Tones.bar(), the only sound in the game; the
## Sound setting mutes it) and a note floats up (Toy.happened "note"). The
## slime plays tunes on it with its jelly arm (xylophone.gd in activities/).
## Click a bar to play it yourself: your notes are kept (`yours`), with when
## you played them, so the slime can play them back to you.

const WIDTH := 150.0  # Across the bars (pixels at ui 1).
const BARS := 8
const COLORS: Array[Color] = [Color(1.0, 0.42, 0.42), Color(1.0, 0.6, 0.3), Color(1.0, 0.82, 0.3), Color(0.55, 0.85, 0.35),
		Color(0.3, 0.78, 0.7), Color(0.38, 0.62, 1.0), Color(0.6, 0.48, 0.95), Color(1.0, 0.5, 0.75)]
const FRAME := Color(0.55, 0.36, 0.22)
const LEGS := 12.0  # How high the frame stands (pixels at ui 1).
const VOLUME_DB := -5.0

## Your notes, oldest first: [bar, when (its age, seconds)].
var yours: Array = []

var _ring: PackedFloat32Array  # How hard each bar is still ringing (0-1).
var _players: Array[AudioStreamPlayer] = []


func _init() -> void:
	kind = "xylophone"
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
	var a := alpha()
	var pop := minf(_age * 5.0, 1.0)
	var k := 0.3 + 0.7 * pop + sin(pop * PI) * 0.2
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	var u := ui
	var ink := Color(0.25, 0.2, 0.3, 0.9 * a)
	var half := WIDTH * 0.5 * u
	var top := -(LEGS + 4.0) * u
	# Legs.
	for sx: float in [-1.0, 1.0]:
		for f: float in [0.0, 1.0]:
			var x := sx * (half + 4.0 * u) - sx * f * 6.0 * u
			draw_line(Vector2(x, top + 2.0 * u), Vector2(x - sx * 2.0 * u, 0.0), ink, 3.6 * u)
			draw_line(Vector2(x, top + 2.0 * u), Vector2(x - sx * 2.0 * u, -1.0 * u), Color(FRAME.darkened(0.15), a), 1.8 * u)
	# The two rails the bars lie across: they come together toward the short end.
	var near_y := top - 4.0 * u
	var far_l := top - _bar_len(0) + 6.0 * u
	var far_r := top - _bar_len(BARS - 1) + 6.0 * u
	for rail: Array in [[Vector2(-half - 8.0 * u, near_y), Vector2(half + 8.0 * u, near_y)], [Vector2(-half - 8.0 * u, far_l), Vector2(half + 8.0 * u, far_r)]]:
		draw_line(rail[0], rail[1], ink, 6.0 * u)
		draw_line(rail[0], rail[1], Color(FRAME, a), 3.6 * u)
		draw_line(rail[0] + Vector2(0, -0.8 * u), rail[1] + Vector2(0, -0.8 * u), Color(FRAME.lightened(0.25), a), 1.0 * u)
	# The bars.
	var bw := WIDTH * u / (BARS - 1) * 0.78
	for i in BARS:
		var c := bar_top(i) - position
		var len := _bar_len(i)
		var shake := sin(_age * 70.0 + i) * _ring[i] * 1.2 * u
		var r := Rect2(c + Vector2(-bw * 0.5 + shake, -len * 0.5 + _ring[i] * 1.5 * u), Vector2(bw, len))
		draw_colored_polygon(Shapes.chamfer_rect(r.grow(1.6 * u), 3.0 * u), ink)
		var col := COLORS[i].lerp(Color.WHITE, _ring[i] * 0.35)
		draw_colored_polygon(Shapes.chamfer_rect(r, 2.4 * u), Color(col, a))
		draw_line(r.position + Vector2(2.2 * u, 2.5 * u), Vector2(r.position.x + 2.2 * u, r.end.y - 2.5 * u), Color(1, 1, 1, 0.45 * a), 1.4 * u)
		# Pins where it rests on the rails.
		for y: float in [r.end.y - 4.0 * u, r.position.y + 5.0 * u]:
			draw_circle(Vector2(r.get_center().x, y), 1.3 * u, Color(0.9, 0.9, 0.95, 0.9 * a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
