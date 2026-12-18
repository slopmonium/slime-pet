class_name SlimeForm
extends RefCounted
## What shape it's in: its own gumdrop, or for a while after a sugar cube, a
## cube; and for a while after a kitty fruit, a cat (ears, a tuft of fur,
## whiskers and a cat's mouth), cube or not. Counts the time down, and says
## when it changes. (body.gd does the actual change of shape; slime.gd puts
## the ears on.)

signal changed(cube: bool)
signal cat_changed(cat: bool)

const CUBE_TIME := 30.0  # Seconds a sugar cube lasts.
const CAT_TIME := 45.0  # Seconds a kitty fruit lasts.

var cube_left := 0.0
var cat_left := 0.0


func is_cube() -> bool:
	return cube_left > 0.0


func is_cat() -> bool:
	return cat_left > 0.0


## Turns it into a cube, or keeps it one for longer.
func become_cube() -> void:
	var was := is_cube()
	cube_left = CUBE_TIME
	if not was:
		changed.emit(true)


## Turns it into a cat, or keeps it one for longer.
func become_cat() -> void:
	var was := is_cat()
	cat_left = CAT_TIME
	if not was:
		cat_changed.emit(true)


## Back to its own shape at once, without a word (swapped for another slime).
func reset() -> void:
	cube_left = 0.0
	cat_left = 0.0


func tick(delta: float) -> void:
	if cube_left > 0.0:
		cube_left -= delta
		if cube_left <= 0.0:
			cube_left = 0.0
			changed.emit(false)
	if cat_left > 0.0:
		cat_left -= delta
		if cat_left <= 0.0:
			cat_left = 0.0
			cat_changed.emit(false)
