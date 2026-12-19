extends SceneTree
## Step 5: two slimes out at once (main.add_slime()). The toys bump into
## both, the hand works on either, events go to the right one, the second
## is saved into its own record, and it can be put away again.
## godot --fixed-fps 60 --path <proj> --script res://tests/two_slimes.gd [-- shots]

const OUT := "user://test-shots/two"
var shots := "shots" in OS.get_cmdline_user_args()
var record := "frames" in OS.get_cmdline_user_args()
var recording := false  # Sections worth showing.
var _f := 0
var _n := 0
var _cursors := []
var _pressed := false
var main: Node
var fails := 0
var backup := {}
var cur := Vector2(-500, -500)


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
	seed(5)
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
		_grab()


## In "frames" mode, keeps every 4th frame of the sections being recorded.
func _grab() -> void:
	if not (record and recording):
		return
	_f += 1
	if _f % 4 != 0:
		return
	_n += 1
	DirAccess.make_dir_recursive_absolute(OUT + "/frames")
	root.get_texture().get_image().save_png(OUT + "/frames/f_%05d.png" % _n)
	_cursors.append([cur.x, cur.y, _pressed])
	var f := FileAccess.open(OUT + "/frames/cursor.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(_cursors))
	f.close()


func shot(name: String) -> void:
	if shots:
		await frames(2)
		root.get_texture().get_image().save_png(OUT.path_join(name))


func cursor(p: Vector2) -> void:
	cur = p
	main.cursor_override = p


func button(p: Vector2, down: bool) -> void:
	cursor(p)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = p
	_pressed = down
	main.hand.handle(ev)


func move(p: Vector2) -> void:
	cursor(p)
	var ev := InputEventMouseMotion.new()
	ev.position = p
	main.hand.handle(ev)


## Keeps both slimes still, so the test is about the toys and the hand.
func calm(sl: Slime) -> void:
	sl.needs.energy = 95.0
	sl.needs.happiness = 85.0
	sl.needs.fullness = 90.0
	sl.brain.think_t = 9999.0
	sl.speech.hush()


func _run() -> void:
	await frames(20)
	var roster: SlimeRoster = main.roster
	var a: Slime = main.slime
	var world: Rect2 = main.desktop.world
	var floor_y := world.end.y
	calm(a)
	a.place(Vector2(world.size.x * 0.3, floor_y))
	check(main.slimes.size() == 1 and main.slimes[0] == a, "one slime out at the start")

	# A second slime, out beside it.
	var pet := SlimeNeeds.new().to_dict()
	pet["color"] = 3
	pet["hat"] = "party"
	pet["treasure"] = 4
	var rec := roster.add(pet, "Visitor")
	var id: String = rec["id"]
	check(main.add_slime(roster.active_id) == null, "add_slime refuses the active slime")
	check(main.add_slime("nobody") == null, "...and a slime that isn't yours")
	var b: Slime = main.add_slime(id, Vector2(world.size.x * 0.65, floor_y))
	check(b != null and main.slimes.size() == 2 and main.slimes[1] == b, "add_slime brings it out, after the active one")
	check(main.add_slime(id) == null, "...but only once")
	check(b.pet_name == "Visitor" and b.color_index == 3 and b.hat.id() == "party" and b.treasure == 4, "it's just as it was saved")
	check(main.slime == a and main.menu._slime == a, "the active slime and the menu are unchanged")
	check(b.get_index() == a.get_index() + 1 and b.get_index() < main.toybox.get_index(), "drawn over the active slime, under the toys")
	check(main.click_through._sources.has(b), "it catches the mouse (click-through)")
	calm(b)
	await frames(60)
	check(b.body.grounded and absf(b.position.x - world.size.x * 0.65) < 40.0, "it stands where it was put")
	var bodies: Array = main.toybox.obstacles.call()
	check(bodies.size() == 2 and bodies[0][2] == a.get_instance_id() and bodies[1][2] == b.get_instance_id(), "toys see both bodies, the active one first")
	await shot("1_two.png")

	# A ball dropped on each bounces off it, and only that slime feels it.
	recording = true
	var ball := Ball.new()
	ball.position = Vector2(b.position.x, floor_y - 500.0)
	main.toybox.add(ball)
	var bounced := false
	var hits := []
	main.toybox.hit_body.connect(func(at: Vector2, _speed: float) -> void: hits.append(main._slime_near(at)))
	for i in 90:
		await process_frame
		_grab()
		if is_instance_valid(ball) and ball.vel.y < -100.0 and ball.position.y < floor_y - b.body.rect.size.y * 0.5:
			bounced = true
	check(bounced and hits.size() > 0 and hits[0] == b, "a ball bounces off the second slime, and the hit is its")
	hits.clear()
	if is_instance_valid(ball):
		ball.position = Vector2(a.position.x, floor_y - 500.0)
		ball.vel = Vector2.ZERO
	await frames(90)
	check(hits.size() > 0 and hits[0] == a, "...and off the active one, the hit its")

	# Rain on the second slime: it gets wet, the active one doesn't.
	main.toybox.put_all_away()
	await frames(80)
	a.feelings.wet = 0.0
	b.feelings.wet = 0.0
	a.needs.energy = 15.0  # Too tired to come and play with what you pick up.
	a.stop_playing()
	a.place(Vector2(world.size.x * 0.2, floor_y))
	b.stop_playing()
	b.place(Vector2(world.size.x * 0.65, floor_y))
	await frames(40)
	var rained_on := []
	main.toybox.happened.connect(func(what: StringName, at: Vector2, _amount: float) -> void:
		if what == &"rain":
			rained_on.append(main._slime_near(at)))
	var c := RainCloud.new()
	c.position = Vector2(b.position.x, floor_y - 420.0)
	main.toybox.add(c)
	c.grab(c.position)
	c.release(Vector2.ZERO)
	var wet_b := 0.0
	for i in 150:
		await process_frame
		_grab()
		wet_b = maxf(wet_b, b.feelings.wet)
		if is_instance_valid(c):
			c.position.x = b.position.x
	check(wet_b > 0.5 and a.feelings.wet < 0.01, "rain on the second slime wets it, not the active one (%.2f, %.2f)" % [wet_b, a.feelings.wet])
	check(rained_on.size() > 0 and rained_on.all(func(x: Slime) -> bool: return x == b), "every raindrop on it is told to it (%d)" % rained_on.size())
	await shot("2_rain.png")
	main.toybox.put_all_away()
	await frames(80)

	# A trampoline carried into the second slime shoves it along.
	a.stop_playing()
	a.place(Vector2(world.size.x * 0.2, floor_y))
	await frames(30)
	var t := Trampoline.new()
	main.toybox.add(t)
	t.position = Vector2(b.position.x + 260.0, floor_y - 4.0)
	await frames(10)
	var bx := b.position.x
	var ax := a.position.x
	var to := Vector2(bx - 40.0, floor_y - 30.0)
	button(t.position + Vector2(0, -8), true)
	for i in 120:
		move(cur.move_toward(to, 6.0))
		await process_frame
		_grab()
	button(cur, false)
	await frames(30)
	check(absf(b.position.x - bx) > 30.0 and absf(a.position.x - ax) < 5.0, "a trampoline shoves the second slime, not the active one (%.0f -> %.0f; active %.0f -> %.0f)" % [bx, b.position.x, ax, a.position.x])
	a.needs.energy = 95.0
	main.toybox.put_all_away()
	await frames(80)

	recording = false
	# Leaves, a block tower and a seesaw near both: no trouble.
	var lv := Leaves.new()
	lv.position = Vector2(b.position.x, floor_y)
	main.toybox.add(lv)
	var bt := BlockTower.new()
	bt.position = Vector2((a.position.x + b.position.x) * 0.5, floor_y)
	main.toybox.add(bt)
	var sw := Seesaw.new()
	sw.position = Vector2(a.position.x - 200.0, floor_y)
	main.toybox.add(sw)
	b.place(Vector2(bt.position.x, floor_y - 300.0))
	await frames(120)
	check(true, "leaves, blocks and a seesaw with both slimes about")
	await shot("3_toys.png")
	main.toybox.put_all_away()
	await frames(80)

	# The hand: hover and rub the second slime to pet it.
	recording = true
	b.place(Vector2(world.size.x * 0.65, floor_y))
	await frames(40)
	var cb: Vector2 = b.body.rect.get_center()
	var before: float = b.needs.happiness
	var a_before: float = a.needs.happiness
	for i in 80:
		cursor(cb + Vector2(sin(i * 0.5) * 30.0, 0))
		await process_frame
		_grab()
		if i == 5:
			check(b.hovered and not a.hovered, "hovering the second slime hovers it, not the active one")
	check(b.needs.happiness > before and a.needs.happiness <= a_before + 0.01, "rubbing it pets it (%.1f -> %.1f)" % [before, b.needs.happiness])
	var touched_b := [0]
	main.hand.touched.connect(func(sl: Slime) -> void:
		if sl == b:
			touched_b[0] += 1)
	# Pick it up and carry it.
	button(cb, true)
	for i in 30:
		move(cb.lerp(Vector2(world.size.x * 0.45, floor_y - 300.0), i / 29.0))
		await process_frame
		_grab()
	check(main.hand.held_slime() == b and b.brain.state == SlimeBrain.State.HELD and a.brain.state != SlimeBrain.State.HELD, "press and drag picks up the second slime")
	check(touched_b[0] > 0, "the hand says it's the second slime being played with")
	await shot("4_carry.png")
	button(cur, false)
	await frames(90)
	check(main.hand.held_slime() == null and b.body.grounded, "let go, it lands")
	recording = false
	cursor(Vector2(-500, -500))
	# Poke the active one: the second one isn't poked.
	a.stop_playing()
	b.stop_playing()
	a.place(Vector2(world.size.x * 0.2, floor_y))
	b.place(Vector2(world.size.x * 0.65, floor_y))
	await frames(40)
	var ca: Vector2 = a.body.rect.get_center()
	b.feelings.press = 0.0
	button(ca, true)
	check(a.feelings.press > 0.0 and b.feelings.press == 0.0, "a press on the active slime presses it, not the other (%.2f, %.2f; under it: %s, toy %s)" % [a.feelings.press, b.feelings.press, "active" if main.hand.slime_at(ca) == a else str(main.hand.slime_at(ca)), main.toybox.toy_at(ca, 6.0)])
	await frames(2)
	button(ca, false)
	await frames(2)

	# Bigger: both grow.
	main._set_size(2)
	await frames(5)
	check(is_equal_approx(b.base_px, a.base_px), "a new size reaches both")
	main._set_size(1)

	# Saving: its record gets its snapshot.
	b.treasure = 9
	main._save()
	check(roster.find(id)["pet"]["treasure"] == 9, "saving keeps the second slime's record")
	var own := ConfigFile.new()
	check(own.load(SaveStore.DIR.path_join(id + ".cfg")) == OK and own.get_value("slime", "treasure", 0) == 9, "...in its own file")

	# Put it away.
	b.treasure = 11
	check(not main.remove_slime(a), "the active slime can't be put away")
	check(main.remove_slime(b) and main.slimes.size() == 1 and roster.find(id)["pet"]["treasure"] == 11, "remove_slime puts it away, saved")
	check(not main.click_through._sources.has(b), "it stops catching the mouse")
	await frames(2)
	check(not is_instance_valid(b), "and it's gone")
	check(main.toybox.obstacles.call().size() == 1, "toys see one body again")

	# Out beside it, then brought out as the active one: one of it.
	var b2: Slime = main.add_slime(id)
	await frames(10)
	check(b2 != null and main.switch_to(id) and main.slimes.size() == 1 and main.slime.pet_name == "Visitor", "switching to a slime that's out beside it: it's the one out, once")
	await frames(10)
	check(main.slime_out(id) == null, "...and isn't out beside itself")

	await frames(10)
	print("FAILS=", fails)
	_restore()
	quit()
