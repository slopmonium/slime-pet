extends SceneTree
## Swaps slimes in the middle of every game: no script errors, the new one idle.
var main: Node
var backup := {}
func _initialize() -> void:
	seed(int(OS.get_environment("TEST_SEED")) if OS.has_environment("TEST_SEED") else 1)  # The same run every time.
	for path in [ProjectSettings.globalize_path(SaveStore.PATH)]:
		if FileAccess.file_exists(path):
			backup[path] = FileAccess.get_file_as_bytes(path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()
func frames(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	await frames(30)
	var other: String = main.adopt()
	var first: String = main.roster.ids()[0]
	var bad := 0
	for game: String in SlimeActivityCatalog.GAMES.keys():
		main.slime.play(game)
		await frames(300)
		var was: String = main.slime.brain.activity_name()
		main.switch_to(other if main.roster.active_id == first else first)
		await frames(5)
		var now: String = main.slime.brain.activity_name()
		var arm_ok: bool = not main.slime.arm.is_valid() or (main.slime.arm.call() as Array).is_empty() or (main.slime.arm.call()[0] as PackedVector2Array).is_empty()
		print("%-12s was=%-12s now=%-10s arm_clear=%s toys=%d" % [game, was, now, arm_ok, main.toybox.get_child_count()])
		# It starts nothing of the old one's, but a rain cloud left out still
		# invites whoever it rains on.
		var invited: bool = now == "cloud" and main.slime.feelings.wet > 0.0
		if (now != "" and not invited) or not arm_ok:
			bad += 1
		main._clean_up()
		await frames(90)
	print("FAILS=%d" % bad)
	for path: String in backup:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_buffer(backup[path])
		f.close()
	quit()
