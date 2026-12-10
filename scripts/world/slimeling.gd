class_name Slimeling
extends Toy
## A tiny slime, split off from the big one. It hops about on its own,
## bounces off the big slime, and you can pick it up and toss it (it gets a
## bit dizzy). After a while it hops home and merges back in (Toy.happened
## "merge"). It never just fades away: tidied away, it heads home too.

const RADIUS := 15.0
const GRAVITY := 1900.0
const BOUNCE := 0.35

## Returns its colour (the big slime's). Set by the slimelings activity.
var tint := Callable()
var vel := Vector2.ZERO
## Seconds until it heads home.
var home_in := 25.0

var _grounded := false
var _sq := 0.0  # Squash (+) or stretch (-), springing back to 0.
var _sq_v := 0.0
var _hop_t := 0.5
var _going_home := false
var _dizzy := 0.0
var _blink := 0.0
var _blink_t := 2.0
var _face := 1.0  # Which way it's looking.


func _init() -> void:
	kind = "slimeling"
	lifetime = INF  # Goes home instead.
	play_limit = INF
	_hop_t = randf_range(0.4, 1.0)
	_face = -1.0 if randf() < 0.5 else 1.0


func send_away() -> void:
	_going_home = true


func is_busy() -> bool:
	return true


func reach() -> float:
	return RADIUS * ui


func tick(delta: float) -> void:
	_dizzy = maxf(0.0, _dizzy - delta)
	_blink = maxf(0.0, _blink - delta)
	_blink_t -= delta
	if _blink_t <= 0.0:
		_blink = 0.12
		_blink_t = randf_range(1.5, 4.0)
	# The jelly springs back after a squash.
	_sq_v += (-260.0 * _sq - 9.0 * _sq_v) * delta
	_sq = clampf(_sq + _sq_v * delta, -0.45, 0.5)
	if held:
		return
	home_in -= delta
	if home_in <= 0.0:
		_going_home = true
	var r := RADIUS * ui
	vel.y += GRAVITY * delta
	position += vel * delta
	var was := _grounded
	_grounded = false
	if position.y + r >= world.end.y:
		position.y = world.end.y - r
		if vel.y > 260.0 * ui:
			_squash(clampf(vel.y / (1400.0 * ui), 0.15, 0.5))
			if vel.y > 1300.0 * ui:
				_dizzy = 1.6  # Thrown down hard.
			vel.y = -vel.y * BOUNCE
			vel.x *= 0.7
		else:
			if not was:
				_squash(0.2)
			vel = Vector2.ZERO
			_grounded = true
	if position.x - r < world.position.x:
		position.x = world.position.x + r
		vel.x = absf(vel.x) * BOUNCE
	elif position.x + r > world.end.x:
		position.x = world.end.x - r
		vel.x = -absf(vel.x) * BOUNCE
	if position.y - r < world.position.y:
		position.y = world.position.y + r
		vel.y = absf(vel.y) * BOUNCE
	_meet_big_slime()
	if _grounded and _dizzy <= 0.0:
		_hop_t -= delta
		if _hop_t <= 0.0:
			_hop()


## Bounces off the big slime, or (on its way home) merges into it.
func _meet_big_slime() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var info := slime_body()
	var box: Rect2 = info[0]
	if not box.has_area():
		return
	var moved := [position]
	var n := push_out_of(box, position, RADIUS * ui, moved)
	if n == Vector2.ZERO:
		return
	if _going_home:
		happened.emit(&"merge", position, 1.0)
		queue_free()
		return
	position = moved[0]
	var rel := vel - (info[1] as Vector2)
	var into := rel.dot(n)
	if into < 0.0:
		vel -= n * into * 1.6  # Boing.
		_squash(0.25)


func _hop() -> void:
	var px := sqrt(ui)
	var dir := _face
	var info := slime_body()
	var box: Rect2 = info[0]
	if _going_home and box.has_area():
		dir = signf(box.get_center().x - position.x)
		var dx := absf(box.get_center().x - position.x)
		vel = Vector2(dir * clampf(dx * 1.6, 120.0, 380.0), -randf_range(420.0, 560.0)) * px
		_hop_t = randf_range(0.15, 0.35)
	else:
		if randf() < 0.35:
			dir = -dir
		var room := 90.0 * ui
		if position.x < world.position.x + room:
			dir = 1.0
		elif position.x > world.end.x - room:
			dir = -1.0
		if randf() < 0.2:
			vel = Vector2(0.0, -randf_range(420.0, 600.0)) * px  # A happy bounce on the spot.
		else:
			vel = Vector2(dir * randf_range(70.0, 220.0), -randf_range(300.0, 480.0)) * px
		_hop_t = randf_range(0.5, 1.6)
	_face = dir
	_squash(-0.3)


