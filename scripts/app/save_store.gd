class_name SaveStore
extends RefCounted
## Saves and loads your slimes (slime_roster.gd) and the settings, in
## user://slime_buddy.cfg:
##   [roster]       which slime is out ("active"), the order they're listed
##                  in ("order": their ids), where along the screen the one
##                  that's out is ("x", 0-1) and when it was saved
##                  ("last_seen")
##   [slime.<id>]   one per slime: its "name", when it was last out
##                  ("last_seen") and its snapshot (PET_KEYS)
##   [settings]     the settings, shared by all of them
## A save from before there could be several slimes has a single [pet]
## section instead: it loads as your first slime.

const PATH := "user://slime_buddy.cfg"
const PET_KEYS: PackedStringArray = ["fullness", "happiness", "energy", "snacks", "color", "hat", "scarf", "scarves", "treasure", "favourites", "skills"]
const SLIME := "slime."  # Prefix of each slime's section.

var path := PATH  # Where it saves (tests point it elsewhere).


## Writes every slime in `roster`, where along the screen the active one is
## (`x`, 0-1) and the settings, plus the time, so the next run knows how
## long it was away. Call roster.keep_active() first, so the slime that's
## out is saved as it is now.
func save(settings: Settings, roster: SlimeRoster, x: float, now := Time.get_unix_time_from_system()) -> void:
	var cfg := ConfigFile.new()
	var order := PackedStringArray()
	for rec in roster.slimes:
		var sec := SLIME + str(rec["id"])
		order.append(rec["id"])
		cfg.set_value(sec, "name", rec["name"])
		cfg.set_value(sec, "last_seen", rec["last_seen"])
		var pet: Dictionary = rec["pet"]
		for key in pet:
			cfg.set_value(sec, key, pet[key])
	cfg.set_value("roster", "active", roster.active_id)
	cfg.set_value("roster", "order", order)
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
	cfg.save(path)


## Loads the settings into `settings` and returns the rest:
## {"roster": SlimeRoster, "x": 0-1, "away": seconds since the last save}.
## The roster always has an active slime. Returns {} if there's no save yet
## (first run), or no slime in it.
func load_into(settings: Settings, now := Time.get_unix_time_from_system()) -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return {}
	settings.set_size(int(cfg.get_value("settings", "size", 1)))
	settings.on_top = bool(cfg.get_value("settings", "on_top", true))
	settings.screen_index = int(cfg.get_value("settings", "screen", -1))
	var origin: Variant = cfg.get_value("settings", "screen_origin") if cfg.has_section_key("settings", "screen_origin") else null
	settings.screen_origin = origin if origin is Vector2i else null
	settings.set_look(int(cfg.get_value("settings", "theme", Settings.Look.SYSTEM)))
	settings.set_quality(int(cfg.get_value("settings", "quality", RenderQuality.DEFAULT)))
	settings.extras_3d = bool(cfg.get_value("settings", "extras_3d", true))
	settings.sound = bool(cfg.get_value("settings", "sound", true))
	var roster := SlimeRoster.new()
	var x := 0.7
	var seen := now
	if cfg.has_section("roster"):
		var order: Variant = cfg.get_value("roster", "order", PackedStringArray())
		if order is PackedStringArray or order is Array:
			for id: Variant in order:
				var sec := SLIME + str(id)
				if cfg.has_section(sec):
					var rec := roster.add(_read_pet(cfg, sec), str(cfg.get_value(sec, "name", "")), str(id))
					if not rec.is_empty():
						rec["last_seen"] = float(cfg.get_value(sec, "last_seen", 0.0))
		roster.set_active(str(cfg.get_value("roster", "active", "")))
		x = float(cfg.get_value("roster", "x", x))
		seen = float(cfg.get_value("roster", "last_seen", now))
	elif cfg.has_section("pet"):
		# A save from when there was just the one slime.
		seen = float(cfg.get_value("pet", "last_seen", now))
		var rec := roster.add(_read_pet(cfg, "pet"))
		rec["last_seen"] = seen
		x = float(cfg.get_value("pet", "x", x))
	if roster.size() == 0:
		return {}
	return {"roster": roster, "x": x, "away": maxf(now - seen, 0.0)}


static func _read_pet(cfg: ConfigFile, sec: String) -> Dictionary:
	var pet := {}
	for key in PET_KEYS:
		if cfg.has_section_key(sec, key):
			pet[key] = cfg.get_value(sec, key)
	return pet
