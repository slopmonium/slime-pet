class_name SlimeAttention
extends RefCounted
## How much attention the slime is getting, which sets how lively it is.
##
## While you play with it, it keeps busy. Once you've left it alone for
## `grace` seconds, its idle events (hops, looking around, wiggles, activities)
## and emotes (thought bubbles) come further and further apart: their rate
## falls off exponentially, halving every `half_life` seconds, until it reaches
## `min_rate`. Touching it, or anything you do from its menu, wakes it right up.
##
## Defaults: full rate for 15 s; half as often 45 s later; a quarter after
## 90 s; never less than a tenth (reached about 2.5 minutes after the grace
## period), so it still does something now and then.

var grace := 15.0
var half_life := 45.0
var min_rate := 0.1

var _alone := 0.0  # Seconds since the last interaction.


func tick(delta: float) -> void:
	_alone += delta


## The user did something with the slime.
func interacted() -> void:
	_alone = 0.0


func seconds_alone() -> float:
	return _alone


## How lively it is: 1 = normal, smaller = idle events that much less often
## (the time between them is divided by this).
func rate() -> float:
	var over := _alone - grace
	if over <= 0.0:
		return 1.0
	return maxf(min_rate, pow(0.5, over / half_life))
