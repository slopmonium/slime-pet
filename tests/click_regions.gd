extends SceneTree
## Click-through: the one polygon the window takes the mouse in (and, on
## Windows, draws in). Joining shapes; a leaning slime's corners; and, while
## a slime and its visitor greet, hug, stroll and play ball, every frame:
## each slime's outline and the (stretched) ball lie inside it.
## godot --headless --fixed-fps 60 --path <proj> --script res://tests/click_regions.gd
var fails := 0
var main: Node
var backup := {}
var outside := 0  # Outline points outside the polygon, all frames.
var looked := 0
var worst := ""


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
	_shapes()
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


## Joining shapes into one polygon.
func _shapes() -> void:
	var a := Shapes.ellipse(Vector2(100, 100), 40, 40)
	var b := Shapes.ellipse(Vector2(130, 100), 40, 40)  # Overlaps a.
	var c := Shapes.rect(Rect2(400, 80, 50, 50))  # Apart.
	var d := Shapes.ellipse(Vector2(700, 300), 20, 20)  # Apart.
	var e := Shapes.rect(Rect2(250, 90, 20, 20))  # Between a and c: the bridge to c passes over it.
	var regions: Array[PackedVector2Array] = [a, b, c, d, e]
	check(Passthrough.union(regions).size() == 4, "overlapping shapes join into one island (4 in all)")
	var poly := Passthrough.combine(regions)
	var ins := [Vector2(100, 100), Vector2(130, 100), Vector2(115, 100), Vector2(160, 100), Vector2(425, 105), Vector2(700, 300), Vector2(260, 100), Vector2(260, 95)]
	var outs := [Vector2(300, 100), Vector2(200, 100), Vector2(500, 200), Vector2(10, 10), Vector2(600, 200), Vector2(350, 105), Vector2(225, 100)]
	var ok := true
	for p in ins:
		ok = ok and inside(p, poly)
	for p in outs:
		ok = ok and not inside(p, poly)
	check(ok, "the joined polygon has every shape in it, and nothing between them")
	var one: Array[PackedVector2Array] = [c]
	check(Passthrough.combine(one).size() == 4, "one shape stays as it is")
	var cut := Shapes.chamfer_corners(Rect2(0, 0, 100, 80), PackedFloat32Array([24, 24, 0, 8]))
	check(inside(Vector2(99, 79), cut) and not inside(Vector2(2, 2), cut), "corners cut by their own amounts")


## Whether `p` is in `poly` by the even-odd rule the OSes fill it with (a
## ray to the right crosses its edges an odd number of times).
## Geometry2D.is_point_in_polygon() can miscount when its ray grazes a corner.
static func inside(p: Vector2, poly: PackedVector2Array) -> bool:
	var odd := false
	var n := poly.size()
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		if (a.y > p.y) != (b.y > p.y) and p.x < a.x + (p.y - a.y) * (b.x - a.x) / (b.y - a.y):
			odd = not odd
	return odd


## Every point a slime or the ball draws its outline through: inside?
func _look() -> void:
	var regions: Array[PackedVector2Array] = []
	for source in main.click_through._sources:
		if is_instance_valid(source):
			source.collect_regions(regions)
	var poly := Passthrough.combine(regions)
	if poly.size() < 3:
		return
	for s: Slime in main.slimes:
		var c := s.body.rect.get_center()
		for p in s.body.hull:
			var q := p + (p - c).normalized() * 2.0 * s.body.px  # Its outline.
			looked += 1
			if not inside(q, poly):
				outside += 1
				worst = "%s's outline at %s (%s)" % [s.pet_name, q.round(), s.brain.activity_name()]
	var ball: Ball = main.toybox.ball()
	if ball != null and is_instance_valid(ball) and ball._fade > 0.0:
		var sq := 1.0 - ball._squash
		var xf := Transform2D(ball._squash_dir.angle(), Vector2(sq, 1.0 / sq), 0.0, ball.position)
		for i in 16:
			var q := xf * (Vector2.from_angle(TAU * i / 16.0) * (ball.radius + maxf(1.0, 1.5 * ball.ui)))
			looked += 1
			if not inside(q, poly):
				outside += 1
				worst = "the ball's outline at %s (squash %.2f)" % [q.round(), ball._squash]


func frames(n: int) -> void:
	for i in n:
		await process_frame
		_look()


func calm(sl: Slime) -> void:
	sl.needs.energy = 95.0
	sl.needs.happiness = 85.0
	sl.needs.fullness = 90.0
	sl.brain.think_t = 9999.0
	sl.speech.hush()


func _run() -> void:
	await frames(20)
	var host: Slime = main.slime
	var w: Rect2 = main.desktop.world
	var a: String = main.roster.active_id
	var b: String = main.adopt()
	main.switch_to(a)
	host = main.slime
	host.wear_hat("cowboy")
	host.place(Vector2(w.size.x * 0.32, w.end.y))
	calm(host)
	await frames(30)
	var g: Slime = main.invite(b)
	for i in 400:
		await frames(1)
		if main.friends._greeted:
			break
	await frames(60)
	# A hug: the visitor backs off, then leaps at its host.
	calm(g)
	calm(host)
	var away := signf(g.position.x - host.position.x)
	g.brain.hop(away, 0.7)
	await frames(55)
	g.brain.hop(away, 0.5)
	await frames(55)
	main.friends._hug_cd = 0.0
	g.launch(Vector2(-away * 820.0, -330.0) * sqrt(g.body.px))
	var hugged := false
	for i in 300:
		await frames(1)
		hugged = hugged or SlimeFriends.hugging(host)
		if i > 40 and not SlimeFriends.hugging(host) and not SlimeFriends.hugging(g):
			break
	await frames(50)
	# A stroll, then ball.
	for sl in [host, g]:
		sl.brain.think_t = 0.6
	main.friends._wander_t = 0.01
	await frames(170)
	main.friends._wander_t = 999.0
	host.needs.energy = 95.0
	g.needs.energy = 95.0
	host.play("ball")
	g.brain.think_t = 0.4
	await frames(500)
	print("   %d outline points looked at; hugged: %s" % [looked, hugged])
	check(looked > 10000, "it looked at both slimes and the ball all along")
	check(outside == 0, "everything drawn is inside the click-through polygon (%d points outside%s)" % [outside, "; last: " + worst if worst != "" else ""])
	print("FAILS=%d" % fails)
	_restore()
	quit(1 if fails > 0 else 0)
