class_name SaveStore
extends RefCounted
## Saves and loads your slimes (slime_roster.gd) and the settings:
##   user://slime_buddy.cfg     [roster]: which slime is out ("active"), the
##                              order they're listed in ("order": their ids),
##                              where along the screen the one that's out is
##                              ("x", 0-1) and when it was saved
##                              ("last_seen"); [settings], shared by all
##   user://slimes/<id>.cfg     one per slime, [slime]: its "name", when it
##                              was last out ("last_seen") and its snapshot
##                              (PET_KEYS)
##
## Gentle on the disk: the main file is small and is written every save, but
## a slime's own file only when its record has changed (SlimeRoster marks
## it), which, as only the slime that's out changes, is one file. And safe:
## every file is written whole to a temporary file, then put in place of the
## old one (Godot's save-and-swap), so a crash in the middle of a save leaves
## the last good copy. If the main file is lost or broken anyway, the slimes
## are found again from their own files; a broken slime file loses just that
## slime, never the others.
##
## Older saves load too, and are written back in this form at the next save:
## one [pet] section (when there was just the one slime), or [slime.<id>]
## sections in the main file.

const PATH := "user://slime_buddy.cfg"
const DIR := "user://slimes"
const PET_KEYS: PackedStringArray = ["fullness", "happiness", "energy", "snacks", "color", "hat", "scarf", "scarves", "treasure", "favourites", "skills"]

var path := PATH  # Where it saves (tests point these elsewhere).
var dir := DIR
const STASH := "slime_buddy_last_save"  # Its localStorage key, in the browser.

var written: PackedStringArray = []  # The files the last save wrote.
## Where stash() keeps its copy: the browser's localStorage, found when it's
## first needed (tests give their own: anything with getItem and setItem).
var local_storage: Object = null


## Writes every changed slime in `roster`, the roster itself, where along
## the screen the active one is (`x`, 0-1) and the settings, plus the time,
## so the next run knows how long it was away. Call roster.keep_active()
## first, so the slime that's out is saved as it is now.
func save(settings: Settings, roster: SlimeRoster, x: float, now := Time.get_unix_time_from_system()) -> void:
	written.clear()
	OS.set_use_file_access_save_and_swap(true)
	DirAccess.make_dir_recursive_absolute(dir)
	# Each changed slime's file first, then the roster that lists them.
	for rec in roster.slimes:
		var id: String = rec["id"]
		if not roster.is_changed(id):
			continue
		var cfg := ConfigFile.new()
		cfg.set_value("slime", "name", rec["name"])
		cfg.set_value("slime", "last_seen", rec["last_seen"])
		var pet: Dictionary = rec["pet"]
		for key in pet:
			cfg.set_value("slime", key, pet[key])
		var file := _slime_path(id)
		if cfg.save(file) == OK:
			roster.mark(id, false)
			written.append(file)
	var cfg := ConfigFile.new()
	cfg.set_value("roster", "active", roster.active_id)
	cfg.set_value("roster", "order", roster.ids())
	cfg.set_value("roster", "x", x)
	cfg.set_value("roster", "last_seen", now)
	cfg.set_value("settings", "size", settings.size_choice)
	cfg.set_value("settings", "on_top", settings.on_top)
	cfg.set_value("settings", "screen", settings.screen_index)
	if settings.screen_origin != null:
		cfg.set_value("settings", "screen_origin", settings.screen_origin)
	cfg.set_value("settings", "theme", settings.look)
	cfg.set_value("settings", "quality", settings.quality)
	cfg.set_value("settings", "extras_3d", settings.extras_3d)
	cfg.set_value("settings", "sound", settings.sound)
	var saved := cfg.save(path) == OK
	OS.set_use_file_access_save_and_swap(false)
	if saved:
		written.append(path)
		_sweep(roster)


## Loads the settings into `settings` and returns the rest:
## {"roster": SlimeRoster, "x": 0-1, "away": seconds since the last save}.
## The roster always has an active slime. Returns {} if there's no save yet
## (first run), or no slime in it.
func load_into(settings: Settings, now := Time.get_unix_time_from_system()) -> Dictionary:
	unstash()
	var cfg := ConfigFile.new()
	var main_ok := cfg.load(path) == OK
	if main_ok:
		_read_settings(cfg, settings)
	var roster := SlimeRoster.new()
	var x := 0.7
	var seen := now
	if main_ok and cfg.has_section("roster"):
		var order: Variant = cfg.get_value("roster", "order", PackedStringArray())
		if order is PackedStringArray or order is Array:
			for id: Variant in order:
				var rec := _load_slime(roster, str(id))
				if rec.is_empty() and cfg.has_section("slime." + str(id)):
					rec = _add(roster, cfg, "slime." + str(id), str(id), true)  # Kept in the main file, as for a while.
		roster.set_active(str(cfg.get_value("roster", "active", "")))
		x = float(cfg.get_value("roster", "x", x))
		seen = float(cfg.get_value("roster", "last_seen", now))
	elif main_ok and cfg.has_section("pet"):
		# A save from when there was just the one slime.
		seen = float(cfg.get_value("pet", "last_seen", now))
		var rec := roster.add(_read_pet(cfg, "pet"))
		rec["last_seen"] = seen
		x = float(cfg.get_value("pet", "x", x))
	if roster.size() == 0 and not (main_ok and cfg.has_section("roster")):
		# The main file is lost or broken: find the slimes from their own
		# files, the one out most recently first.
		if DirAccess.dir_exists_absolute(dir):
			for file in DirAccess.get_files_at(dir):
				if file.get_extension() == "cfg":
					_load_slime(roster, file.get_basename())
		roster.slimes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["last_seen"] > b["last_seen"])
		if roster.size() > 0:
			roster.active_id = roster.slimes[0]["id"]
			seen = roster.slimes[0]["last_seen"]
			for rec in roster.slimes:
				roster.mark(rec["id"])  # Written back with a new main file.
	if roster.size() == 0:
		return {}
	return {"roster": roster, "x": x, "away": maxf(now - seen, 0.0)}


