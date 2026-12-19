extends SceneTree
## Step 1 of several slimes: the roster, saving and loading it, and old saves.
## godot --path <proj> --script res://tests/roster.gd
var fails := 0
var main: Node
var frame := 0
var backup := PackedByteArray()
var had_save := false


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


## Deletes `store`'s files.
func _wipe(store: SaveStore) -> void:
	for f in DirAccess.get_files_at(store.dir) if DirAccess.dir_exists_absolute(store.dir) else PackedStringArray():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(store.dir.path_join(f)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(store.dir))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(store.path))


func pet(i: int) -> Dictionary:
	return {"fullness": 10.0 * i, "happiness": 50.0 + i, "energy": 33.0, "snacks": i, "color": i % 5,
		"hat": ["", "cowboy", "party"][i % 3], "scarf": "scarf_%d" % i, "scarves": [i, i + 1], "treasure": 3 * i,
		"favourites": {"ball": 1.5 * i, "kite": 2.0}, "skills": {"ball": {"t": 12.5 * i, "best": i}}}


func _initialize() -> void:
	seed(int(OS.get_environment("TEST_SEED")) if OS.has_environment("TEST_SEED") else 1)  # The same run every time.
	# The roster's rules.
	var r := SlimeRoster.new()
	check(r.active().is_empty(), "empty roster has no active slime")
	var a := r.add(pet(1), "Mochi")
	check(r.active_id == a["id"], "first slime added becomes active")
	var b := r.add(pet(2), "Bean")
	check(r.active_id == a["id"], "adding another doesn't change the active one")
	check(r.set_active(b["id"]) and r.active()["name"] == "Bean", "set_active")
	check(not r.set_active("nope") and r.active_id == b["id"], "set_active rejects unknown ids")
	check(r.remove(b["id"]) and r.active_id == a["id"], "removing the active one makes the first active")
	check(not r.remove(a["id"]) and r.size() == 1, "can't remove the last slime")
	for i in 200:
		r.add(pet(i))
	check(SlimeRoster.MAX == 100 and r.size() == 100 and r.is_full() and r.add({}).is_empty(), "at most %d slimes" % SlimeRoster.MAX)
	r = SlimeRoster.new()
	a = r.add(pet(1), "Mochi")
	var dup := SlimeRoster.new()
	var d1 := dup.add({}, "", "abc")
	var d2 := dup.add({}, "", "abc")
	check(d1["id"] == "abc" and d2["id"] != "abc", "duplicate ids are replaced")
	var p := pet(3)
	r.keep_active(p, 1234.0)
	p["treasure"] = 999
	check(r.active()["pet"]["treasure"] == 9 and r.active()["last_seen"] == 1234.0, "keep_active copies the snapshot")

	# Round trip.
	var store := SaveStore.new()
	store.path = "user://_roster_test.cfg"
	store.dir = "user://_roster_test_slimes"
	_wipe(store)
	var settings := Settings.new()
	var rt := SlimeRoster.new()
	for i in 3:
		rt.add(pet(i + 1), ["Mochi", "Bean", "Pudding"][i])
	rt.slimes[2]["last_seen"] = 555.0
	rt.set_active(rt.slimes[1]["id"])
	store.save(settings, rt, 0.42, 1000.0)
	var got := store.load_into(Settings.new(), 1060.0)
	var lr: SlimeRoster = got["roster"]
	check(lr.size() == 3, "round trip keeps 3 slimes")
	var same := true
	for i in 3:
		same = same and lr.slimes[i]["id"] == rt.slimes[i]["id"] and lr.slimes[i]["name"] == rt.slimes[i]["name"]
		for key in rt.slimes[i]["pet"]:
			if lr.slimes[i]["pet"].get(key) != rt.slimes[i]["pet"][key]:
				print("  diff %s: %s vs %s" % [key, lr.slimes[i]["pet"].get(key), rt.slimes[i]["pet"][key]])
				same = false
	check(same, "round trip keeps ids, order, names and every pet value")
	check(lr.active_id == rt.slimes[1]["id"], "round trip keeps the active slime")
	check(lr.slimes[2]["last_seen"] == 555.0, "round trip keeps each slime's last_seen")
	check(is_equal_approx(got["x"], 0.42) and is_equal_approx(got["away"], 60.0), "round trip keeps x and time away (%s, %s)" % [got["x"], got["away"]])
	var raw := ConfigFile.new()
	raw.load(store.path)
	check(not raw.has_section("pet") and raw.has_section("roster") and not raw.has_section("slime." + rt.slimes[0]["id"]), "main file holds only the roster and settings")
	check(DirAccess.get_files_at(store.dir).size() == 3, "one file per slime")
	check(store.written.size() == 4, "first save writes every slime and the main file (%s)" % store.written)
	store.save(settings, rt, 0.42, 1100.0)
	check(store.written == PackedStringArray([store.path]), "nothing changed: only the main file is written (%s)" % store.written)
	rt.keep_active(pet(9), 1200.0)
	store.save(settings, rt, 0.42, 1200.0)
	check(store.written.size() == 2 and store.written[0].ends_with(rt.active_id + ".cfg"), "after a change only the active slime's file is written (%s)" % store.written)
	var gone: String = rt.slimes[2]["id"]
	rt.remove(gone)
	for t in ["x.cfg123.tmp", "x.cfg-AbC123"]:
		FileAccess.open(store.dir.path_join(t), FileAccess.WRITE).store_string("half")
	FileAccess.open(store.path + "-XyZ789", FileAccess.WRITE).store_string("half")
	store.save(settings, rt, 0.42, 1300.0)
	check(not FileAccess.file_exists(store.dir.path_join(gone + ".cfg")), "a slime you let go has its file deleted")
	check(not FileAccess.file_exists(store.dir.path_join("x.cfg123.tmp")) and not FileAccess.file_exists(store.dir.path_join("x.cfg-AbC123")) and not FileAccess.file_exists(store.path + "-XyZ789"), "leftover temporary files are cleaned up")
	got = store.load_into(Settings.new(), 1360.0)
	check(got["roster"].size() == 2 and got["roster"].active()["pet"]["treasure"] == 27, "reloads the latest change")
	check(not got["roster"].is_changed(got["roster"].active_id), "slimes loaded from their own files aren't rewritten")

	# A broken main file: the slimes are found from their own files.
	rt.slimes[0]["last_seen"] = 5000.0
	rt.mark(rt.slimes[0]["id"])
	store.save(settings, rt, 0.42, 5000.0)
	FileAccess.open(store.path, FileAccess.WRITE).store_string("[roster\nthis is not a config file = = =")
	got = store.load_into(Settings.new(), 5100.0)
	check(got.size() > 0 and got["roster"].size() == 2 and got["roster"].active_id == rt.slimes[0]["id"], "broken main file: slimes recovered, latest one out")
	FileAccess.open(store.path, FileAccess.WRITE).close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(store.path))
	got = store.load_into(Settings.new(), 5100.0)
	check(got.size() > 0 and got["roster"].size() == 2, "missing main file: slimes recovered")
	store.save(settings, got["roster"], 0.5, 5200.0)
	# A broken slime file loses just that slime.
	FileAccess.open(store.dir.path_join(rt.slimes[1]["id"] + ".cfg"), FileAccess.WRITE).store_string("garbage = = [")
	got = store.load_into(Settings.new(), 5300.0)
	check(got["roster"].size() == 1 and got["roster"].slimes[0]["id"] == rt.slimes[0]["id"], "broken slime file: the others still load")

	# The browser's copy in localStorage (stash), put back only when newer.
	_wipe(store)
	var fake := FakeStorage.new()
	store.local_storage = fake
	var rs := SlimeRoster.new()
	rs.add(pet(1), "Mochi")
	store.save(settings, rs, 0.5, 7000.0)
	store.stash()
	rs.keep_active(pet(2), 7100.0)
	store.save(settings, rs, 0.5, 7100.0)  # Later, a save that reached storage.
	got = store.load_into(Settings.new(), 7200.0)
	check(got["roster"].active()["pet"]["treasure"] == 6, "an older stash doesn't replace a newer save")
	rs.keep_active(pet(3), 7300.0)
	store.save(settings, rs, 0.5, 7300.0)
	store.stash()
	# The page closed before storage got the files: they're still the 7100 ones.
	var stale := ConfigFile.new()
	stale.load(store.path)
	stale.set_value("roster", "last_seen", 7100.0)
	stale.save(store.path)
	var old_slime := ConfigFile.new()
	var own_path := store.dir.path_join(rs.active_id + ".cfg")
	old_slime.load(own_path)
	old_slime.set_value("slime", "treasure", 6)
	old_slime.save(own_path)
	got = store.load_into(Settings.new(), 7400.0)
	check(got["roster"].active()["pet"]["treasure"] == 9 and is_equal_approx(got["away"], 100.0), "a newer stash is put back before loading (%s, away %s)" % [got["roster"].active()["pet"]["treasure"], got["away"]])
	fake.items[SaveStore.STASH] = "not a dictionary {{{"
	check(store.load_into(Settings.new(), 7500.0)["roster"].size() == 1, "a broken stash is ignored")
	store.local_storage = null

	# The format this branch used at first: every slime in the main file.
	_wipe(store)
	var step1 := ConfigFile.new()
	step1.set_value("roster", "order", PackedStringArray(["aa", "bb"]))
	step1.set_value("roster", "active", "bb")
	step1.set_value("roster", "x", 0.2)
	for id in ["aa", "bb"]:
		step1.set_value("slime." + id, "name", id.to_upper())
		for key in pet(5):
			step1.set_value("slime." + id, key, pet(5)[key])
	step1.save(store.path)
	got = store.load_into(Settings.new())
	check(got["roster"].size() == 2 and got["roster"].active()["name"] == "BB" and got["roster"].is_changed("aa"), "slimes in the main file load, marked to be moved")
	store.save(settings, got["roster"], 0.2)
	raw = ConfigFile.new()
	raw.load(store.path)
	check(FileAccess.file_exists(store.dir.path_join("aa.cfg")) and FileAccess.file_exists(store.dir.path_join("bb.cfg")) and not raw.has_section("slime.aa"), "...and move to their own files")
	_wipe(store)

	# An old save, from when there was one slime.
	var old := ConfigFile.new()
	for key in pet(4):
		old.set_value("pet", key, pet(4)[key])
	old.set_value("pet", "x", 0.3)
	old.set_value("pet", "last_seen", 900.0)
	old.set_value("settings", "size", 2)
	old.set_value("settings", "sound", false)
	old.save(store.path)
	var s2 := Settings.new()
	got = store.load_into(s2, 1000.0)
	lr = got["roster"]
	same = lr.size() == 1 and lr.active()["name"] == ""
	for key in pet(4):
		same = same and lr.active()["pet"].get(key) == pet(4)[key]
	check(same, "old save becomes one unnamed slime with all its values")
	check(is_equal_approx(got["x"], 0.3) and is_equal_approx(got["away"], 100.0), "old save keeps x and time away")
	check(s2.size_choice == 2 and not s2.sound, "old save keeps settings")

	# Damaged saves.
	var bad := ConfigFile.new()
	bad.set_value("roster", "order", PackedStringArray(["gone", "here"]))
	bad.set_value("roster", "active", "gone")
	bad.set_value("slime.here", "name", "Here")
	bad.set_value("slime.here", "color", 1)
	bad.save(store.path)
	got = store.load_into(Settings.new())
	check(got["roster"].size() == 1 and got["roster"].active()["name"] == "Here", "missing slime sections are skipped, active falls back")
	var empty := ConfigFile.new()
	empty.set_value("roster", "order", PackedStringArray())
	empty.set_value("settings", "size", 1)
	empty.save(store.path)
	check(store.load_into(Settings.new()).is_empty(), "a roster with no slimes counts as a first run")
	_wipe(store)

	# The app, starting from an old save.
	var real := ProjectSettings.globalize_path(SaveStore.PATH)
	had_save = FileAccess.file_exists(real)
	if had_save:
		backup = FileAccess.get_file_as_bytes(real)
	_wipe(SaveStore.new())
	old = ConfigFile.new()
	var op := pet(4)
	op["hat"] = "cowboy"
	op["color"] = 2
	for key in op:
		old.set_value("pet", key, op[key])
	old.set_value("pet", "x", 0.5)
	old.set_value("pet", "last_seen", Time.get_unix_time_from_system() - 5.0)
	old.save(SaveStore.PATH)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 30:
		var s: Slime = main.slime
		check(s.color_index == 2 and s.hat.id() == "cowboy" and s.treasure == 12 and s.scarves == [4, 5], "app restores an old save into the slime")
		check(main.roster.size() == 1 and main.roster.active()["name"] != "", "app has one (named) slime in its roster")
		s.treasure = 77
		main._save()
		var cfg := ConfigFile.new()
		cfg.load(SaveStore.PATH)
		var id: String = cfg.get_value("roster", "active", "")
		var own := ConfigFile.new()
		own.load(SaveStore.DIR.path_join(id + ".cfg"))
		check(not cfg.has_section("pet") and own.get_value("slime", "treasure", -1) == 77, "app saves in the new format")
		check(float(own.get_value("slime", "last_seen", 0.0)) > 0.0, "app stamps the active slime's last_seen")
		check(main.SAVE_EVERY == 120.0, "app saves every 2 minutes")
		# Second run from the new-format save.
		var again := SaveStore.new().load_into(Settings.new())
		check(again["roster"].active()["pet"]["treasure"] == 77 and again["roster"].active_id == id, "new-format save loads back")
	if frame == 32:
		var real := ProjectSettings.globalize_path(SaveStore.PATH)
		_wipe(SaveStore.new())
		if had_save:
			var f := FileAccess.open(real, FileAccess.WRITE)
			f.store_buffer(backup)
			f.close()
		else:
			DirAccess.remove_absolute(real)
		print("FAILS=%d" % fails)
		return true
	return false


class FakeStorage:
	var items := {}

	func getItem(key: String) -> Variant:
		return items.get(key)

	func setItem(key: String, value: String) -> void:
		items[key] = value
