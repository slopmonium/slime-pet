class_name Hand
extends RefCounted
## The user's hand: follows the mouse and turns what it does into actions on
## the slimes, their toys, snacks and bubbles. Everything below works on
## whichever slime is under the cursor (the top one, if two overlap); what
## isn't about one slime goes to the active one.
##
##   click a bubble                 pops it
##   click treasure                 collects it
##   press on a toy or a snack      picks it up (drag and throw it)
##   click the chalk                it rides on the cursor: hold the button
##                                  to draw; right-click or shake it off
##   press on the slime             it dents; release on it: a poke
##   press on the slime and move    picks it up (drag and throw it)
##   rub the cursor over the slime  pets it; rest the cursor there: stats card
##   right-click                    asks for the menu
##
## On a touchscreen: tap, drag and throw work the same (the chalk draws as
## you drag it), and touching and
## holding still (anywhere) asks for the menu when the finger lifts (so the
## lift doesn't pick an item). There's no hovering, so no
## petting by rubbing and no stats card.

signal drag_started
signal touched(slime: Slime)  # Anything above: the user is playing with `slime`.
signal menu_requested(at: Vector2)
signal carry_started  # A sticky toy (the chalk) is riding on the cursor now.

const DRAG_START := 6.0  # Pixels the mouse must move before a press becomes a drag.
const RUB_PER_PET := 150.0  # Pixels of rubbing per pet.
const LONG_PRESS := 0.5  # Seconds to touch and hold for the menu.
const AWAY := Vector2(-100000, -100000)  # Where a lifted finger "is".
const SHAKE_SPEED := 900.0  # A shake moves the cursor at least this fast (pixels/second).
const SHAKE_TURNS := 3  # Turns back the other way that make a shake...
const SHAKE_TIME := 0.8  # ...within this many seconds.
const CARRY_IDLE := 30.0  # Seconds the cursor can rest before what rides on it is put down.

var position := Vector2.ZERO
var velocity := Vector2.ZERO
var dragging: Variant = null  # A slime, a toy or a Food while the mouse holds it.
var carrying := false  # `dragging` is a sticky toy riding on the cursor.
var ui_scale := 1.0

## The slimes out on the screen, the active one first (the app's list: it
## changes as they come and go).
var _slimes: Array[Slime]
var _pressed: Slime = null  # The slime the button went down on.
var _rubbed: Slime = null  # The slime the cursor last rubbed.
var _pantry: Pantry
var _toys: Toybox
var _fx: Fx
var _read_cursor: Callable
var _prev := Vector2.ZERO
var _press_pos := Vector2.ZERO
var _rub := 0.0
var _hover_t := 0.0
var _touch := false  # The last input came from a touchscreen.
var _finger := false  # A finger is on the screen.
var _hold_from := -1  # When (ms) the finger went down and stayed still (-1: not counting).
var _menu_on_lift := false  # Held long enough: the menu opens when it lifts.
var _pen := false  # The button is down on a sticky toy riding on the cursor.
var _clock := 0.0
var _turns: Array[float] = []  # When the cursor turned back the other way, quickly.
var _swing := Vector2.ZERO  # Which way it was going.
var _still := 0.0  # Seconds the cursor has rested while carrying.


## `slimes`: the app's list of the slimes out, the active one first.
## `read_cursor` returns the cursor position in window coordinates.
func _init(slimes: Array[Slime], pantry: Pantry, toys: Toybox, fx: Fx, read_cursor: Callable) -> void:
	_slimes = slimes
	_pantry = pantry
	_toys = toys
	_fx = fx
	_read_cursor = read_cursor


## Starts tracking from where the cursor is now.
func reset() -> void:
	position = _read_cursor.call()
	_prev = position


func is_dragging() -> bool:
	return dragging != null


## Whether the user is up to something right now: holding something, a
## finger on the screen, or the cursor on the slime.
func is_busy() -> bool:
	return dragging != null or _finger or _hover_t > 0.0


