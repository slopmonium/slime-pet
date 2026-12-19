extends SceneTree
## Throwing with a finger goes the way you flick. Between touches the hand
## parks a lifted finger far off the top left (Hand.AWAY); a finger coming
## down mustn't count as a fling from there, or every quick flick on a phone
## went down and to the right.
## godot --fixed-fps 60 --path <proj> --script res://tests/flick.gd

var main: Node
var fails := 0
var backup := {}
var finger := Vector2.ZERO  # Where the fake finger is (window coordinates).


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	seed(int(OS.get_environment("TEST_SEED")) if OS.has_environment("TEST_SEED") else 1)  # The same run every time.
	var real := ProjectSettings.globalize_path(SaveStore.PATH)
	if FileAccess.file_exists(real):
		backup[real] = FileAccess.get_file_as_bytes(real)
	var sdir := ProjectSettings.globalize_path(SaveStore.DIR)
	if DirAccess.dir_exists_absolute(sdir):
		for f in DirAccess.get_files_at(sdir):
			backup[sdir.path_join(f)] = FileAccess.get_file_as_bytes(sdir.path_join(f))
	_wipe()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _wipe() -> void:
	var sdir := ProjectSettings.globalize_path(SaveStore.DIR)
	if DirAccess.dir_exists_absolute(sdir):
		for f in DirAccess.get_files_at(sdir):
			DirAccess.remove_absolute(sdir.path_join(f))
		DirAccess.remove_absolute(sdir)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveStore.PATH))


func _restore() -> void:
	_wipe()
	for path: String in backup:
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_buffer(backup[path])
		f.close()


func frames(n: int) -> void:
	for i in n:
		await process_frame


## A mouse event made from a finger, as Godot sends them on a touchscreen.
func touch_event(ev: InputEventMouse) -> InputEventMouse:
	ev.device = InputEvent.DEVICE_ID_EMULATION
	ev.position = finger
	ev.global_position = finger
	return ev


func press(down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	main.hand.handle(touch_event(ev))
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.pressed = down
	t.position = finger
	main.hand.handle(t)


## Touches down on `at`, flicks by `step` a frame for `n` frames, lets go.
func flick(at: Vector2, step: Vector2, n: int) -> void:
	finger = at
	press(true)
	for i in n:
		await process_frame
		finger += step
		main.hand.handle(touch_event(InputEventMouseMotion.new()))
	await process_frame
	press(false)


func _run() -> void:
	await frames(30)
	var w: Rect2 = main.desktop.world
	main.hand._read_cursor = func() -> Vector2: return finger
	main.hand.handle(touch_event(InputEventMouseMotion.new()))  # It's a touchscreen.
	finger = Vector2(-1, -1)
	press(false)
	await frames(10)
	check(main.hand.position == Hand.AWAY, "a lifted finger is parked away")

	var ui: float = main.desktop.ui_scale
	var dirs := {"up and left": Vector2(-1, -1), "up": Vector2(0, -1), "left": Vector2(-1, 0), "up and right": Vector2(1, -1), "down and right": Vector2(1, 1)}
	for name: String in dirs:
		main._clean_up()
		await frames(10)
		var at := w.get_center() + Vector2(0.0, w.size.y * 0.15)
		var b: Ball = main.toybox.spawn_ball(at, Vector2.ZERO)
		await frames(40)  # Let it pop in and settle.
		b.vel = Vector2.ZERO
		b.position = at
		var step: Vector2 = dirs[name].normalized() * 14.0 * ui
		await flick(b.position, step, 6)
		var v := b.vel
		var want: Vector2 = dirs[name].normalized()
		var lag := v.normalized().angle_to(want)
		check(v.length() > 200.0 * ui and absf(lag) < deg_to_rad(20.0), "a quick flick %s throws the ball %s (thrown at %.0f°, %.0f px/s)" % [name, name, rad_to_deg(v.angle()), v.length()])
		await frames(5)

	# Grabbing the slime: it isn't yanked toward the bottom right either.
	var s: Slime = main.slime
	main._clean_up()
	s.brain.end_activity()
	await frames(30)
	var c := s.body.rect.get_center()
	await flick(c, Vector2(-10.0, -10.0) * ui, 6)
	var sv: Vector2 = main.hand.velocity  # What it was let go with.
	check(sv.x < 0.0 and sv.y < 0.0, "a slime flicked up and left is thrown up and left (%.0f, %.0f)" % [sv.x, sv.y])

	_restore()
	print("FAILS=%d" % fails)
	quit()
