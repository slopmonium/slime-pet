class_name SlimeForm
extends RefCounted
## What shape it's in: its own gumdrop, or for a while after a sugar cube, a
## cube. Counts the time down, and says when it changes. (body.gd does the
## actual change of shape.)

signal changed(cube: bool)

const CUBE_TIME := 30.0  # Seconds a sugar cube lasts.

var cube_left := 0.0


func is_cube() -> bool:
	return cube_left > 0.0


## Turns it into a cube, or keeps it one for longer.
func become_cube() -> void:
	var was := is_cube()
	cube_left = CUBE_TIME
	if not was:
		changed.emit(true)


func tick(delta: float) -> void:
	if cube_left <= 0.0:
		return
	cube_left -= delta
	if cube_left <= 0.0:
		cube_left = 0.0
		changed.emit(false)
