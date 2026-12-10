class_name Slimeling
extends Toy
## A tiny slime, split off from the big one. It hops about on its own,
## bounces off the big slime, and you can pick it up and toss it (it gets a
## bit dizzy). After a while it hops home and merges back in (Toy.happened
## "merge"). It never just fades away: tidied away, it heads home too.
##
## With 3D extras on (the setting, `Toy.in_3d`) it's a little jelly in 3D with a
## soft body just like the big slime's (slime/body.gd), drawn the same way
## (slime/slime_view.gd): it squashes when it lands, wobbles when it bumps
## into things and dangles when you pick it up, all out of the simulation.
## Off, it's a flat drawing with a simple squash spring. It switches over
## when the setting changes.

const RADIUS := 15.0
const GRAVITY := 1900.0
const BOUNCE := 0.35
## Its jelly's wobble frequency (3D): a small jelly is stiffer than the big
## slime (5), so it holds its shape instead of sagging under its weight.
const JELLY_HZ := 10.5
## How far it turns toward the way it's looking (3D), in radians.
const LOOK_YAW := 0.35
## How high its eyes are on its body (3D), as a fraction of its height.
const EYE_HEIGHT := 0.52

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
var _jelly: SlimeBody = null  # Its 3D body (null: it's drawn flat).
var _view: SlimeView = null  # Draws _jelly.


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
	if in_3d != (_jelly != null):
		_go_3d(in_3d)
	if not held:
		home_in -= delta
		if home_in <= 0.0:
			_going_home = true
	if _jelly != null:
		_tick_3d(delta)
		return
	if held:
		return
	var r := RADIUS * ui
	vel.y += GRAVITY * delta
	position += vel * delta
	var was := _grounded
	_grounded = false
	if position.y + r >= world.end.y:
		position.y = world.end.y - r
		if vel.y > 260.0 * ui:
			_squash(clampf(vel.y / (1400.0 * ui), 0.15, 0.5))
			_splash_down(Vector2(position.x, world.end.y), vel.y * 0.6)  # Splish.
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
	var rel := vel - (info[1] as Vector2)
	var into := rel.dot(n)
	if _jelly != null:
		_jelly.shift(moved[0] - position)
		_from_jelly()
		if into < 0.0:
			_jelly.soft.add_velocity(_to_world(-n * into * 1.6))  # Boing.
			_jelly.bump(position - n * RADIUS * ui, -into)
		return
	position = moved[0]
	if into < 0.0:
		vel -= n * into * 1.6  # Boing.
		_squash(0.25)


func _hop() -> void:
	var px := sqrt(ui)
	var dir := _face
	var v := Vector2.ZERO
	var info := slime_body()
	var box: Rect2 = info[0]
	if _going_home and box.has_area():
		dir = signf(box.get_center().x - position.x)
		var dx := absf(box.get_center().x - position.x)
		v = Vector2(dir * clampf(dx * 1.6, 120.0, 380.0), -randf_range(420.0, 560.0)) * px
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
			v = Vector2(0.0, -randf_range(420.0, 600.0)) * px  # A happy bounce on the spot.
		else:
			v = Vector2(dir * randf_range(70.0, 220.0), -randf_range(300.0, 480.0)) * px
		_hop_t = randf_range(0.5, 1.6)
	_face = dir
	if _jelly != null:
		_jelly.launch(v)  # Springs up out of its crouch by itself.
		return
	vel = v
	_squash(-0.3)


## A squash (+) or stretch (-) of the flat drawing.
func _squash(amount: float) -> void:
	_sq_v += amount * 14.0
	_sq = clampf(_sq + amount * 0.5, -0.45, 0.5)


func grab(at: Vector2) -> void:
	vel = Vector2.ZERO
	_squash(-0.2)
	super(at)
	if _jelly != null:
		_jelly.grab(at)


func drag_to(mouse: Vector2, mouse_vel: Vector2, delta: float) -> void:
	if _jelly != null:
		_jelly.drag_to(mouse)  # It dangles from your cursor.
		touched(true)
	else:
		super(mouse, mouse_vel, delta)
		_sq = lerpf(_sq, clampf(-mouse_vel.length() / 3000.0, -0.35, 0.0), 1.0 - exp(-8.0 * delta))
	if absf(mouse_vel.x) > 50.0:
		_face = signf(mouse_vel.x)


func release(mouse_vel: Vector2) -> void:
	vel = mouse_vel.limit_length(2400.0)
	home_in = maxf(home_in, 6.0)  # Again! Again!
	if _jelly != null:
		_jelly.release(vel)
	super(mouse_vel)


# ---------------------------------------------------------------- Other toys


func solids() -> Array[ToyPhysics.Solid]:
	return [_solid(position, RADIUS * ui * 0.95, vel, 0.6, 0.3)]  # Squishy: hardly bounces.


func bumped(_s: ToyPhysics.Solid, dv: Vector2, push: Vector2, speed: float) -> void:
	if held:
		return
	if _jelly == null:
		vel += dv
		position += push
		if speed > 150.0 * ui:
			_squash(clampf(speed / 2000.0, 0.1, 0.35))
		return
	_jelly.soft.add_velocity(_to_world(dv))
	_jelly.shift(push)
	if speed > 150.0 * ui:
		var from := (push if push != Vector2.ZERO else dv).normalized()
		_jelly.bump(position - from * RADIUS * ui, speed)  # The jelly dents in there.
	_from_jelly()


func catches_rain() -> bool:
	return not held


func shifted(offset: Vector2) -> void:
	if _jelly != null:
		_jelly.shift(offset)
		_from_jelly()


