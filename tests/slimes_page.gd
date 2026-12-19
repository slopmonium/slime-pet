extends SceneTree
## Step 4: the menu's Slimes page.
## godot --path <proj> --script res://tests/slimes_page.gd [-- shots]
var fails := 0
var main: Node
var menu: SlimeMenu
var backup := {}
var shots := "shots" in OS.get_cmdline_user_args()
var record := "frames" in OS.get_cmdline_user_args()
var _n := 0
var _f := 0
const OUT := "user://test-shots/page"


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
	DirAccess.make_dir_recursive_absolute(OUT)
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
		if record and menu != null and menu.visible:
			_f += 1
			if _f % 2 == 0:
				_n += 1
				var img := root.get_texture().get_image()
				var c := Vector2i(menu._box.get_center()) if menu.visible else Vector2i(800, 700)
				var r := Rect2i(c.x - 300, 999 - 760, 600, 760)
				r.position.x = clampi(r.position.x, 0, img.get_width() - 600)
				img.get_region(r).save_png("user://test-shots/pagegif/f_%05d.png" % _n)


func click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e)
		await frames(2)
	await frames(14)  # It springs back, then acts.


func key(code: Key, unicode := 0) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.unicode = unicode if down else 0
		e.pressed = down
		root.push_input(e)
		await process_frame


func type_text(t: String) -> void:
	for ch in t:
		await key(OS.find_keycode_from_string(ch.to_upper()), ch.unicode_at(0))


## The item doing `act` (with `arg`, if given).
func item(act: StringName, arg: Variant = null) -> Variant:
	for it in menu._items:
		if it.act == act and (arg == null or it.arg == arg):
			return it
	return null


func press(act: StringName, arg: Variant = null) -> void:
	var it = item(act, arg)
	if it == null:
		check(false, "no %s button" % act)
		return
	await click(menu._box.position + it.rect.get_center())
	if record:
		await frames(40)


func shot(file: String) -> void:
	if not shots:
		return
	await frames(4)
	var img := root.get_texture().get_image()
	var b: Rect2 = menu._box.grow_individual(30, 90, 30, 30)
	img.get_region(Rect2i(b).intersection(Rect2i(Vector2i.ZERO, img.get_size()))).save_png(OUT.path_join(file))


