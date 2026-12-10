class_name Hand
extends RefCounted
## The user's hand: follows the mouse and turns what it does into actions on
## the slime, its toys, its snacks and its bubbles.
##
##   click a bubble                 pops it
##   click treasure                 collects it
##   press on a toy or a snack      picks it up (drag and throw it)
##   press on the slime             it dents; release on it: a poke
##   press on the slime and move    picks it up (drag and throw it)
##   rub the cursor over the slime  pets it; rest the cursor there: stats card
##   right-click                    asks for the menu
##
## On a touchscreen: tap, drag and throw work the same, and touching and
## holding still (anywhere) asks for the menu when the finger lifts (so the
## lift doesn't pick an item). There's no hovering, so no
## petting by rubbing (Pet is in the menu) and no stats card.

signal drag_started
signal touched  # Anything above: the user is playing with the slime.
signal menu_requested(at: Vector2)

const DRAG_START := 6.0  # Pixels the mouse must move before a press becomes a drag.
const RUB_PER_PET := 150.0  # Pixels of rubbing per pet.
const LONG_PRESS := 0.5  # Seconds to touch and hold for the menu.
const AWAY := Vector2(-100000, -100000)  # Where a lifted finger "is".

var position := Vector2.ZERO
var velocity := Vector2.ZERO
var dragging: Variant = null  # The slime, a toy or a Food while the mouse holds it.
var ui_scale := 1.0

var _slime: Slime
var _pantry: Pantry
var _toys: Toybox
var _fx: Fx
var _read_cursor: Callable
var _prev := Vector2.ZERO
var _press_pos := Vector2.ZERO
var _press_on_slime := false
var _rub := 0.0
var _hover_t := 0.0
var _touch := false  # The last input came from a touchscreen.
var _finger := false  # A finger is on the screen.
var _hold_from := -1  # When (ms) the finger went down and stayed still (-1: not counting).
var _menu_on_lift := false  # Held long enough: the menu opens when it lifts.


## `read_cursor` returns the cursor position in window coordinates.
func _init(slime: Slime, pantry: Pantry, toys: Toybox, fx: Fx, read_cursor: Callable) -> void:
	_slime = slime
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


## The window moved by `-offset`: keeps tracking without a jump.
func shift(offset: Vector2) -> void:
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
	var v := (position - _prev) / maxf(delta, 0.001)
	velocity = velocity.lerp(v, clampf(delta * 20.0, 0.0, 1.0))
	_slime.cursor = position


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
		if _press_on_slime and dragging == null:
			_begin_drag(_slime, _press_pos)


## Moves whatever is held, and pets the slime when the cursor rubs it.
func update(delta: float) -> void:
	_update_drag(delta)
	_update_hover(delta)
	_update_hold()


func _on_press(p: Vector2) -> void:
	_press_pos = p
	_press_on_slime = false
	_hold_from = Time.get_ticks_msec() if _touch else -1
	if _fx.pop_at(p):
		touched.emit()
		return
	var toy := _toys.toy_at(p, 6.0 * ui_scale)
	var f := _pantry.food_at(p, 6.0 * ui_scale)
	if toy and not toy.grabbable:
		touched.emit()
		toy.click(p)
	elif toy:
		_begin_drag(toy, p)
	elif f:
		_begin_drag(f, p)
	elif _slime.hit(p):
		touched.emit()
		_press_on_slime = true
		_slime.press(p)


func _on_release(p: Vector2) -> void:
	_hold_from = -1
	if _menu_on_lift:
		_menu_on_lift = false
		menu_requested.emit(_press_pos)
		return
	if dragging != null:
		_end_drag()
	elif _press_on_slime and _slime.hit(p):
		_slime.poke()
	_press_on_slime = false


func _begin_drag(obj: Node2D, at: Vector2) -> void:
	_hold_from = -1
	touched.emit()
	dragging = obj
	_press_on_slime = false
	obj.grab(at)
	drag_started.emit()


func _update_drag(delta: float) -> void:
	if dragging == null:
		return
	if not is_instance_valid(dragging) or dragging.is_queued_for_deletion():
		dragging = null  # The snack got eaten out of your hand (or the toy faded).
		return
	touched.emit()
	dragging.drag_to(position, velocity, delta)


func _end_drag() -> void:
	if is_instance_valid(dragging):
		dragging.release(velocity)
	dragging = null


func _update_hover(delta: float) -> void:
	var over := dragging == null and _slime.hit(position)
	_slime.hovered = over
	if over:
		_hover_t += delta
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			if position != _prev:
				touched.emit()
				_slime.stroke(position, velocity)  # The jelly ripples under the cursor.
			_rub += position.distance_to(_prev)  # Rub the slime to pet it.
			if _rub > RUB_PER_PET * ui_scale:
				_rub = 0.0
				_slime.pet()
	else:
		_hover_t = 0.0
		_rub = maxf(0.0, _rub - delta * 300.0)
	_slime.show_stats = over and _hover_t > 0.6


## Touch and hold still: the menu opens when the finger lifts (and that lift
## isn't a poke). The slime wobbles to show the hold worked. Timed by the
## clock, not frames, so a slow frame can't turn a tap into a hold.
func _update_hold() -> void:
	if _hold_from < 0:
		return
	if Time.get_ticks_msec() - _hold_from >= LONG_PRESS * 1000.0:
		_hold_from = -1
		_press_on_slime = false
		_menu_on_lift = true
		touched.emit()
		_slime.jiggle()
