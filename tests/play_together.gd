extends SceneTree
## Step 7: playing together. A slime and its visitor bump instead of passing
## through each other, hug after a hard bump, greet each other, stroll
## together and pass the ball.
## godot --path <proj> --script res://tests/play_together.gd [-- shots]
var fails := 0
var main: Node
var menu: SlimeMenu
var backup := {}
var shots := "shots" in OS.get_cmdline_user_args()
var record := "frames" in OS.get_cmdline_user_args()
var _n := 0
var _f := 0
const OUT := "user://test-shots/play2"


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


func game_picks(s: Slime, skip_ball := true) -> int:
	var n := 0
	for i in 300:
		var a := s.brain.pick_activity()
		if a != null and SlimeActivityCatalog.GAMES.has(a.name) and not (skip_ball and a.name == "ball"):
			n += 1
	return n


func calm(sl: Slime) -> void:
	sl.needs.energy = 95.0
	sl.needs.happiness = 85.0
	sl.needs.fullness = 90.0
	sl.brain.think_t = 9999.0
	sl.speech.hush()


func overlap(a: Slime, b: Slime) -> float:
	var ra := a.body.rect
	var rb := b.body.rect
	var l := ra if ra.get_center().x <= rb.get_center().x else rb
	var r := rb if l == ra else ra
	return (l.end.x - r.position.x) / minf(ra.size.x, rb.size.x)


## How far apart their outlines are (pixels; < 0: how far they overlap).
func outline_gap(a: Slime, b: Slime) -> float:
	var best := -INF
	for k in 48:
		var way := Vector2.from_angle(TAU * k / 48.0)
		var ma := -INF
		for p in a.body.hull:
			ma = maxf(ma, p.dot(way))
		var mb := INF
		for p in b.body.hull:
			mb = minf(mb, p.dot(way))
		best = maxf(best, mb - ma)
	return best


## Puts both on the floor, `gap` window pixels apart (feet to feet), still.
func set_apart(host: Slime, g: Slime, x: float, gap: float) -> void:
	host.place(Vector2(x, main.desktop.world.end.y))
	g.place(Vector2(x + gap, main.desktop.world.end.y))
	for sl in [host, g]:
		sl.brain.end_activity()
		sl.brain.hop_chain = 0
		calm(sl)
	await frames(40)


