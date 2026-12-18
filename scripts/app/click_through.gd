class_name ClickThrough
extends RefCounted
## Lets clicks fall through the window except where something is.
##
## Every frame (just before drawing, once everything has moved) it asks each
## source for the areas that should catch the mouse (collect_regions()), joins
## them into one polygon (passthrough.gd) and gives that to the window
## (Window.mouse_passthrough_polygon). Clicks anywhere else go straight to
## the windows behind.

var _window: Window
var _sources: Array[Object]
var _is_dragging: Callable
var _last := PackedVector2Array()
var _whole := false


## `sources`: objects with collect_regions(out). `is_dragging`: returns true
## while something is being dragged.
func _init(window: Window, sources: Array[Object], is_dragging: Callable) -> void:
	_window = window
	_sources = sources
	_is_dragging = is_dragging
	RenderingServer.frame_pre_draw.connect(update)


## Something more to catch the mouse (a slime coming out).
func add_source(source: Object) -> void:
	if source not in _sources:
		_sources.append(source)


func remove_source(source: Object) -> void:
	_sources.erase(source)


func update() -> void:
	if _is_dragging.call():
		take_whole_window()
		return
	var regions: Array[PackedVector2Array] = []
	for source in _sources:
		if is_instance_valid(source):
			source.collect_regions(regions)
	var poly := Passthrough.combine(regions)
	if poly.size() < 3:
		# An empty polygon would make the whole window catch the mouse.
		poly = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)])
	if _whole or poly != _last:
		_window.mouse_passthrough_polygon = poly
		_last = poly
		_whole = false


## While dragging, the whole window takes the mouse so a fast flick can't
## slip outside the shape and drop what you're holding.
func take_whole_window() -> void:
	if not _whole:
		_window.mouse_passthrough_polygon = PackedVector2Array()
		_whole = true
