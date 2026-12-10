class_name SlimeGaze
extends RefCounted
## Where the slime's eyes look: `look` is -1..1 each way (x right, y down).
##
## In order of importance: what you're pointing at in its menu, whatever its
## current activity wants it to look at, the snack it's after, the way it's
## swinging while held, your cursor when it's nearby, any snack in sight, its
## ball, and otherwise wherever its eyes wander.

var look := Vector2.ZERO
var glance := Vector2.ZERO  # Where its eyes wander to when nothing's going on.

var _s: Slime
var _glance_t := 2.0


func _init(slime: Slime) -> void:
	_s = slime


func update(delta: float) -> void:
	var body := _s.body
	var brain := _s.brain
	var eye := body.eyes()
	var target := glance
	var focus := Vector2.INF
	if _s.menu_focus != Vector2.INF:
		focus = _s.menu_focus  # What you're pointing at in its menu.
	elif brain.look_override != Vector2.INF:
		target = brain.look_override
	elif is_instance_valid(brain.target_food) and not brain.target_food.eaten:
		focus = brain.target_food.position
	elif brain.state == SlimeBrain.State.HELD:
		target = Vector2(clampf(body.soft.com_vel.x / 900.0, -1.0, 1.0), 0.5)
	elif _s.cursor.distance_to(eye) < 700.0 * _s.ui:
		focus = _s.cursor
	else:
		var f := _s.appetite.nearest(false, false)
		if f != null:
			focus = f.position
		elif _s.toys != null and _s.toys.ball() != null and brain.state != SlimeBrain.State.SLEEP:
			focus = _s.toys.ball().position  # Keeps an eye on its ball.
	if focus != Vector2.INF:
		var d := focus - eye
		target = d / maxf(d.length(), 1.0) * clampf(d.length() / (120.0 * body.px), 0.0, 1.0)
	look = look.lerp(target, 1.0 - exp(-7.0 * delta))
	_glance_t -= delta
	if _glance_t <= 0.0:
		glance = Vector2(randf_range(-1.0, 1.0), randf_range(-0.4, 0.5)) if randf() < 0.6 else Vector2.ZERO
		_glance_t = randf_range(1.5, 4.0)