func _run() -> void:
	await frames(30)
	DirAccess.make_dir_recursive_absolute("user://test-shots/pagegif")
	menu = main.menu
	var roster: SlimeRoster = main.roster
	var s: Slime = main.slime
	s.wear_hat("cowboy")
	main._open_menu(Vector2.ZERO)
	await frames(30)
	check(item(&"page", SlimeMenu.Page.SLIMES) != null, "the first page has Slimes")
	var last = menu._items[-1]
	check(last.label == "Settings" and last.rect.size.x > item(&"page", SlimeMenu.Page.FEED).rect.size.x * 1.5, "Settings, the odd one out, goes all the way across")
	await shot("1_main.png")
	await press(&"page", SlimeMenu.Page.SLIMES)
	await frames(20)
	check(menu._page == SlimeMenu.Page.SLIMES, "it opens the Slimes page")
	check(menu._rows().size() == 1 and item(&"bring_out").off and item(&"bye").off, "one slime: it's out, no goodbye")
	await shot("2_one.png")

	# Adopt two.
	var first := roster.active_id
	await press(&"adopt")
	check(roster.size() == 1 and menu._confirm_adopt and item(&"adopt_yes") != null and item(&"adopt_no") != null, "Adopt asks first")
	check(item(&"adopt").on and item(&"bring_out") == null, "the adopt button stays lit, the slime buttons make way")
	await shot("2b_adopt_ask.png")
	await press(&"adopt_no")
	check(roster.size() == 1 and not menu._confirm_adopt and item(&"bring_out") != null, "Not now adopts nobody")
	await press(&"adopt")
	await press(&"adopt_yes")
	await frames(10)
	check(roster.size() == 2 and roster.active_id != first and menu.is_open(), "Adopt: a new one is out, menu still open")
	check(menu._picked == roster.active_id, "and it's picked")
	s.wear_hat("party")
	await press(&"adopt")
	await press(&"slime", first)
	check(not menu._confirm_adopt and roster.size() == 2, "picking a row drops the question")
	await press(&"adopt")
	await press(&"adopt_yes")
	await frames(10)
	var third := roster.active_id
	check(roster.size() == 3, "three slimes")
	await frames(10)
	await shot("3_three.png")

	# Pick the first and bring it out.
	await press(&"slime", first)
	check(menu._picked == first and not item(&"bring_out").off, "picking a slime that's in offers Bring out")
	await shot("4_picked.png")
	await press(&"bring_out")
	await frames(10)
	check(roster.active_id == first and s.hat.id() == "cowboy" and item(&"slime", first).on, "Bring out: the first one's out again")
	check(item(&"bring_out").off, "and its Bring out is off")

	# Rename the third from its row.
	await press(&"slime", third)
	await press(&"rename_row")
	check(menu._naming and menu._naming_id == third, "Rename starts on its row")
	await shot("5_renaming.png")
	for ch in "Pip":
		await type_text(ch)
		if record:
			await frames(8)
	await key(KEY_ENTER)
	await frames(4)
	check(roster.find(third)["name"] == "Pip" and roster.active_id == first and s.pet_name != "Pip", "renamed without bringing it out")
	check(item(&"slime", third).label == "Pip", "the list shows the new name")

	# Goodbye, with a question first.
	await press(&"bye")
	check(menu._confirm_bye and item(&"bye_yes") != null and item(&"bye_no") != null, "Say bye asks first")
	await shot("6_confirm.png")
	await press(&"bye_no")
	check(roster.size() == 3 and not menu._confirm_bye, "Keep keeps it")
	await press(&"bye")
	check(item(&"bye_yes").off and item(&"bye_yes").label == "Goodbye (2)", "Goodbye starts off, counting 2")
	await press(&"bye_yes")
	check(roster.size() == 3, "pressing it early does nothing")
	await frames(60)
	check(item(&"bye_yes").off and item(&"bye_yes").label == "Goodbye (1)", "then 1")
	await shot("6b_counting.png")
	await frames(60)
	check(not item(&"bye_yes").off and item(&"bye_yes").label == "Goodbye", "after 2 s it's on")
	await shot("6c_ready.png")
	await press(&"bye_yes")
	await frames(4)
	check(roster.size() == 2 and roster.find(third).is_empty() and menu._picked == roster.active_id, "Goodbye lets it go")

	# Lots of them: the list scrolls.
	for i in 6:
		main.adopt()
	main.menu.close()
	await frames(20)
	main._open_menu(Vector2.ZERO)
	await frames(30)
	check(menu._page == SlimeMenu.Page.SLIMES, "it reopens on the Slimes page")
	check(menu._rows().size() == 8 and menu._bar.has_area() and menu._shown_rows() == SlimeMenu.SLIME_ROWS, "8 slimes: %d at a time, with a scroll bar" % SlimeMenu.SLIME_ROWS)
	check(menu._scroll_to == 0, "scrolled to the top")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.position = menu._box.position + menu._list_view.get_center()
	for i in 6:
		root.push_input(wheel)
		await frames(2)
	await frames(30)
	check(menu._scroll_to == menu._max_scroll() and menu._preview_from >= 3, "the wheel scrolls it, pictures follow (from row %d)" % menu._preview_from)
	await shot("7_scrolled.png")
	main.appearance.choose(2)
	await frames(20)
	await shot("8_dark.png")
	main.appearance.choose(0)
	var again := SaveStore.new().load_into(Settings.new())
	check(again["roster"].size() == 8 and again["roster"].find(first)["name"] == roster.find(first)["name"], "it's all saved")
	_restore()
	print("FAILS=%d" % fails)
	quit()
