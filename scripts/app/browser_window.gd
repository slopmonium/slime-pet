class_name BrowserWindow
extends DesktopWindow
## The window of the web version: the browser page, which the game's canvas
## fills. The page itself (web/shell.html) draws a little desktop, its
## wallpaper and a taskbar, behind and below the transparent canvas, so the
## play area is everything above that taskbar. There's one "monitor", and the
## window follows the page being resized, rotated or zoomed.
##
## The rest (being on top, moving between monitors, clicking through to the
## apps behind) doesn't apply in a browser.

## The taskbar's height in CSS pixels: --taskbar in web/shell.html.
const TASKBAR := 48.0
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


## Fits the play area to the page and tells everyone (world_changed).
func fit() -> void:
	_seen_size = _window.size
	_seen_ratio = DisplayServer.screen_get_scale()  # The page's devicePixelRatio.
	var ratio := maxf(_seen_ratio, 0.5)
	var page := Vector2(_seen_size)
	ui_scale = ratio * (0.8 if page.x / ratio < NARROW else 1.0)
	var bar := roundf(TASKBAR * ratio)
	world = Rect2(0.0, 0.0, page.x, maxf(page.y - bar, page.y * 0.5))
	reach = Rect2()
	# The camera shows the whole canvas, taskbar strip included.
	_camera.size = page.y
	_camera.position = Vector3(page.x * 0.5, -page.y * 0.5, 1500.0)
	world_changed.emit(Vector2.ZERO)


func move_to(_i: int) -> void:
	pass


func next_screen() -> void:
	pass


func screen_count() -> int:
	return 1


func screen_at(p: Vector2) -> int:
	return 0 if Rect2(Vector2.ZERO, Vector2(_window.size)).has_point(p) else -1


## Checks a few times a second whether the page changed size or zoom.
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
