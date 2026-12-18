class_name DesktopWindow
extends RefCounted
## The game window: borderless, transparent, always on top (if chosen) and
## covering the usable area of one monitor (everything except the taskbar or
## dock). Works out the play area (`world`) and the UI scale, moves to another
## monitor when asked, and follows changes to the monitors (resolution,
## scaling, taskbar, monitors plugged in or out, rearranged).

## The play area or UI scale changed. `shift` is how far things that are
## placed in window pixels must move to stay at the same spot on the desktop
## (the window itself moved); zero the first time.
signal world_changed(shift: Vector2)

var world := Rect2()  # The play area, in window pixels.
## Every monitor's usable area together, in window pixels: where the slime
## can be carried. Empty with a single monitor.
var reach := Rect2()
var ui_scale := 1.0
var layout: MonitorLayout
var screen := 0  # The monitor the window is on (index into layout).

var _window: Window
var _settings: Settings
var _placed := false
var _poll_t := 0.0


func _init(window: Window, settings: Settings) -> void:
	_window = window
	_settings = settings
	window.borderless = true
	window.transparent = true
	window.transparent_bg = true


## Moves onto the saved monitor (or the one the window opened on).
func open() -> void:
	layout = MonitorLayout.read()
	screen = _saved_screen()
	fit()
	_window.always_on_top = _settings.on_top


func _saved_screen() -> int:
	if _settings.screen_origin != null:
		var i := layout.screen_with_origin(_settings.screen_origin)
		if i >= 0:
			return i
	if layout.has(_settings.screen_index):
		return _settings.screen_index
	return clampi(_window.current_screen, 0, layout.count() - 1)


## Covers monitor `screen` and tells everyone (world_changed).
func fit() -> void:
	var s := layout.screens[screen]
	var r := s.usable
	if r == s.rect:
		# A borderless window exactly the size of the screen can be treated as
		# "fullscreen" by the OS or GPU driver, which may turn off transparency.
		r.size.y -= 1
	elif OS.get_name() == "Windows":
		# Godot on Windows takes a borderless window exactly the size of the
		# work area (the screen less the taskbar) for a maximized one: it then
		# counts it a couple of pixels shorter than it is and clips its bottom
		# rows off, just above the taskbar. One pixel taller, upward, it isn't.
		r.position.y -= 1
		r.size.y += 1
	var shift := Vector2(_window.position - r.position) if _placed else Vector2.ZERO
	_placed = true
	_window.position = r.position
	_window.size = r.size
	world = Rect2(Vector2.ZERO, Vector2(r.size))
	reach = Rect2()
	if layout.count() > 1:
		reach = Rect2(layout.usable_bounds())
		reach.position -= Vector2(r.position)
	ui_scale = s.scale
	_settings.screen_index = screen
	_settings.screen_origin = s.rect.position if s.rect.has_area() else null
	world_changed.emit(shift)


## Moves the window to monitor `i`.
func move_to(i: int) -> void:
	if i != screen and layout.has(i):
		screen = i
		fit()


## Moves to the next monitor in reading order (left to right, top to bottom).
func next_screen() -> void:
	var order := layout.in_order()
	move_to(order[(order.find(screen) + 1) % order.size()])


func screen_count() -> int:
	return layout.count()


## The monitor under window point `p` (it can be outside the window), or -1.
func screen_at(p: Vector2) -> int:
	return layout.screen_at(Vector2i(p.round()) + _window.position)


## Re-reads the monitors every couple of seconds and follows any change.
func poll(delta: float) -> void:
	_poll_t += delta
	if _poll_t <= 2.0:
		return
	_poll_t = 0.0
	var now := MonitorLayout.read()
	if now.same_as(layout):
		return
	# Find the same monitor again: same place on the desktop, else the one
	# nearest to where the window was.
	var was := Rect2(_window.position, _window.size)
	var old_origin := layout.screens[screen].rect.position if layout.has(screen) else Vector2i(was.position)
	layout = now
	var i := layout.screen_with_origin(old_origin)
	screen = i if i >= 0 else layout.nearest(was.get_center())
	fit()


func set_on_top(on: bool) -> void:
	_settings.on_top = on
	_window.always_on_top = on


## The cursor in window coordinates, even when it's over other apps.
func cursor() -> Vector2:
	return Vector2(DisplayServer.mouse_get_position() - _window.position)
