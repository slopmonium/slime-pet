class_name BrowserWindow
extends DesktopWindow
## The window of the web version: the game's canvas on the page. The page
## (web/shell.html) draws a little desktop around it, and sizes and places
## the canvas so it covers just the area above its taskbar: the whole canvas
## is the play area. There's one "monitor", and the window follows the page
## being resized, rotated or zoomed.
##
## The rest (being on top, moving between monitors, clicking through to the
## apps behind) doesn't apply in a browser.

## Below this page width (CSS pixels), a phone: everything a bit smaller.
const NARROW := 520.0

var _seen_size := Vector2i.ZERO
var _seen_ratio := 0.0


func _init(window: Window, camera: Camera3D, settings: Settings) -> void:
	_window = window
	_camera = camera
	_settings = settings
	window.transparent_bg = true


func open() -> void:
	fit()


## Fits the play area to the canvas and tells everyone (world_changed).
func fit() -> void:
	_seen_size = _window.size
	_seen_ratio = DisplayServer.screen_get_scale()  # The page's devicePixelRatio.
	var ratio := maxf(_seen_ratio, 0.5)
	var size := Vector2(_seen_size)
	ui_scale = ratio * (0.8 if size.x / ratio < NARROW else 1.0)
	world = Rect2(Vector2.ZERO, size)
	reach = Rect2()
	_camera.size = size.y
	_camera.position = Vector3(size.x * 0.5, -size.y * 0.5, 1500.0)
	world_changed.emit(Vector2.ZERO)


func move_to(_i: int) -> void:
	pass


func next_screen() -> void:
	pass


func screen_count() -> int:
	return 1


func screen_at(p: Vector2) -> int:
	return 0 if world.has_point(p) else -1


## Checks a few times a second whether the canvas changed size or density.
func poll(delta: float) -> void:
	_poll_t += delta
	if _poll_t <= 0.25:
		return
	_poll_t = 0.0
	if _window.size != _seen_size or DisplayServer.screen_get_scale() != _seen_ratio:
		fit()


func set_on_top(on: bool) -> void:
	_settings.on_top = on


func cursor() -> Vector2:
	return _window.get_mouse_position()
