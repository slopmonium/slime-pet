extends SceneTree
## Step 6: visits. Invite one of your slimes over from the Slimes page; it
## hops in, stays until you send it home (never on its own), has a card of
## its own on right-click, and keeps what it gains in its own record.
## godot --path <proj> --script res://tests/visits.gd [-- shots]
var fails := 0
var main: Node
var menu: SlimeMenu
var backup := {}
var shots := "shots" in OS.get_cmdline_user_args()
var record := "frames" in OS.get_cmdline_user_args()
var _n := 0
var _f := 0
const OUT := "user://test-shots/visit"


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




var cur := Vector2(-500, -500)
var _pressed := false
var _cursors := []


func frames(n: int) -> void:
	for i in n:
		await process_frame
		if record:
			_f += 1
			if _f % 4 == 0:
				_n += 1
				DirAccess.make_dir_recursive_absolute(OUT + "/frames")
				root.get_texture().get_image().save_png(OUT + "/frames/f_%05d.png" % _n)
				_cursors.append([cur.x, cur.y, _pressed])
				var f := FileAccess.open(OUT + "/frames/cursor.json", FileAccess.WRITE)
				f.store_string(JSON.stringify(_cursors))
				f.close()


## Glides the cursor to `to` over a few frames (so the recording shows it).
func glide(to: Vector2, n := 12) -> void:
	var from := cur
	for i in n:
		cur = from.lerp(to, (i + 1.0) / n)
		main.cursor_override = cur
		await frames(1)


func click(at: Vector2) -> void:
	if record:
		await glide(at)
	cur = at
	main.cursor_override = at
	for down in [true, false]:
		_pressed = down
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e)
		await frames(2)
	await frames(14)  # It springs back, then acts.


func right_click(at: Vector2) -> void:
	if record:
		await glide(at)
	cur = at
	main.cursor_override = at
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_RIGHT
	e.pressed = true
	e.position = at
	e.global_position = at
	root.push_input(e)
	await frames(2)
	e = e.duplicate()
	e.pressed = false
	root.push_input(e)
	await frames(2)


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
		await frames(20)


func shot(file: String, whole := false) -> void:
	if not shots:
		return
	await frames(4)
	var img := root.get_texture().get_image()
	if whole:
		img.save_png(OUT.path_join(file))
		return
	var b: Rect2 = menu._box.grow_individual(30, 90, 30, 30)
	img.get_region(Rect2i(b).intersection(Rect2i(Vector2i.ZERO, img.get_size()))).save_png(OUT.path_join(file))


func game_picks(s: Slime) -> int:
	var n := 0
	for i in 300:
		var a := s.brain.pick_activity()
		if a != null and SlimeActivityCatalog.GAMES.has(a.name) and a.name != "ball":
			n += 1
	return n