func is_holding(obj: Object) -> bool:
	return dragging == obj


## The slime being carried about, or null.
func held_slime() -> Slime:
	return dragging as Slime if dragging is Slime else null


## The top slime at `p`, or null. A slime that came out later is drawn on top.
func slime_at(p: Vector2) -> Slime:
	for i in range(_slimes.size() - 1, -1, -1):
		var s := _slimes[i]
		if is_instance_valid(s) and not s.is_queued_for_deletion() and s.hit(p):
			return s
	return null


## The active slime.
func _active() -> Slime:
	return _slimes[0]


func _touched(s: Slime = null) -> void:
	touched.emit(s if s != null else _active())


## The window moved by `-offset`: keeps tracking without a jump.
func shift(offset: Vector2) -> void:
	if position != AWAY:  # A lifted finger stays parked.
		position += offset
		_prev += offset
	_press_pos += offset


## Reads the mouse; call first thing every frame.
func sense(delta: float) -> void:
	_prev = position
	position = _read_cursor.call()
	if _touch and not _finger and dragging == null:
		position = AWAY  # Nothing under a lifted finger: no hovering.
		_prev = AWAY
	elif _prev == AWAY:
		# A finger just came down: it starts where it touched, not with a
		# fling from AWAY (which made every quick flick go down and right).
		_prev = position
		velocity = Vector2.ZERO
	var v := (position - _prev) / maxf(delta, 0.001)
	velocity = velocity.lerp(v, clampf(delta * 20.0, 0.0, 1.0))
	for s in _slimes:
		s.cursor = position


