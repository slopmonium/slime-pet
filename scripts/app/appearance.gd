class_name Appearance
extends RefCounted
## Light or dark UI: follows the OS's setting, unless the user picked one
## (Settings.look).
##
## Godot reads the OS setting on Windows 10 and later, macOS, and Linux
## desktops that have the XDG desktop portal (GNOME, KDE and most others).
## It reports changes as they happen; this also re-checks every couple of
## seconds in case one isn't reported. In a browser, the page passes the
## browser's setting when it starts the game (--color-scheme=dark or light,
## see web/shell.html).

signal changed  # `palette` changed.

var palette := UiPalette.light()

var _settings: Settings
var _poll_t := 0.0


func _init(settings: Settings) -> void:
	_settings = settings
	palette = UiPalette.for_dark(is_dark())
	if DisplayServer.is_dark_mode_supported():
		DisplayServer.set_system_theme_change_callback(refresh)


func is_dark() -> bool:
	match _settings.look:
		Settings.Look.LIGHT:
			return false
		Settings.Look.DARK:
			return true
	if DisplayServer.is_dark_mode_supported():
		return DisplayServer.is_dark_mode()
	return "--color-scheme=dark" in OS.get_cmdline_user_args()


func choose(look: int) -> void:
	_settings.set_look(look)
	refresh()


func refresh() -> void:
	var d := is_dark()
	if d != palette.dark:
		palette = UiPalette.for_dark(d)
		changed.emit()


func poll(delta: float) -> void:
	_poll_t += delta
	if _poll_t > 2.0:
		_poll_t = 0.0
		refresh()