func _run() -> void:
	await frames(30)
	menu = main.menu
	var roster: SlimeRoster = main.roster
	var host: Slime = main.slime
	var a := roster.active_id
	var b: String = main.adopt()
	var c: String = main.adopt()
	main.switch_to(a)
	await frames(30)
	host.place(Vector2(main.desktop.world.size.x * 0.35, main.desktop.world.end.y))
	host.speech.hush()
	await frames(30)
	check(roster.size() == 3 and roster.active_id == a and main.slimes.size() == 1, "three slimes, the first one out, alone")

	# Nothing comes to visit on its own.
	await frames(600)
	check(main.visitor() == null and main.slimes.size() == 1, "10 s on: nobody has come to visit on their own")

	# The Slimes page: Invite over.
	main._open_menu(host.body.rect.get_center())
	await frames(30)
	await press(&"page", SlimeMenu.Page.SLIMES)
	await frames(10)
	check(item(&"invite") != null and item(&"invite").off, "the one that's out can't be invited (Invite over is off)")
	await press(&"slime", b)
	var inv = item(&"invite")
	check(inv != null and not inv.off, "a slime that's in: Invite over")
	var chips := []
	for it in menu._items:
		if it.kind == SlimeMenu.Kind.CHIP and it.act != &"adopt":
			chips.append(it)
	check(chips.size() == 4 and is_equal_approx(chips[0].rect.position.y, chips[1].rect.position.y) and chips[2].rect.position.y > chips[0].rect.end.y, "four buttons, in two rows of two")
	await shot("1_invite.png")
	host.brain.think_t = 9999.0  # It stays put while you ask...
	var host_x := host.position.x  # ...so this is where it is when the visitor's asked over.
	await press(&"invite")
	await frames(4)
	var guest: Slime = main.visitor()
	check(guest != null and main._ids[guest] == b and guest.host == host, "Invite over: it's visiting")
	check(main.slimes.size() == 2 and menu.guest == guest and menu.guest_id == b, "two out; the menu knows who's visiting")
	var w: Rect2 = main.desktop.world
	var start_x := guest.position.x
	check(absf(start_x - w.end.x) < 200.0 * main.desktop.ui_scale or absf(start_x - w.position.x) < 200.0 * main.desktop.ui_scale, "it pops in at the edge of the screen")
	check(signf(start_x - w.get_center().x) != signf(host_x - w.get_center().x), "on the far side from its host")
	check(item(&"send_home", b) != null and item(&"invite") == null, "its row offers Send home instead")
	await frames(20)
	await shot("2_visiting_row.png")
	menu.close()
	await frames(240)
	check(absf(guest.position.x - host.position.x) < absf(start_x - host.position.x) - 100.0, "it hops over to its host")
	await shot("3_hopped_in.png", true)

	# It plays, but leaves its host's toys alone.
	check(game_picks(guest) == 0, "a visitor never gets the toys out (it may join a ball that's out)")
	check(game_picks(host) > 0, "its host still does")

	# Its own stats, saved to its record.
	guest.needs.happiness = 33.3
	guest.skills.practise("fetch", 600.0)
	main._save()
	check(guest.skills.skill("fetch") > 0.0 and str(roster.find(b)["pet"]).contains("fetch"), "and what it learns")
	check(absf(float(roster.find(b)["pet"]["happiness"]) - 33.3) < 0.01, "what the visitor feels is saved to its own record")
	check(absf(host.needs.happiness - 33.3) > 0.01, "not its host's")

	# Its card.
	await right_click(guest.body.rect.get_center())
	await frames(30)
	check(menu.is_visitor_card() and menu._page == SlimeMenu.Page.VISITOR, "right-click on the visitor: its card")
	check(menu._title() == "%s is visiting" % guest.pet_name, "titled with its name")
	check(item(&"back") == null and item(&"send_home", b) != null and item(&"guest_out", b) != null, "Send home and Bring out, no Back")
	check(absf(menu._box.get_center().x - guest.position.x) < menu._box.size.x * 0.6 + 80.0, "over the visitor")
	check(not guest.show_bubbles and host.show_bubbles, "the visitor's bubbles make way, not its host's")
	await shot("4_card.png")
	await shot("4b_card_whole.png", true)
	menu.close()
	await frames(20)
	await right_click(host.body.rect.get_center())
	await frames(30)
	check(menu.is_open() and menu._page != SlimeMenu.Page.VISITOR, "right-click on its host: the usual menu")
	menu.close()
	await frames(20)

	# One at a time: inviting another sends this one home.
	var felt := guest.needs.happiness
	main.invite(c)
	await frames(10)
	var g2: Slime = main.visitor()
	check(g2 != null and main._ids[g2] == c and main.slime_out(b) == null and main.slimes.size() == 2, "inviting another: the first goes home, one visitor at a time")
	check(absf(float(roster.find(b)["pet"]["happiness"]) - felt) < 0.01, "and takes what it felt home")

	# No timer: it stays till you send it home.
	await frames(3600)
	check(main.visitor() == g2, "a minute on it's still here (no timer)")

	# Send home from its card.
	await right_click(g2.body.rect.get_center())
	await frames(30)
	g2.needs.fullness = 12.5
	await press(&"send_home", c)
	await frames(20)
	check(main.visitor() == null and main.slimes.size() == 1, "Send home: it's gone")
	check(not menu.visible, "and its card closes")
	check(absf(float(roster.find(c)["pet"]["fullness"]) - 12.5) < 1.0, "its record kept what it was")
	await frames(30)

	# Bring out from the card: the visitor becomes the one that's out.
	main.invite(b)
	await frames(60)
	await right_click(main.visitor().body.rect.get_center())
	await frames(30)
	await press(&"guest_out", b)
	await frames(30)
	check(roster.active_id == b and main.visitor() == null and main.slimes.size() == 1, "Bring out on its card: it's the one out now, the visit's over")
	main.switch_to(a)
	await frames(30)

	# Switching sends the visitor home; so does saying goodbye to it.
	main.invite(b)
	await frames(10)
	main.switch_to(c)
	await frames(10)
	check(main.visitor() == null and main.slimes.size() == 1 and roster.active_id == c, "bringing out another: the visit's over")
	main.switch_to(a)
	main.invite(c)
	await frames(10)
	main._rename(c, "Visitor Vee")
	check(main.visitor().pet_name == "Visitor Vee", "renaming the visitor renames it on screen")
	main.visitor().brain.start_activity(main.visitor().brain._catalog.find("dance"))
	main._clean_up()
	check(main.visitor().brain.activity == null, "Clean up stops the visitor too")
	main.let_go(c)
	await frames(10)
	check(main.visitor() == null and roster.find(c).is_empty() and main.slimes.size() == 1, "goodbye to the visitor: gone for good")

	# The visit isn't kept: a restart starts with nobody visiting.
	main.invite(b)
	await frames(10)
	main._save()
	var again: Node = load("res://main.tscn").instantiate()
	main.queue_free()
	await frames(2)
	root.add_child(again)
	await frames(20)
	check(again.visitor() == null and again.slimes.size() == 1 and again.roster.size() == 2, "after a restart nobody's visiting")
	print("FAILS=%d" % fails)
	again.queue_free()
	await frames(2)
	_restore()
	quit(1 if fails > 0 else 0)
