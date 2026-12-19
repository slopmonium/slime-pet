extends SceneTree
## Step 3 of several slimes: switching which slime is out, adopting, letting go.
## godot --path <proj> --script res://tests/swap.gd [-- frames]
var fails := 0
var main: Node
var backup := {}
var record := "frames" in OS.get_cmdline_user_args()
const OUT := "user://test-shots/swap"
var _shot := 0
var _log: Array = []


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
	if record:
		DirAccess.make_dir_recursive_absolute(OUT)
		for f in DirAccess.get_files_at(OUT):
			DirAccess.remove_absolute(OUT.path_join(f))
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
		if record and _shot >= 0:
			_shot += 1
			root.get_texture().get_image().save_png(OUT.path_join("f_%05d.png" % _shot))
			var s: Slime = main.slime
			_log.append([s.body.rect.get_center().x, s.body.rect.get_center().y])


func file_has(id: String) -> bool:
	return FileAccess.file_exists(SaveStore.DIR.path_join(id + ".cfg"))


func _run() -> void:
	_shot = -1
	await frames(30)
	var s: Slime = main.slime
	var roster: SlimeRoster = main.roster
	var a_id := roster.active_id
	var a_name := s.pet_name
	check(roster.size() == 1 and a_name != "", "first run: one slime, %s" % a_name)

	# Dress A up and get things going.
	s.wear_hat("cowboy")
	s.set_color(2)
	s.treasure = 5
	s.needs.fullness = 40.0
	s.form.become_cube()
	s.form.become_cat()
	s.belly.add(0, s.head(), 0.0)
	s.play("slimelings")
	await frames(240)
	var kids: int = main.toybox.count("slimeling")
	main.toybox.spawn_ball(s.position + Vector2(200, -150), Vector2.ZERO)
	await frames(20)
	var ball: Toy = main.toybox.ball()
	check(s.form.is_cube() and s.form.is_cat() and s.ears.design != null, "A is a cat-cube with ears")
	check(kids > 0, "A has %d slimelings out" % kids)
	var x_before := s.position.x
	s.say("Something", 5.0)

	# Adopt B.
	_shot = 0 if record else -1
	await frames(20)
	var b_id: String = main.adopt()
	await frames(4)
	check(b_id != "" and roster.size() == 2 and roster.active_id == b_id, "adopt: a second slime, and it's out")
	var b: Dictionary = roster.find(b_id)
	check(s.pet_name == b["name"] and b["name"] != a_name, "B has its own name (%s)" % s.pet_name)
	check(s.color_index != 2 and s.color_index != Slime.RAINBOW, "B has a new color (%d)" % s.color_index)
	check(s.hat.id() == "" and s.treasure == 0 and s.scarves.is_empty(), "B starts with nothing")
	check(not s.form.is_cube() and not s.form.is_cat() and s.ears.design == null and s.body.cube < 0.01, "B isn't a cube or a cat")
	check(s.belly.items.is_empty() and s.brain.activity == null, "B's belly is empty and it isn't playing")
	check("Nice to meet you" in s.speech.text, "B introduces itself: %s" % s.speech.text.c_escape())
	check(absf(s.position.x - x_before) < 40.0 * s.body.px, "B is where A was (%.0f, %.0f)" % [x_before, s.position.x])
	check(is_instance_valid(ball) and not ball.is_queued_for_deletion(), "the ball is still out")
	await frames(10)
	check(main.toybox.count("slimeling") == 0, "A's slimelings went with it")
	var a: Dictionary = roster.find(a_id)
	check(a["pet"]["hat"] == "cowboy" and a["pet"]["treasure"] == 5 and a["pet"]["color"] == 2, "A's record kept its hat, treasure and color")
	check(file_has(a_id) and file_has(b_id), "both are saved")
	await frames(120)

	# B plays and eats a bit; A is paused even if a long time passes.
	s.treasure = 3
	a["last_seen"] = Time.get_unix_time_from_system() - 5.0 * 3600.0
	var a_full: float = a["pet"]["fullness"]
	check(main.switch_to(a_id), "switch back to A")
	await frames(4)
	check(s.pet_name == a_name and s.hat.id() == "cowboy" and s.color_index == 2 and s.treasure == 5, "A is back as it was")
	check(absf(s.needs.fullness - a_full) < 0.5, "A was paused while it was in (fullness %.1f, was %.1f)" % [s.needs.fullness, a_full])
	check(not s.form.is_cube() and not s.form.is_cat(), "A's cube and cat forms went when it went in")
	check(roster.find(b_id)["pet"]["treasure"] == 3, "B's record kept what it found")
	check("it's me" in s.speech.text, "A says hi: %s" % s.speech.text.c_escape())
	await frames(150)
	_shot = -1

	check(not main.switch_to(a_id), "switching to the one that's out does nothing")
	check(not main.switch_to("nope"), "switching to an unknown slime does nothing")

	# Held while swapped.
	main.hand.dragging = s
	s.grab(s.head())
	main.switch_to(b_id)
	await frames(3)
	check(main.hand.dragging == null and s.brain.state != SlimeBrain.State.HELD, "a held slime is let go when it's swapped")
	check(s.body.feet.y > s.world.end.y - 3.0, "and the new one stands on the floor")

	# Letting go.
	check(main.let_go(a_id) and roster.size() == 1 and roster.active_id == b_id, "let go of A (not out)")
	await frames(2)
	check(not file_has(a_id), "A's file is gone")
	check(not main.let_go(b_id), "can't let go of the last one")
	var c_id: String = main.adopt()
	check(main.let_go(c_id) and roster.active_id == b_id and s.pet_name == roster.find(b_id)["name"], "letting go of the one out brings out another")

	# Full.
	while not roster.is_full():
		roster.add(SlimeNeeds.new().to_dict(), "x")
	check(main.adopt() == "" and roster.size() == SlimeRoster.MAX, "no adopting past %d" % SlimeRoster.MAX)

	# Loads back.
	main._save()
	var again: Dictionary = SaveStore.new().load_into(Settings.new())
	check(again["roster"].active_id == b_id and again["roster"].size() == SlimeRoster.MAX, "the roster loads back with B out")

	if record:
		var f := FileAccess.open(OUT.path_join("log.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(_log))
		f.close()
	_restore()
	print("FAILS=%d" % fails)
	quit()
