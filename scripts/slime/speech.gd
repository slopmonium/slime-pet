class_name SlimeSpeech
extends RefCounted
## What the slime is saying (a speech bubble with text) or thinking about (a
## thought bubble with a picture: "food", "full", "sleep" or "love").
## overlay.gd draws them.

var text := ""
var say_time := 0.0  # Seconds left on the speech bubble.
var thought := ""
var thought_time := 0.0  # Seconds left on the thought bubble.


func clear() -> void:
	text = ""
	say_time = 0.0
	thought = ""
	thought_time = 0.0


func say(what: String, duration: float) -> void:
	text = what
	say_time = duration


func think(kind: String, duration: float) -> void:
	thought = kind
	thought_time = duration


## Stops thinking about `kind` (it got what it wanted), if it was.
func forget(kind: String) -> void:
	if thought == kind:
		thought_time = 0.0


## Stops thinking about anything.
func hush() -> void:
	thought_time = 0.0


func is_saying() -> bool:
	return say_time > 0.0


func is_thinking() -> bool:
	return thought_time > 0.0


func tick(delta: float) -> void:
	say_time = maxf(0.0, say_time - delta)
	thought_time = maxf(0.0, thought_time - delta)
