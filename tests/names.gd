extends SceneTree
## Step 2 of several slimes: names, and renaming in the menu.
## godot --path <proj> --script res://tests/names.gd [-- shots]
var fails := 0
var main: Node
var backup := {}  # Real save files: path -> bytes.
var shots := "shots" in OS.get_cmdline_user_args()
const OUT := "user://test-shots/names"


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	seed(int(OS.get_environment("TEST_SEED")) if OS.has_environment("TEST_SEED") else 1)  # The same run every time.
	# The pool.
	var seen := {}
	var dup := PackedStringArray()
	var too_long := PackedStringArray()
	for n in SlimeNames.POOL:
		if seen.has(n.to_lower()):
			dup.append(n)
		seen[n.to_lower()] = true
		if n.length() > SlimeNames.MAX or SlimeNames.clean(n) != n:
			too_long.append(n)
	check(SlimeNames.POOL.size() >= 300, "pool has %d names" % SlimeNames.POOL.size())
	check(dup.is_empty(), "no name twice in the pool %s" % dup)
	check(too_long.is_empty(), "every pool name is clean and short enough %s" % too_long)

	# pick()
	var taken := PackedStringArray()
	for i in 100:
		taken.append(SlimeNames.pick(taken))
	var uniq := {}
	for n in taken:
		uniq[n.to_lower()] = true
	check(uniq.size() == 100, "100 picks are all different")
	var all := SlimeNames.POOL.duplicate()
	var low := PackedStringArray()
	for n in all:
		low.append(n.to_upper())
	var extra := SlimeNames.pick(low)
	check(extra != "" and not low.has(extra.to_upper()) and extra.length() <= SlimeNames.MAX + 3, "pool used up: still a new name (%s)" % extra)
	all.append(extra)
	check(not all.slice(0, -1).has(SlimeNames.pick(all)), "and another after that")

	# clean()
	check(SlimeNames.clean("  Sir   Wobbles  ") == "Sir Wobbles", "clean trims and squeezes spaces")
	check(SlimeNames.clean("Bo\tb\n") == "Bob", "clean drops control characters")
	check(SlimeNames.clean("Abcdefghijklmnopqrstuvwxyz").length() == SlimeNames.MAX, "clean cuts long names")
	check(SlimeNames.clean("   ") == "", "clean leaves nothing of only spaces")
	check(SlimeNames.clean("Café ✨") == "Café ✨", "clean keeps accents and emoji")

	# The app, from an old save without names: it names the slime.
	for path in [SaveStore.PATH]:
		var real := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(real):
			backup[real] = FileAccess.get_file_as_bytes(real)
	var sdir := ProjectSettings.globalize_path(SaveStore.DIR)
	if DirAccess.dir_exists_absolute(sdir):
		for f in DirAccess.get_files_at(sdir):
			backup[sdir.path_join(f)] = FileAccess.get_file_as_bytes(sdir.path_join(f))
	_wipe()
	var old := ConfigFile.new()
	old.set_value("pet", "color", 1)
	old.set_value("pet", "x", 0.5)
	old.set_value("pet", "last_seen", Time.get_unix_time_from_system() - 5.0)
	old.save(SaveStore.PATH)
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


func click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e)
		await frames(2)


func key(code: Key, unicode := 0) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.unicode = unicode if down else 0
		e.pressed = down
		root.push_input(e)
		await process_frame


func type_text(s: String) -> void:
	for ch in s:
		var code := OS.find_keycode_from_string(ch.to_upper())
		await key(code if code != KEY_NONE else KEY_SPACE, ch.unicode_at(0))


func saved_name() -> String:
	var cfg := ConfigFile.new()
	cfg.load(SaveStore.PATH)
	var own := ConfigFile.new()
	own.load(SaveStore.DIR.path_join(str(cfg.get_value("roster", "active", "")) + ".cfg"))
	return str(own.get_value("slime", "name", ""))


func shot(file: String, menu: SlimeMenu) -> void:
	if not shots:
		return
	await frames(3)
	DirAccess.make_dir_recursive_absolute(OUT)
	var img := root.get_texture().get_image()
	var b: Rect2 = menu._box.grow_individual(30, 90, 30, 30)
	var r := Rect2i(b).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	img.get_region(r).save_png(OUT.path_join(file))


