class_name Settings
extends RefCounted
## The user's choices: how big the slime is, whether it stays on top of other
## windows, and which screen it lives on.

const SIZE_NAMES: PackedStringArray = ["Small", "Normal", "Big"]
const SIZE_MULTS: PackedFloat32Array = [0.75, 1.0, 1.35]

var size_choice := 1
var on_top := true
var screen_index := -1  # -1 = the screen the window opened on.


func size_mult() -> float:
	return SIZE_MULTS[size_choice]


func set_size(i: int) -> void:
	size_choice = clampi(i, 0, SIZE_MULTS.size() - 1)
