class_name SlimeFavourites
extends RefCounted
## Which games it likes best: the ones you play with it. Join in with a game
## (pick up or throw its toy, click its treasure, choose it from the Play
## menu) and it grows fonder of it and picks it more often. Play a game on
## its own with you never joining in, and it gets a little bored of it.
## Saved with the pet.

const MOST := 10.0  # Fondness points, at most...
const LEAST := -5.0  # ...and at least.
const JOINED := 1.0  # Points for joining in (once per game per COOLDOWN).
const IGNORED := 0.5  # Points lost when it played and you never joined in.
const COOLDOWN := 20.0  # Seconds: a flurry of throws counts once.
const PER_POINT := 1.12  # How much likelier a game is per point: 3x at most, half at least.

## Game (activity name) -> fondness points.
var fondness := {}

var _last_join := {}  # Game -> when you last joined in (seconds).
var _playing := ""  # The game it's playing now.
var _joined := false  # You've joined in with it.


## How much likelier it is to pick `game` (1 for one it has no feelings about).
func weight(game: String) -> float:
	return pow(PER_POINT, float(fondness.get(game, 0.0)))


## Its favourite game, if it has one it really likes ("" if not).
func favourite() -> String:
	var best := ""
	var most := 2.5
	for game: String in fondness:
		if float(fondness[game]) > most:
			most = fondness[game]
			best = game
	return best


## You joined in with `game`.
func joined(game: String) -> void:
	if game == "":
		return
	var now := _now()
	if game == _playing:
		_joined = true
	if now - float(_last_join.get(game, -INF)) < COOLDOWN:
		return
	_last_join[game] = now
	_add(game, JOINED)


## It started an activity (a game or not).
func began(activity: String) -> void:
	_playing = activity
	_joined = _now() - float(_last_join.get(activity, -INF)) < 2.0  # You just started it.


## It stopped one. `is_game`: one of its games, not just a dance or a stretch.
func ended(activity: String, is_game: bool) -> void:
	if activity != _playing:
		return
	if is_game and not _joined:
		_add(activity, -IGNORED)
	_playing = ""


func to_dict() -> Dictionary:
	return fondness.duplicate()


func from_dict(d: Variant) -> void:
	fondness.clear()
	if d is Dictionary:
		for game in d:
			fondness[str(game)] = clampf(float(d[game]), LEAST, MOST)


func _add(game: String, points: float) -> void:
	fondness[game] = clampf(float(fondness.get(game, 0.0)) + points, LEAST, MOST)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
