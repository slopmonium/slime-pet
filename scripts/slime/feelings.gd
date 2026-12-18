class_name SlimeFeelings
extends RefCounted
## Short-lived feelings, each a countdown in seconds (0 = not feeling it), and
## blinking. They show on its face and change how it behaves for a moment.

## It finished chewing a snack and swallowed: `hearts` to show (may be 0).
signal swallowed(hearts: int)

var happy := 0.0
var surprise := 0.0
var dizzy := 0.0
var chew := 0.0
var yawn := 0.0
var hyper := 0.0  # Sugar rush.
var notice := 0.0  # Just spotted a snack ("!").
var press := 0.0  # Being pressed by the mouse.
var wet := 0.0  # In the rain.
var blink := 0.0  # > 0 while the eyes close and open again.

var _blink_t := 2.0
var _hearts_after_chew := 0


func tick(delta: float) -> void:
	var was_chewing := chew > 0.0
	happy = maxf(0.0, happy - delta)
	surprise = maxf(0.0, surprise - delta)
	dizzy = maxf(0.0, dizzy - delta)
	chew = maxf(0.0, chew - delta)
	yawn = maxf(0.0, yawn - delta)
	hyper = maxf(0.0, hyper - delta)
	notice = maxf(0.0, notice - delta)
	press = maxf(0.0, press - delta)
	wet = maxf(0.0, wet - delta)
	if was_chewing and chew <= 0.0:
		happy = 1.6  # Yum!
		swallowed.emit(_hearts_after_chew)
		_hearts_after_chew = 0

	blink = maxf(0.0, blink - delta)
	_blink_t -= delta
	if _blink_t <= 0.0:
		blink = 0.15
		_blink_t = 0.3 if randf() < 0.15 else randf_range(2.0, 6.0)


## All feelings gone (swapped for another slime).
func reset() -> void:
	happy = 0.0
	surprise = 0.0
	dizzy = 0.0
	chew = 0.0
	yawn = 0.0
	hyper = 0.0
	notice = 0.0
	press = 0.0
	wet = 0.0
	_hearts_after_chew = 0


## Starts chewing; `hearts` float up when it swallows.
func start_chewing(hearts: int) -> void:
	chew = 1.5
	_hearts_after_chew = hearts
