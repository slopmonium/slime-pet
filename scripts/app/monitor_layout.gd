class_name MonitorLayout
extends RefCounted
## The monitors and how they're arranged, as the OS reports them right now.
##
## Rectangles are in desktop coordinates: Godot's screen pixels, y down, with
## every monitor placed where the OS's display settings put it.


class Screen:
	var index := 0
	var rect := Rect2i()  # The whole monitor.
	var usable := Rect2i()  # Without taskbars, docks and panels.
	var scale := 1.0  # UI scale (DisplayScale).

	func same_as(o: Screen) -> bool:
		return rect == o.rect and usable == o.usable and is_equal_approx(scale, o.scale)


## Used when the OS reports no usable screen (no display, e.g. --headless).
const FALLBACK := Rect2i(0, 0, 1280, 720)

var screens: Array[Screen] = []


static func read() -> MonitorLayout:
	var layout := MonitorLayout.new()
	for i in DisplayServer.get_screen_count():
		var s := Screen.new()
		s.index = i
		s.rect = Rect2i(DisplayServer.screen_get_position(i), DisplayServer.screen_get_size(i))
		s.usable = DisplayServer.screen_get_usable_rect(i)
		if s.usable.size.x < 200 or s.usable.size.y < 200:
			s.usable = s.rect
		if s.usable.size.x < 200 or s.usable.size.y < 200:
			s.usable = FALLBACK
		s.scale = DisplayScale.of_screen(i)
		layout.screens.append(s)
	if layout.screens.is_empty():
		var s := Screen.new()
		s.usable = FALLBACK
		layout.screens.append(s)
	return layout


func count() -> int:
	return screens.size()


func has(i: int) -> bool:
	return i >= 0 and i < screens.size()


## The screen that contains desktop point `p`, or -1 (between screens, or a
## screen the OS couldn't measure).
func screen_at(p: Vector2i) -> int:
	for s in screens:
		if s.rect.has_point(p):
			return s.index
	return -1


## The screen whose top left corner is at `origin`, or -1. Indices change
## when monitors are plugged in or out; positions mostly don't.
func screen_with_origin(origin: Vector2i) -> int:
	for s in screens:
		if s.rect.position == origin and s.rect.has_area():
			return s.index
	return -1


## The screen closest to desktop point `p`.
func nearest(p: Vector2) -> int:
	var best := 0
	var best_d := INF
	for s in screens:
		var r := Rect2(s.rect if s.rect.has_area() else s.usable)
		var d := p.distance_squared_to(p.clamp(r.position, r.end))
		if d < best_d:
			best_d = d
			best = s.index
	return best


## Screen indices in reading order: left to right, then top to bottom.
func in_order() -> Array[int]:
	var order: Array[int] = []
	for s in screens:
		order.append(s.index)
	order.sort_custom(func(a: int, b: int) -> bool:
		var pa := screens[a].rect.position
		var pb := screens[b].rect.position
		return pa.x < pb.x or (pa.x == pb.x and pa.y < pb.y))
	return order


## The box around every screen's usable area.
func usable_bounds() -> Rect2i:
	var r := screens[0].usable
	for s in screens:
		r = r.merge(s.usable)
	return r


func same_as(o: MonitorLayout) -> bool:
	if o == null or o.count() != count():
		return false
	for i in count():
		if not screens[i].same_as(o.screens[i]):
			return false
	return true