func _run() -> void:
	await frames(30)
	menu = main.menu
	var roster: SlimeRoster = main.roster
	var host: Slime = main.slime
	var w: Rect2 = main.desktop.world
	var a := roster.active_id
	var b: String = main.adopt()
	main.switch_to(a)
	await frames(20)
	check(main.friends != null, "the app has its friends")
	check(host.pal == null, "alone: no pal")
	var g: Slime = main.invite(b)
	await frames(4)
	check(g.pal == host and host.pal == g, "a visit: they're pals")
	var hearts := [0]
	for sl: Slime in [host, g]:
		sl.felt_love.connect(func(_at: Vector2, n: int) -> void: hearts[0] += n)

	# They greet each other when they meet (hearts).
	host.speech.hush()
	host.needs.energy = 90.0
	g.needs.energy = 90.0
	var met := false
	for i in 600:
		await frames(1)
		if main.friends._greeted:
			met = true
			break
	check(met, "they meet and say hi")
	check(hearts[0] >= 4, "with hearts (%d)" % hearts[0])
	await frames(60)
	await shot("1_greet.png", true)

	# A gentle bump: pushed apart, no hug. (A gentle hop can fall short:
	# then it tries again from a little closer.)
	var x0 := w.size.x * 0.35
	var hx := 0.0
	var most := -9.0
	var low := 0.0
	for attempt in 4:
		await set_apart(host, g, x0, (1.4 - 0.1 * attempt) * host.body.rect.size.x)
		main.friends._hug_cd = 0.0
		for i in 60:
			if g.body.grounded and g.brain.state == SlimeBrain.State.IDLE and host.brain.state == SlimeBrain.State.IDLE:
				break
			await frames(1)
		hx = host.position.x
		g.launch(Vector2(-260.0, -220.0) * sqrt(g.body.px))
		most = -9.0
		low = hx
		for i in 90:
			await frames(1)
			most = maxf(most, overlap(host, g))
			low = minf(low, host.position.x)
		if most > -0.05:
			break  # They touched.
	print("   gentle: host %.0f -> %.0f, g state %d" % [hx, host.position.x, g.brain.state])
	check(most < 0.3, "a gentle bump: they don't pass through each other (at most %.2f of a width overlap)" % most)
	check(low < hx - 2.0, "the one bumped into gets pushed (%.1f px)" % (hx - low))
	check(not SlimeFriends.hugging(host) and not SlimeFriends.hugging(g), "too gentle for a hug")

	# Dropped right on top of each other: they come apart.
	await set_apart(host, g, x0, 0.0)
	await frames(60)
	check(overlap(host, g) < 0.3, "placed together, they push apart (%.2f)" % overlap(host, g))

	# Dropped on its head: it bounces off and doesn't stay on top.
	await set_apart(host, g, x0, 900.0 * main.desktop.ui_scale)
	g.place(Vector2(host.position.x + 6.0, host.body.rect.position.y - 260.0 * main.desktop.ui_scale))
	calm(g)
	var hit_top := false
	var top_y := host.body.rect.position.y
	for i in 120:
		await frames(1)
		if g.body.rect.end.y < top_y + host.body.rect.size.y * 0.5 and absf(g.position.x - host.position.x) < host.body.rect.size.x * 0.5 and g.body.soft.com_vel.y > 0.0:
			hit_top = true
	calm(g)
	for i in 120:
		await frames(1)
		if g.body.grounded and g.body.air_time <= 0.0 and i > 30:
			break
	check(hit_top, "dropped on its head: it lands on it")
	check(absf(g.position.x - host.position.x) > host.body.rect.size.x * 0.55 and g.body.grounded, "and slides off to the floor (%.0f px apart)" % absf(g.position.x - host.position.x))

	# A hard bump: a squish hug, then they pop apart.
	await set_apart(host, g, x0, 2.4 * host.body.rect.size.x)
	main.friends._hug_cd = 0.0
	hearts[0] = 0
	g.launch(Vector2(-800.0, -320.0) * sqrt(g.body.px))
	var hugged := false
	for i in 60:
		await frames(1)
		if SlimeFriends.hugging(host) and SlimeFriends.hugging(g):
			hugged = true
			break
	check(hugged, "a hard bump: they hug")
	var ha = host.brain.activity
	await frames(60)
	check(SlimeFriends.hugging(host) and SlimeFriends.hugging(g), "still hugging a second later")
	check(overlap(host, g) > -0.1 and overlap(host, g) < 0.35, "pressed together (%.2f)" % overlap(host, g))
	await shot("2_hug.png", true)
	for i in 300:
		await frames(1)
		if not SlimeFriends.hugging(host) and not SlimeFriends.hugging(g):
			break
	check(not SlimeFriends.hugging(host) and not SlimeFriends.hugging(g), "the hug ends")
	check(ha != null and ha.popped and ha.other.popped, "both pop apart")
	check(hearts[0] >= 3, "hearts while they hug (%d)" % hearts[0])
	await frames(50)
	check(overlap(host, g) < 0.0, "and they're apart")
	# Not again straight away.
	await set_apart(host, g, x0, 2.4 * host.body.rect.size.x)
	g.launch(Vector2(-800.0, -320.0) * sqrt(g.body.px))
	var again := false
	for i in 60:
		await frames(1)
		again = again or SlimeFriends.hugging(g)
	check(not again, "not another hug straight away")
	# Picking one up ends the hug for both.
	main.friends._hug_cd = 0.0
	await set_apart(host, g, x0, 2.4 * host.body.rect.size.x)
	g.launch(Vector2(-800.0, -320.0) * sqrt(g.body.px))
	for i in 60:
		await frames(1)
		if SlimeFriends.hugging(host):
			break
	await frames(20)
	host.grab(host.hold_point())
	await frames(3)
	check(not SlimeFriends.hugging(g), "picking one up ends the hug for the other too")
	host.release(Vector2.ZERO)
	await frames(60)

	# They squish against each other, and only where they really touch. A hop
	# into the other's shoulder: nothing happens until their outlines meet
	# (their bounding boxes meet well before that).
	await set_apart(host, g, x0, 1.6 * host.body.rect.size.x)
	main.friends._hug_cd = 9999.0
	var size := 100.0 * host.body.px
	g.launch(Vector2(-260.0, -520.0) * sqrt(g.body.px))
	var air := 0.0  # The widest gap between their outlines when one shoved the other.
	var touched := false
	for i in 60:
		var before := outline_gap(host, g)
		var vx := g.body.soft.com_vel.x
		await frames(1)
		if not g.body.grounded and g.body.soft.com_vel.x - vx > 40.0:
			air = maxf(air, before)
			touched = true
	check(touched and air < 0.12 * size, "a hop into its shoulder: they only push once they touch (%.1f px apart)" % air)
	# A hard bump squashes them both, and they spring back.
	await set_apart(host, g, x0, 2.4 * host.body.rect.size.x)
	g.launch(Vector2(-900.0, -300.0) * sqrt(g.body.px))
	var thin := [9.0, 9.0]
	var deepest := 0.0
	for i in 90:
		await frames(1)
		thin[0] = minf(thin[0], host.body.rect.size.x / size)
		thin[1] = minf(thin[1], g.body.rect.size.x / size)
		deepest = minf(deepest, outline_gap(host, g))
	check(thin[0] < 0.85 and thin[1] < 0.85, "a hard bump squishes both (to %.2f and %.2f of their width)" % thin)
	check(deepest > -0.08 * size, "without going into each other (%.1f px)" % deepest)
	await frames(60)
	check(host.body.rect.size.x > 0.93 * size and g.body.rect.size.x > 0.93 * size and g.position.x > host.position.x, "and they spring back, the same side of each other")
	# Dropped on a much smaller one: squashed, but not flat.
	await set_apart(host, g, x0, 900.0 * main.desktop.ui_scale)
	var full := host.base_px
	host.base_px *= 0.55
	await frames(150)
	var tall := host.body.rect.size.y
	g.place(Vector2(host.position.x + 6.0, host.body.rect.position.y - 260.0 * main.desktop.ui_scale))
	calm(g)
	var flat := tall
	for i in 90:
		await frames(1)
		flat = minf(flat, host.body.rect.size.y)
	check(flat < 0.85 * tall and flat > 0.2 * tall, "a big one landing on a small one squashes it, not flat (%.2f of its height)" % (flat / tall))
	host.base_px = full
	await frames(150)

	# Strolling together.
	await set_apart(host, g, w.size.x * 0.3, 260.0 * main.desktop.ui_scale)
	host.brain.think_t = 1.0
	g.brain.think_t = 1.0
	await frames(2)
	main.friends._greeted = true
	main.friends._apart_t = 0.0
	main.friends._wander_t = 0.01
	var h0 := host.position.x
	var g0 := g.position.x
	for sl in [host, g]:
		sl.brain.think_t = 0.4  # (Free to stroll: idle, not about to do something else.)
	var started := false
	for i in 10:
		await frames(1)
		started = started or host.brain.state != SlimeBrain.State.IDLE or g.brain.state != SlimeBrain.State.IDLE
	for sl in [host, g]:
		sl.brain.think_t = minf(sl.brain.think_t, 0.3)
	await frames(150)
	var dh := host.position.x - h0
	var dg := g.position.x - g0
	check(started and signf(dh) == signf(dg) and absf(dh) > 60.0 and absf(dg) > 60.0, "a stroll: both hop off the same way (%.0f, %.0f px)" % [dh, dg])

	# The visitor joins in with a ball that's out, and they pass it.
	check(game_picks(g, false) == 0 or main.toybox.ball() != null, "no ball out: the visitor gets no toys out")
	await set_apart(host, g, w.size.x * 0.3, 520.0 * main.desktop.ui_scale)
	main.friends._wander_t = 999.0
	host.needs.energy = 95.0
	g.needs.energy = 95.0
	g.brain.think_t = 0.5
	host.play("ball")
	var joined := false
	for i in 600:
		await frames(1)
		if g.brain.activity_name() == "ball":
			joined = true
			break
	check(joined, "its host plays ball: the visitor joins in")
	g.brain.last_activity = ""
	check(game_picks(g, false) > 0 and game_picks(g) == 0, "with a ball out, a visitor may play ball, but nothing else")
	var ball: Ball = main.toybox.ball()
	var crossings := 0
	var side := 0.0
	var both := 0
	for i in 1800:  # Until they have passed it there and back, and once more.
		if crossings >= 3:
			break
		await frames(1)
		if ball == null or not is_instance_valid(ball):
			ball = main.toybox.ball()
			continue
		if host.brain.activity_name() != "ball" or g.brain.activity_name() != "ball":
			continue
		both += 1
		var mid := (host.position.x + g.position.x) * 0.5
		var sd := signf(ball.position.x - mid)
		if side != 0.0 and sd != side and absf(ball.position.x - mid) > 40.0:
			crossings += 1
		if absf(ball.position.x - mid) > 40.0:
			side = sd
		if i == 200:
			await shot("3_ball.png", true)
	check(crossings >= 2, "they pass the ball back and forth (%d passes in %d frames together)" % [crossings, both])

	# Sent home while they're pressed together: no more pal, nothing pressing.
	await set_apart(host, g, w.size.x * 0.4, 0.8 * host.body.rect.size.x)
	g.place(Vector2(host.position.x + 0.8 * host.body.rect.size.x, w.end.y))
	await frames(2)
	check(not host.body.soft.surfaces.is_empty(), "side by side, they press on each other")
	main.send_home(g)
	await frames(4)
	check(host.pal == null, "the visit's over: no pal")
	check(host.body.soft.surfaces.is_empty() and host.body.squeezed == 0.0, "and nothing presses on it any more")
	print("FAILS=%d" % fails)
	_restore()
	quit(1 if fails > 0 else 0)
