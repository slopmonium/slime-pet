extends SceneTree
## The ball doesn't get stuck in a corner under the slime. A slime that
## lands on a ball in a bottom corner squeezes it out (Ball._squirt_out()),
## and playing ball or bowling, it comes at a ball against a wall from the
## open side instead of jumping on it.
## godot --fixed-fps 60 --path <proj> --script res://tests/ball_corner.gd

var main: Node
var fails := 0
var backup := {}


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


## How far into the slime's body the ball is: under 1 means they overlap.
func depth(s: Slime, b: Ball) -> float:
	var r := s.body.rect
	return ((b.position - r.get_center()) / (r.size * 0.5 + Vector2(b.radius, b.radius))).length()


func in_corner(b: Ball, w: Rect2) -> bool:
	var near := b.radius + 30.0
	return (b.position.x < w.position.x + near or b.position.x > w.end.x - near) and b.position.y > w.end.y - near


## A fresh start: no toys, the slime `gap` of its widths from the corner on
## `side` (-1 left, 1 right), and a ball lying in that corner.
func setup(side: float, gap: float) -> Ball:
	var s: Slime = main.slime
	var w: Rect2 = main.desktop.world
	main._clean_up()
	await frames(20)
	var sw: float = s.body.rect.size.x
	var cx := w.end.x if side > 0.0 else w.position.x
	s.place(Vector2(cx - side * sw * (0.5 + gap), w.end.y))
	s.needs.energy = 95.0
	s.needs.happiness = 90.0
	s.brain.end_activity()
	await frames(20)
	var ui: float = main.desktop.ui_scale
	return main.toybox.spawn_ball(Vector2(cx - side * 15.0 * ui, w.end.y - 15.0 * ui), Vector2.ZERO)


func _run() -> void:
	await frames(30)
	var s: Slime = main.slime
	var w: Rect2 = main.desktop.world

	# Dropped right on top of the ball in a corner: it squeezes out at once.
	for side in [-1.0, 1.0]:
		var b: Ball = await setup(side, 0.0)
		var sw: float = s.body.rect.size.x
		var cx := w.end.x if side > 0.0 else w.position.x
		s.brain.think_t = 9999.0  # It just sits there.
		s.place(Vector2(cx - side * sw * 0.5, w.end.y))
		var inside := 0
		for f in 120:
			await process_frame
			if f >= 30 and depth(s, b) < 0.95:
				inside += 1
		s.brain.think_t = 0.0
		check(inside == 0, "%s corner: a slime sat on the ball squeezes it out (%d frames inside after 0.5 s)" % ["right" if side > 0.0 else "left", inside])

	# Playing with a ball that starts in a corner: once the slime gets to it,
	# it's soon out and about, and the slime doesn't end up on top of it there.
	for game in ["ball", "bowling"]:
		for side in [-1.0, 1.0]:
			var b: Ball = await setup(side, 1.5)
			s.play(game)
			var run := 0
			var longest := 0
			var under := 0
			for f in 600:
				await process_frame
				if not is_instance_valid(b) or b.gone:
					break
				# Lying in a corner with the slime right by it (not just resting
				# where it rolled while the slime's busy elsewhere).
				var close := absf(s.body.rect.get_center().x - b.position.x) < s.body.rect.size.x * 1.5
				if in_corner(b, w) and close:
					run += 1
					longest = maxi(longest, run)
					if depth(s, b) < 0.95:
						under += 1
				else:
					run = 0
			var where := "right" if side > 0.0 else "left"
			check(under < 15, "%s, %s corner: the slime isn't on top of the ball there (%.2f s)" % [game, where, under / 60.0])
			check(longest < 150, "%s, %s corner: the ball's soon out of a corner the slime's at (longest %.1f s)" % [game, where, longest / 60.0])

	_restore()
	print("FAILS=%d" % fails)
	quit()