func _squash(amount: float) -> void:
	_sq_v += amount * 14.0
	_sq = clampf(_sq + amount * 0.5, -0.45, 0.5)


func grab(at: Vector2) -> void:
	vel = Vector2.ZERO
	_squash(-0.2)
	super(at)


func drag_to(mouse: Vector2, mouse_vel: Vector2, delta: float) -> void:
	super(mouse, mouse_vel, delta)
	_sq = lerpf(_sq, clampf(-mouse_vel.length() / 3000.0, -0.35, 0.0), 1.0 - exp(-8.0 * delta))
	if absf(mouse_vel.x) > 50.0:
		_face = signf(mouse_vel.x)


func release(mouse_vel: Vector2) -> void:
	vel = mouse_vel.limit_length(2400.0)
	home_in = maxf(home_in, 6.0)  # Again! Again!
	super(mouse_vel)


# ---------------------------------------------------------------- Drawing


func _draw() -> void:
	var a := alpha()
	var col: Color = tint.call() if tint.is_valid() else Color(0.37, 0.84, 0.63)
	var pop := minf(_age * 5.0, 1.0)
	var r := RADIUS * ui * (0.3 + 0.7 * pop + sin(pop * PI) * 0.25)
	var sy := 1.0 - _sq
	var sx := 1.0 / sqrt(maxf(sy, 0.3))
	# A gumdrop: a full, round dome on a flat bottom (its feet are r below
	# its middle), like the big slime.
	var h := 1.45 * r * sy
	var pts := PackedVector2Array()
	var n := 22
	for i in n + 1:
		var t := PI + PI * i / n
		var cx := cos(t)
		var cy := sin(t)
		pts.append(Vector2(signf(cx) * pow(absf(cx), 0.8) * r * sx, r - pow(absf(cy), 1.2) * h))
	var outline := PackedVector2Array()
	var c := Vector2(0.0, r - h * 0.45)
	for p in pts:
		outline.append(c + (p - c) * (1.0 + 1.6 / maxf(r, 1.0)))
	draw_colored_polygon(outline, Color(col.darkened(0.45), 0.9 * a))
	draw_colored_polygon(pts, Color(col, a))
	var top := r - h  # Top of its head.
	draw_colored_polygon(Shapes.ellipse(Vector2(-r * 0.4 * sx, top + r * 0.38 * sy), r * 0.26 * sx, r * 0.15 * sy, -0.5, 10), Color(1, 1, 1, 0.65 * a))
	# Its face.
	var eye_y := r - h * 0.42
	var look := _face * r * 0.12
	var ink := Color(0.15, 0.12, 0.2, a)
	for side: float in [-1.0, 1.0]:
		var e := Vector2(side * r * 0.36 * sx + look, eye_y)
		if _dizzy > 0.0:
			draw_arc(e, r * 0.13, _age * 9.0, _age * 9.0 + PI * 1.5, 8, ink, maxf(1.0, r * 0.08), true)
		elif held:
			draw_polyline(PackedVector2Array([e + Vector2(-side * r * 0.12, -r * 0.1), e + Vector2(side * r * 0.08, 0.0), e + Vector2(-side * r * 0.12, r * 0.1)]), ink, maxf(1.0, r * 0.09), true)
		elif _blink > 0.0:
			draw_line(e + Vector2(-r * 0.1, 0.0), e + Vector2(r * 0.1, 0.0), ink, maxf(1.0, r * 0.08), true)
		else:
			draw_circle(e, r * 0.12, ink)
			draw_circle(e + Vector2(-r * 0.04, -r * 0.05), r * 0.045, Color(1, 1, 1, a))
		draw_circle(Vector2(side * r * 0.62 * sx + look, eye_y + r * 0.22), r * 0.11, Color(1.0, 0.55, 0.65, 0.5 * a))
	draw_arc(Vector2(look, eye_y + r * 0.16), r * 0.1, 0.2, PI - 0.2, 6, ink, maxf(1.0, r * 0.07), true)
