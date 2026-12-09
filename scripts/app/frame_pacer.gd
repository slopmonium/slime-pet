class_name FramePacer
extends RefCounted
## Sets the frame rate: the quality's full rate while anything is going on,
## and its lower resting rate once everything has been calm for a moment.
## Fewer frames is the biggest saving there is: between frames the graphics
## card has nothing to do.
##
## What counts as "going on" is up to the app, which hands over checks
## (Callables that return true while something is busy), such as the slime
## moving or the mouse holding something.

## Seconds of calm before it slows down (so a landing's wobble, say, still
## gets every frame).
const SETTLE := 1.5

var quality := RenderQuality.preset(RenderQuality.DEFAULT)

var _checks: Array[Callable]
var _calm_t := 0.0


func _init(busy_checks: Array[Callable]) -> void:
	_checks = busy_checks


## Call once a frame.
func update(delta: float) -> void:
	_calm_t = 0.0 if _anything_busy() else _calm_t + delta
	var fps := quality.resting_fps if _calm_t > SETTLE else quality.fps
	if Engine.max_fps != fps:
		Engine.max_fps = fps


func _anything_busy() -> bool:
	for check in _checks:
		if check.call():
			return true
	return false
