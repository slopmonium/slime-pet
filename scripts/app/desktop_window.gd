class_name DesktopWindow
extends RefCounted
## The game window: borderless, transparent, always on top (if chosen) and
## covering the usable area of one screen (everything except the taskbar or
## dock). Works out the play area (`world`) and the UI scale, and follows
## the screen when it changes.
##
## The slime is 3D, seen through an orthographic camera set up so that one 3D
## unit is one window pixel (with y flipped: 3D y points up).

signal world_changed

var world := Rect2()
var ui_scale := 1.0

var _window: Window
var _camera: Camera3D
var _settings: Settings
var _usable := Rect2i()
var _poll_t := 0.0


func _init(window: Window, camera: Camera3D, settings: Settings) -> void:
	_window = window
	_camera = camera
	_settings = settings
	window.borderless = true
	window.transparent = true
	window.transparent_bg = true


## Moves onto the chosen screen (or the current one).
func open() -> void:
	if _settings.screen_index < 0 or _settings.screen_index >= DisplayServer.get_screen_count():
		_settings.screen_index = _window.current_screen
	fit()
	_window.always_on_top = _settings.on_top


func fit() -> void:
	var screen := _settings.screen_index
	_usable = DisplayServer.screen_get_usable_rect(screen)
	var full := Rect2i(DisplayServer.screen_get_position(screen), DisplayServer.screen_get_size(screen))
	var r := _usable
	if r.size.x < 200 or r.size.y < 200:
		r = full
	if r.size.x < 200 or r.size.y < 200:
		r = Rect2i(0, 0, 1280, 720)  # No real screen (e.g. headless).
	if r.size == full.size:
		# A borderless window exactly the size of the screen can be treated as
		# "fullscreen" by the OS or GPU driver, which may turn off transparency.
		r.size.y -= 1
	_window.position = r.position
	_window.size = r.size
	world = Rect2(Vector2.ZERO, Vector2(r.size))
	_camera.size = world.size.y
	_camera.position = Vector3(world.size.x * 0.5, -world.size.y * 0.5, 1500.0)
	ui_scale = _detect_ui_scale()
	world_changed.emit()


## Checks every couple of seconds whether the screen changed (resolution,
## taskbar, unplugged monitor).
func poll(delta: float) -> void:
	_poll_t += delta
	if _poll_t <= 2.0:
		return
	_poll_t = 0.0
	if _settings.screen_index >= DisplayServer.get_screen_count():
		_settings.screen_index = 0
		fit()
	elif DisplayServer.screen_get_usable_rect(_settings.screen_index) != _usable:
		fit()


func screen_count() -> int:
	return DisplayServer.get_screen_count()


func next_screen() -> void:
	_settings.screen_index = (_settings.screen_index + 1) % DisplayServer.get_screen_count()
	fit()


func set_on_top(on: bool) -> void:
	_settings.on_top = on
	_window.always_on_top = on


## The cursor in window coordinates, even when it's over other apps.
func cursor() -> Vector2:
	return Vector2(DisplayServer.mouse_get_position() - _window.position)


func _detect_ui_scale() -> float:
	var screen := _settings.screen_index
	var s := DisplayServer.screen_get_scale(screen)  # 2 on Retina Macs, 1 elsewhere.
	if OS.get_name() != "macOS":
		var dpi := DisplayServer.screen_get_dpi(screen)
		if dpi > 0:
			s = maxf(s, dpi / 96.0)
	return clampf(snappedf(s, 0.25), 1.0, 3.0)
