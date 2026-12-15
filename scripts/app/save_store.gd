class_name SaveStore
extends RefCounted
## Saves and loads the pet and the settings, in user://slime_buddy.cfg.

const PATH := "user://slime_buddy.cfg"
const PET_KEYS: PackedStringArray = ["fullness", "happiness", "energy", "snacks", "color", "hat", "scarf", "scarves", "treasure", "favourites", "skills"]


## Writes `pet` (Slime.snapshot()), where along the screen it is (`x`, 0-1)
## and the settings, plus the time, so the next run knows how long it was away.
func save(settings: Settings, pet: Dictionary, x: float) -> void:
	var cfg := ConfigFile.new()
	for key in pet:
		cfg.set_value("pet", key, pet[key])
	cfg.set_value("pet", "x", x)
	cfg.set_value("pet", "last_seen", Time.get_unix_time_from_system())
	cfg.set_value("settings", "size", settings.size_choice)
	cfg.set_value("settings", "on_top", settings.on_top)
	cfg.set_value("settings", "screen", settings.screen_index)
	if settings.screen_origin != null:
		cfg.set_value("settings", "screen_origin", settings.screen_origin)
	cfg.set_value("settings", "theme", settings.look)
	cfg.set_value("settings", "quality", settings.quality)
	cfg.set_value("settings", "extras_3d", settings.extras_3d)
	cfg.set_value("settings", "sound", settings.sound)
	cfg.save(PATH)


## Loads the settings into `settings` and returns the rest:
## {"pet": Dictionary for Slime.restore(), "x": 0-1, "away": seconds since
## the last save}. Returns {} if there's no save yet (first run).
func load_into(settings: Settings) -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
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
	var pet := {}
	for key in PET_KEYS:
		if cfg.has_section_key("pet", key):
			pet[key] = cfg.get_value("pet", key)
	var now := Time.get_unix_time_from_system()
	return {
		"pet": pet,
		"x": float(cfg.get_value("pet", "x", 0.7)),
		"away": now - float(cfg.get_value("pet", "last_seen", now)),
	}