## In the browser: keeps a copy of the files the last save wrote in
## localStorage, which the browser writes at once, unlike user://, which
## Godot copies into its storage a moment later. For saving on the way out,
## when the page may be gone before that copy is made.
func stash() -> void:
	var storage := _storage()
	if storage == null or written.is_empty():
		return
	var files := {}
	for file in written:
		files[file] = FileAccess.get_file_as_string(file)
	storage.setItem(STASH, var_to_str(files))


## In the browser: puts back the files stash() kept, if they're from a later
## save than the ones in user:// (by the main file's "last_seen").
func unstash() -> void:
	var storage := _storage()
	if storage == null:
		return
	var text: Variant = storage.getItem(STASH)
	if not text is String:
		return
	var files: Variant = str_to_var(text)
	if not files is Dictionary or not files.has(path):
		return
	var kept := ConfigFile.new()
	var here := ConfigFile.new()
	if kept.parse(str(files[path])) != OK:
		return
	if here.load(path) == OK and float(here.get_value("roster", "last_seen", 0.0)) >= float(kept.get_value("roster", "last_seen", 0.0)):
		return
	DirAccess.make_dir_recursive_absolute(dir)
	for file: String in files:
		if file == path or file.get_base_dir() == dir:
			var f := FileAccess.open(file, FileAccess.WRITE)
			if f != null:
				f.store_string(str(files[file]))


func _storage() -> Object:
	if local_storage == null and OS.has_feature("web"):
		local_storage = JavaScriptBridge.get_interface("localStorage")
	return local_storage


func _slime_path(id: String) -> String:
	return dir.path_join(id + ".cfg")


## Adds the slime from its own file to `roster` (unchanged: it's saved as it
## is). Returns its record, or {} if its file is missing or broken.
func _load_slime(roster: SlimeRoster, id: String) -> Dictionary:
	var cfg := ConfigFile.new()
	if id.is_empty() or cfg.load(_slime_path(id)) != OK or not cfg.has_section("slime"):
		return {}
	return _add(roster, cfg, "slime", id, false)


## Adds the slime in section `sec` of `cfg` to `roster` as `id`, marked as
## changed (to be written to its own file) or not.
func _add(roster: SlimeRoster, cfg: ConfigFile, sec: String, id: String, changed: bool) -> Dictionary:
	var rec := roster.add(_read_pet(cfg, sec), str(cfg.get_value(sec, "name", "")), id)
	if rec.is_empty():
		return rec
	rec["last_seen"] = float(cfg.get_value(sec, "last_seen", 0.0))
	roster.mark(rec["id"], changed or rec["id"] != id)
	return rec


## Deletes the files of slimes that aren't in `roster` any more (you let
## them go), and any temporary files a crash left behind.
func _sweep(roster: SlimeRoster) -> void:
	var keep := {}
	for id in roster.ids():
		keep[id + ".cfg"] = true
	for file in DirAccess.get_files_at(dir):
		if not keep.has(file) and (file.get_extension() == "cfg" or _is_temp(file)):
			DirAccess.remove_absolute(dir.path_join(file))
	var main := path.get_file()
	for file in DirAccess.get_files_at(path.get_base_dir()):
		if file.begins_with(main) and file != main and _is_temp(file):
			DirAccess.remove_absolute(path.get_base_dir().path_join(file))


## A temporary file from a save that didn't finish: "x.cfg-AbC123" (Linux,
## macOS, the web) or "x.cfg123.tmp" (Windows).
static func _is_temp(file: String) -> bool:
	return file.get_extension() == "tmp" or file.contains(".cfg-")


static func _read_settings(cfg: ConfigFile, settings: Settings) -> void:
	settings.set_size(int(cfg.get_value("settings", "size", 1)))
	settings.on_top = bool(cfg.get_value("settings", "on_top", true))
	settings.screen_index = int(cfg.get_value("settings", "screen", -1))
	var origin: Variant = cfg.get_value("settings", "screen_origin") if cfg.has_section_key("settings", "screen_origin") else null
	settings.screen_origin = origin if origin is Vector2i else null
	settings.set_look(int(cfg.get_value("settings", "theme", Settings.Look.SYSTEM)))
	settings.set_quality(int(cfg.get_value("settings", "quality", RenderQuality.DEFAULT)))
	settings.extras_3d = bool(cfg.get_value("settings", "extras_3d", true))
	settings.sound = bool(cfg.get_value("settings", "sound", true))


static func _read_pet(cfg: ConfigFile, sec: String) -> Dictionary:
	var pet := {}
	for key in PET_KEYS:
		if cfg.has_section_key(sec, key):
			pet[key] = cfg.get_value(sec, key)
	return pet