func _run() -> void:
	await frames(20)
	var s: Slime = main.slime
	var menu: SlimeMenu = main.menu
	var first: String = s.pet_name
	check(first != "" and SlimeNames.POOL.has(first), "an old save's slime gets a name from the pool (%s)" % first)
	check(main.roster.active()["name"] == first and main._just_named, "the roster has it, marked new")
	check(first in s.speech.text, "it tells you its name: %s" % s.speech.text.c_escape())
	main._save()
	check(saved_name() == first, "the name is saved")

	# Open the menu and tap the name.
	main._open_menu(Vector2.ZERO)
	await frames(30)
	var nr: Rect2 = menu._name_rect()
	check(nr.has_area(), "the stats have a name line")
	await shot("1_menu.png", menu)
	await click(menu._box.position + nr.get_center())
	await frames(12)
	check(menu._naming and menu._name_input.has_focus(), "tapping the name starts renaming")
	check(menu._name_input.text == first and menu._name_input.has_selection(), "the old name is there, selected")
	await shot("2_naming.png", menu)

	# Type over it, then Enter.
	await type_text("Zig")
	check(menu._name_input.text == "Zig", "typing replaces it (%s)" % menu._name_input.text)
	await shot("3_typed.png", menu)
	await key(KEY_ENTER)
	await frames(3)
	check(not menu._naming and s.pet_name == "Zig", "Enter keeps it")
	check(main.roster.active()["name"] == "Zig" and saved_name() == "Zig", "and saves it")
	check("Zig" in s.speech.text, "the slime says it: %s" % s.speech.text.c_escape())
	check(menu.is_open(), "the menu stays open")
	await shot("4_renamed.png", menu)

	# Escape puts the old one back.
	await click(menu._box.position + nr.get_center())
	await frames(12)
	await type_text("Nope")
	await key(KEY_ESCAPE)
	await frames(3)
	check(not menu._naming and s.pet_name == "Zig" and menu.is_open(), "Escape cancels, menu stays open")

	# Backspace edits (and doesn't go back a page); a tap elsewhere keeps it.
	await click(menu._box.position + nr.get_center())
	await frames(12)
	await key(KEY_END)
	await type_text("gy")
	await key(KEY_BACKSPACE)
	await key(KEY_BACKSPACE)
	await key(KEY_BACKSPACE)
	await type_text("ppy")
	check(menu._name_input.text == "Zippy" and menu._page == SlimeMenu.Page.MAIN, "Backspace edits the name (%s)" % menu._name_input.text)
	var stats_bars: Rect2 = menu._items.filter(func(it): return it.kind == SlimeMenu.Kind.STATS)[0].rect
	await click(menu._box.position + Vector2(stats_bars.get_center().x, stats_bars.end.y - 6.0))
	await frames(3)
	check(not menu._naming and s.pet_name == "Zippy" and saved_name() == "Zippy", "a tap elsewhere keeps it")

	# Blank and too-long names.
	await click(menu._box.position + nr.get_center())
	await frames(12)
	await type_text("   ")
	await key(KEY_ENTER)
	await frames(3)
	check(s.pet_name == "Zippy", "a blank name is ignored")
	await click(menu._box.position + nr.get_center())
	await frames(12)
	await type_text("Abcdefghijklmnopqrstuv")
	check(menu._name_input.text.length() == SlimeNames.MAX, "the field stops at %d letters" % SlimeNames.MAX)
	await key(KEY_ENTER)
	await frames(3)
	check(s.pet_name == "Abcdefghijklmnop", "a long name is kept, cut short (%s)" % s.pet_name)

	# The tick saves; closing the menu while typing saves too.
	await click(menu._box.position + nr.get_center())
	await frames(12)
	await type_text("Tick")
	await click(menu._box.position + menu._name_ok_rect().get_center())
	await frames(3)
	check(s.pet_name == "Tick" and not menu._naming, "the tick keeps it")
	await click(menu._box.position + nr.get_center())
	await frames(12)
	await type_text("Gone")
	menu.close()
	await frames(20)
	check(s.pet_name == "Gone" and not menu._name_input.has_focus(), "closing the menu keeps it, keyboard let go")

	# Loads back, and isn't renamed again.
	var again := SaveStore.new().load_into(Settings.new())
	check(again["roster"].active()["name"] == "Gone", "the new name loads back")

	# Dark theme screenshot of the field.
	if shots:
		main.appearance.choose(2)
		main._open_menu(Vector2.ZERO)
		await frames(30)
		await click(menu._box.position + menu._name_rect().get_center())
		await frames(12)
		await type_text("Mo")
		await shot("5_dark.png", menu)
		menu.close()
		await frames(20)
		main.appearance.choose(0)
	_restore()
	print("FAILS=%d" % fails)
	quit()
