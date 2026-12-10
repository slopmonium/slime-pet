class_name SlimeSkills
extends RefCounted
## Practice makes perfect: the more it plays a game, the better it gets at
## it. Each game's skill (0-1) grows with the time it has spent playing it,
## quickly at first and then more slowly, and the games use it: steadier
## block towers, better aim with snowballs, longer kite flights, more
## butterflies caught, longer balloon rallies, neater chalk doodles. Its
## stats card shows the game it's best at, in stars. Saved with the pet,
## along with its records (its longest balloon rally).

const SCALE := 900.0  # Seconds of practice that get it about two thirds of the way.
const STARS := 5  # Five stars takes about 45 minutes of one game.

## Game (activity name) -> seconds spent playing it.
var practice := {}
## Record name -> best so far (the longest balloon rally...).
var records := {}


## How good it is at `game`, 0 (never played) to nearly 1.
func skill(game: String) -> float:
	return 1.0 - exp(-float(practice.get(game, 0.0)) / SCALE)


## Its skill at `game` in stars, 0-5.
func stars(game: String) -> int:
	return mini(int(skill(game) * (STARS + 0.25)), STARS)


## The game it's best at, if it has earned a star at one ("" if not).
func best() -> String:
	var top := ""
	var most := 0.0
	for game: String in practice:
		if stars(game) >= 1 and float(practice[game]) > most:
			most = practice[game]
			top = game
	return top


## It played `game` for `seconds` more. Returns true if that earned it a star.
func practise(game: String, seconds: float) -> bool:
	if game == "" or seconds <= 0.0:
		return false
	var was := stars(game)
	practice[game] = float(practice.get(game, 0.0)) + seconds
	return stars(game) > was


## Its best for `what` is now at least `value`. Returns true if that's a
## new record (beating one it had already set).
func record(what: String, value: int) -> bool:
	var was := int(records.get(what, 0))
	if value <= was:
		return false
	records[what] = value
	return was > 0


func to_dict() -> Dictionary:
	return {"practice": practice.duplicate(), "records": records.duplicate()}


func from_dict(d: Variant) -> void:
	practice.clear()
	records.clear()
	if not d is Dictionary:
		return
	var p: Variant = d.get("practice", {})
	if p is Dictionary:
		for game in p:
			practice[str(game)] = maxf(0.0, float(p[game]))
	var r: Variant = d.get("records", {})
	if r is Dictionary:
		for what in r:
			records[str(what)] = maxi(0, int(r[what]))