# ---------------------------------------------------------------- 3D


## Turns it into a 3D jelly (`on`) or back into a flat drawing, where it is,
## keeping its motion.
func _go_3d(on: bool) -> void:
	if not on:
		vel = Vector2(_jelly.soft.com_vel.x, -_jelly.soft.com_vel.y)
		_view.queue_free()
		_view = null
		_jelly = null
		return
	var b := SlimeBody.new()
	b.world = world
	b.soft.stiffness_hz = JELLY_HZ
	b.setup()  # Works out where its middle is (`rc`), which the face is placed from.
	b.place(position + Vector2(0.0, RADIUS * ui), _jelly_size())
	b.soft.add_velocity(_to_world(vel))
	b.landed.connect(_on_landed)
	if held:
		b.grab(position)
	_jelly = b
	_view = SlimeView.new()
	_view.quality = RenderQuality.preset(RenderQuality.LOW)  # It's tiny: the coarser mesh is plenty.
	_view.z_index = 0  # In among the other toys, like the flat one.
	add_child(_view)
	_view.setup(b.soft)
	_view.face_canvas.draw.connect(_draw_face_skin)
	_view.no_belly()
	_from_jelly()


func _tick_3d(delta: float) -> void:
	var b := _jelly
	b.world = world
	b.px = _jelly_size()
	b.reset_goals()
	b.shape(delta, held, _face * LOOK_YAW)
	b.step(delta, held)
	_from_jelly()
	if not held:
		_meet_big_slime()
		if _jelly != null and b.grounded and _dizzy <= 0.0:
			_hop_t -= delta
			if _hop_t <= 0.0:
				_hop()
	if _jelly == null or is_queued_for_deletion():
		return
	var col: Color = tint.call() if tint.is_valid() else Color(0.37, 0.84, 0.63)
	_view.modulate.a = alpha()
	_view.show_body(b, col)


## Its size in pixels per rest unit of the slime's shape: as wide as the flat
## one. It pops out small, overshoots and settles.
func _jelly_size() -> float:
	var pop := minf(_age * 5.0, 1.0)
	return RADIUS * ui / SlimeBody.HALF_W * (0.3 + 0.7 * pop + sin(pop * PI) * 0.25)


## Keeps `position` (the middle of the flat one, RADIUS above its feet) and
## `vel` up to date with the jelly, for the hand and everyone else.
func _from_jelly() -> void:
	var s := _jelly.soft
	position = Vector2(s.com.x, _jelly.feet.y - RADIUS * ui)
	vel = Vector2(s.com_vel.x, -s.com_vel.y)


func _on_landed(fall_speed: float) -> void:
	if fall_speed > 260.0 * ui:
		_splash_down(Vector2(position.x, world.end.y), fall_speed * 0.6)  # Splish.
	if fall_speed > 1300.0 * ui:
		_dizzy = 1.6  # Thrown down hard.
	if fall_speed > 500.0 * ui and not held:
		_jelly.bounce(fall_speed * 0.22)  # Boing.


static func _to_world(v: Vector2) -> Vector3:
	return Vector3(v.x, -v.y, 0.0)


## Paints its face onto the 3D body's face skin (slime_view.gd), in skin
## pixels: the same face as the flat one.
func _draw_face_skin() -> void:
	if _jelly == null:
		return
	var k := _view.skin_scale
	var mid := _view.skin_point(Vector2(0.0, EYE_HEIGHT * SlimeBody.HEIGHT - _jelly.rc))
	_draw_face(_view.face_canvas, mid, SlimeBody.HALF_W * k, 1.0, 1.0)


# ---------------------------------------------------------------- Drawing


func _draw() -> void:
	if _jelly != null:
		return  # It's 3D: _view draws it.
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
	_draw_face(self, Vector2(_face * r * 0.12, r - h * 0.42), r, sx, a)


## Its face on `ci`: eyes either side of `mid`, `r` its radius (in `ci`'s
## pixels), `sx` how much it's stretched sideways, `a` its opacity.
func _draw_face(ci: CanvasItem, mid: Vector2, r: float, sx: float, a: float) -> void:
	var ink := Color(0.15, 0.12, 0.2, a)
	for side: float in [-1.0, 1.0]:
		var e := mid + Vector2(side * r * 0.36 * sx, 0.0)
		if _dizzy > 0.0:
			ci.draw_arc(e, r * 0.13, _age * 9.0, _age * 9.0 + PI * 1.5, 8, ink, maxf(1.0, r * 0.08), true)
		elif held:
			ci.draw_polyline(PackedVector2Array([e + Vector2(-side * r * 0.12, -r * 0.1), e + Vector2(side * r * 0.08, 0.0), e + Vector2(-side * r * 0.12, r * 0.1)]), ink, maxf(1.0, r * 0.09), true)
		elif _blink > 0.0:
			ci.draw_line(e + Vector2(-r * 0.1, 0.0), e + Vector2(r * 0.1, 0.0), ink, maxf(1.0, r * 0.08), true)
		else:
			ci.draw_circle(e, r * 0.12, ink)
			ci.draw_circle(e + Vector2(-r * 0.04, -r * 0.05), r * 0.045, Color(1, 1, 1, a))
		ci.draw_circle(mid + Vector2(side * r * 0.62 * sx, r * 0.22), r * 0.11, Color(1.0, 0.55, 0.65, 0.5 * a))
	ci.draw_arc(mid + Vector2(0.0, r * 0.16), r * 0.1, 0.2, PI - 0.2, 6, ink, maxf(1.0, r * 0.07), true)