func handle(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch and touch.index == 0 and not touch.pressed:
		# The finger lifted. Usually the matching mouse release (below) has
		# handled that already, but a popup can swallow it.
		_finger = false
		_hold_from = -1
		if _menu_on_lift:
			_menu_on_lift = false
			menu_requested.emit(_press_pos)
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		return  # Godot turns the first finger into mouse events too; those do the work.
	if event is InputEventMouse:
		# Mouse events made from a finger come from a made-up device.
		_touch = event.device == InputEvent.DEVICE_ID_EMULATION
	var mb := event as InputEventMouseButton
	if mb and _touch and mb.button_index == MOUSE_BUTTON_LEFT:
		_finger = mb.pressed
	if mb and carrying:
		_carry_button(mb)
		return
	if mb:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_on_press(mb.position)
			else:
				_on_release(mb.position)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			menu_requested.emit(mb.position)
		return
	var mm := event as InputEventMouseMotion
	if mm and mm.position.distance_to(_press_pos) > DRAG_START * ui_scale:
		_hold_from = -1  # Moved: not a touch and hold.
		_menu_on_lift = false
		if _pressed != null and dragging == null:
			_begin_drag(_pressed, _press_pos)


## Moves whatever is held, and pets the slime when the cursor rubs it.
func update(delta: float) -> void:
	_update_drag(delta)
	_update_carry(delta)
	_update_hover(delta)
	_update_hold()


func _on_press(p: Vector2) -> void:
	_press_pos = p
	_pressed = null
	_hold_from = Time.get_ticks_msec() if _touch else -1
	if _fx.pop_at(p):
		_touched()
		return
	var toy := _toys.toy_at(p, 6.0 * ui_scale)
	var f := _pantry.food_at(p, 6.0 * ui_scale)
	var s := slime_at(p) if toy == null and f == null else null
	if toy and not toy.grabbable:
		_touched()
		toy.tap(p)
	elif toy:
		_begin_drag(toy, p)
	elif f:
		_begin_drag(f, p)
	elif s != null:
		_touched(s)
		_pressed = s
		s.press(p)


func _on_release(p: Vector2) -> void:
	_hold_from = -1
	if _menu_on_lift:
		_menu_on_lift = false
		menu_requested.emit(_press_pos)
		return
	if dragging != null:
		_end_drag()
	elif _pressed != null and is_instance_valid(_pressed) and _pressed.hit(p):
		_pressed.poke()
	_pressed = null


func _begin_drag(obj: Node2D, at: Vector2) -> void:
	_hold_from = -1
	_touched(obj as Slime)
	dragging = obj
	_pressed = null
	obj.grab(at)
	drag_started.emit()
	if obj is Toy and obj.sticky:
		if _touch:
			obj.pen(true, at)  # A finger draws as it drags.
		else:
			carrying = true  # It stays on the cursor when the button comes up.
			_pen = false
			_still = 0.0
			_turns.clear()
			_swing = Vector2.ZERO
			carry_started.emit()


func _update_drag(delta: float) -> void:
	if dragging == null:
		return
	if not is_instance_valid(dragging) or dragging.is_queued_for_deletion():
		dragging = null  # The snack got eaten out of your hand (or the toy faded, or the slime went).
		carrying = false
		return
	_touched(dragging as Slime)
	dragging.drag_to(position, velocity, delta)


## Lets go of `obj` if it's what you're holding (it's being swapped out).
func let_go(obj: Object) -> void:
	if dragging == obj:
		_end_drag()


func _end_drag() -> void:
	if is_instance_valid(dragging):
		dragging.release(velocity)
	dragging = null
	carrying = false
	_pen = false


## Something rides on the cursor: the left button works it (pen()), the right
## one puts it down (and opens no menu).
func _carry_button(mb: InputEventMouseButton) -> void:
	_touched()
	if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed != _pen:
		_pen = mb.pressed
		dragging.pen(_pen, mb.position)
	elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
		_end_drag()


## While something rides on the cursor: a shake puts it down (several quick
## turns back and forth, with the button up), and so does leaving it be for a
## while or taking the cursor off the screen.
func _update_carry(delta: float) -> void:
	if not carrying:
		return
	_clock += delta
	var step := position - _prev
	_still = 0.0 if step.length() > 0.5 or _pen else _still + delta
	var speed := step.length() / maxf(delta, 0.001)
	if not _pen and speed > SHAKE_SPEED * ui_scale:
		var dir := step / step.length()
		var turn := dir.dot(_swing)
		if turn < -0.3:
			_turns.append(_clock)
		if turn < -0.3 or turn > 0.5 or _swing == Vector2.ZERO:
			_swing = dir
	while not _turns.is_empty() and _clock - _turns[0] > SHAKE_TIME:
		_turns.pop_front()
	var off_screen := not _active().world.grow(2.0).has_point(position)
	if _turns.size() >= SHAKE_TURNS or _still > CARRY_IDLE or off_screen:
		_end_drag()


func _update_hover(delta: float) -> void:
	var over := slime_at(position) if dragging == null else null
	if over != null and over != _rubbed:
		if _rubbed != null:
			_rub = 0.0  # Rubbing one slime doesn't count toward petting another.
		_rubbed = over
	for s in _slimes:
		s.hovered = s == over
	if over != null:
		_hover_t += delta
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			if position != _prev:
				_touched(over)
				over.stroke(position, velocity)  # The jelly ripples under the cursor.
			_rub += position.distance_to(_prev)  # Rub the slime to pet it.
			if _rub > RUB_PER_PET * ui_scale:
				_rub = 0.0
				over.pet()
	else:
		_hover_t = 0.0
		_rub = maxf(0.0, _rub - delta * 300.0)


## Touch and hold still: the menu opens when the finger lifts (and that lift
## isn't a poke). The slime wobbles to show the hold worked. Timed by the
## clock, not frames, so a slow frame can't turn a tap into a hold.
func _update_hold() -> void:
	if _hold_from < 0:
		return
	if Time.get_ticks_msec() - _hold_from >= LONG_PRESS * 1000.0:
		_hold_from = -1
		var s := _pressed if _pressed != null and is_instance_valid(_pressed) else _active()
		_pressed = null
		_menu_on_lift = true
		_touched(s)
		s.jiggle()
