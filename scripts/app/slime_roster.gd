class_name SlimeRoster
extends RefCounted
## Every slime you have, and which one is out on the desktop (the active
## one). Each is a record:
##   "id"         a random id, which never changes (its save section)
##   "name"       what it's called ("" until it's named)
##   "pet"        what Slime.snapshot() gave for it: its stats, colour, hat,
##                scarves, treasure, favourite games and skills
##   "last_seen"  when it was last out (Unix seconds; 0 if never)
## Only the active slime lives on screen; the others are just their records,
## paused: they don't get hungry or tired while they're put away. It keeps
## track of which records changed since they were last saved, so only those
## get written (save_store.gd).

const MAX := 100  # The most slimes you can have.

var slimes: Array[Dictionary] = []
var active_id := ""

var _changed := {}  # Ids of records changed since they were saved.


func size() -> int:
	return slimes.size()


func is_full() -> bool:
	return slimes.size() >= MAX


## The record of the slime that's out ({} if there are none).
func active() -> Dictionary:
	return find(active_id)


## The record with `id`, or {}.
func find(id: String) -> Dictionary:
	for s in slimes:
		if s["id"] == id:
			return s
	return {}


## Adds a slime with snapshot `pet` and `name` and returns its record (or
## {} if there's no room). The first one added becomes the active one.
func add(pet: Dictionary, name := "", id := "") -> Dictionary:
	if is_full():
		return {}
	if id == "" or not find(id).is_empty():
		id = new_id()
		while not find(id).is_empty():
			id = new_id()
	var rec := {"id": id, "name": name, "pet": pet.duplicate(true), "last_seen": 0.0}
	slimes.append(rec)
	_changed[id] = true
	if active().is_empty():
		active_id = id
	return rec


## Lets the slime `id` go. You always keep one: returns false for the last
## one (or one that isn't there). If it was the active one, the first of
## the rest takes its place.
func remove(id: String) -> bool:
	if slimes.size() <= 1:
		return false
	for i in slimes.size():
		if slimes[i]["id"] == id:
			slimes.remove_at(i)
			_changed.erase(id)
			if id == active_id:
				active_id = slimes[0]["id"]
			return true
	return false


## Makes `id` the active slime. Returns false if there's no such slime.
func set_active(id: String) -> bool:
	if find(id).is_empty():
		return false
	active_id = id
	return true


## Writes the active slime's current snapshot back into its record.
func keep_active(pet: Dictionary, now := Time.get_unix_time_from_system()) -> void:
	keep(active_id, pet, now)


## Writes slime `id`'s current snapshot back into its record (any slime out
## on the screen, not just the active one).
func keep(id: String, pet: Dictionary, now := Time.get_unix_time_from_system()) -> void:
	var rec := find(id)
	if rec.is_empty():
		return
	rec["pet"] = pet.duplicate(true)
	rec["last_seen"] = now
	_changed[rec["id"]] = true


## Whether the record `id` has changed since it was last saved.
func is_changed(id: String) -> bool:
	return _changed.has(id)


## Says the record `id` has changed (or, `changed` false, has been saved).
func mark(id: String, changed := true) -> void:
	if not changed:
		_changed.erase(id)
	elif not find(id).is_empty():
		_changed[id] = true


## The ids of every slime, in order.
func ids() -> PackedStringArray:
	var out := PackedStringArray()
	for s in slimes:
		out.append(s["id"])
	return out


## A new random id: 12 hex digits.
static func new_id() -> String:
	return "%06x%06x" % [randi() & 0xffffff, randi() & 0xffffff]
