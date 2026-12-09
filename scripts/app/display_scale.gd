class_name DisplayScale
extends RefCounted
## How big the UI should be on a screen: the OS's display scaling setting
## ("150%", Retina, Xft.dpi) as window pixels per point. 1 on an ordinary
## monitor at 100%.
##
## Each OS reports it differently:
##   Windows  Each monitor has its own setting (its effective DPI / 96). The
##            exported game is per-monitor DPI aware
##            (build/windows-dpi-manifest.py), so the window has real pixels
##            on every monitor and this is the scale to draw at.
##   macOS    Godot measures every screen in pixels of the sharpest one (the
##            largest "backing scale"), so the scale is the same everywhere.
##   Linux    X11 has one setting for the whole desktop. GDK_SCALE (times
##            GDK_DPI_SCALE) or QT_SCALE_FACTOR if set, else Xft.dpi (set by
##            GNOME, KDE, Xfce and others), else a guess from how dense the
##            monitor's pixels are.

const MIN := 1.0
const MAX := 4.0
const X11_RECHECK := 30.0  # Seconds between re-reading the X11 setting (it runs xrdb).

static var _x11_scale := 0.0  # 0 = no desktop setting found.
static var _x11_read_at := -INF


## The scale for screen `screen`.
static func of_screen(screen: int) -> float:
	var s := 1.0
	match OS.get_name():
		"macOS":
			s = DisplayServer.screen_get_max_scale()
		"Windows":
			s = maxf(DisplayServer.screen_get_scale(screen), DisplayServer.screen_get_dpi(screen) / 96.0)
		_:
			s = _x11(screen)
	return clampf(snappedf(s, 0.25), MIN, MAX)


static func _x11(screen: int) -> float:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _x11_read_at > X11_RECHECK:
		_x11_read_at = now
		_x11_scale = _x11_setting()
	if _x11_scale > 0.0:
		return _x11_scale
	# No setting: only clearly dense screens (laptops, 4K monitors) get scaled.
	# Some X servers and VMs report nonsense physical sizes, so anything denser
	# than any real monitor (over ~320 DPI) is ignored.
	var dpi := DisplayServer.screen_get_dpi(screen) / 96.0
	return dpi if dpi >= 1.5 and dpi <= 3.35 else 1.0


## The desktop's scale setting, or 0 if there isn't one.
static func _x11_setting() -> float:
	var gdk := OS.get_environment("GDK_SCALE").to_float()
	if gdk > 0.0:
		var extra := OS.get_environment("GDK_DPI_SCALE").to_float()
		return gdk * (extra if extra > 0.0 else 1.0)
	var qt := OS.get_environment("QT_SCALE_FACTOR").to_float()
	if qt > 0.0:
		return qt
	return xft_dpi(_xrdb_query()) / 96.0


## The X resources (`xrdb -query`), or "" if xrdb isn't installed.
static func _xrdb_query() -> String:
	if OS.get_environment("DISPLAY").is_empty():
		return ""
	var out: Array = []
	if OS.execute("xrdb", PackedStringArray(["-query"]), out) != 0 or out.is_empty():
		return ""
	return str(out[0])


## Xft.dpi from X resources text, or 0.
static func xft_dpi(resources: String) -> float:
	for line in resources.split("\n"):
		if line.begins_with("Xft.dpi:"):
			return maxf(line.get_slice(":", 1).strip_edges().to_float(), 0.0)
	return 0.0
