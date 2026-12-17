class_name KidGame
extends RefCounted
## A game a slimeling (slimeling.gd) plays with a toy. The toy offers it
## (Toy.kid_game()) and the slimeling runs it, hop by hop, until it's done
## or gives up, so each toy's game lives in the toy's own file and a new toy
## brings its games along without slimeling.gd changing.
##
## A game works with the slimeling's moves: hop_to(), near(), leap_onto(),
## launch(), flip(), wait(), look(), hide_in(), cheer() and `mouth_open`. Sitting
## on a toy is the toy's doing (it sets the slimeling's `carrier`, as the
## seesaw's seat() does), and landings reach the toy first (Toy.landed_on()),
## so a bounce or a note happens whether or not the slimeling is playing
## that toy's game; the game hears of each landing after (landed()).

var toy: Toy
var kid: Slimeling
## Set to end the game (the slimeling ends it on its next frame).
var done := false
## Seconds before it gives up (set by the slimeling when it starts).
var time_left := INF


func _init(t: Toy, k: Slimeling) -> void:
	toy = t
	kid = k


## How much it wants to play this now, against the other toys' games (the
## slimeling just hops about with a weight of Slimeling.JUST_HOP); 0: not now.
func weight() -> float:
	return 1.0


## Whether the game can go on.
func ok() -> bool:
	return not done and is_instance_valid(toy) and not toy.gone and not toy.held and not toy.is_queued_for_deletion()


## Its next move, when it's on the ground and ready to hop (it hops again in
## a moment unless this calls kid.wait()).
func next_move() -> void:
	pass


## Every frame while it plays (after the slimeling has reset `mouth_open`).
func tick(_delta: float) -> void:
	pass


## It came down at `at`, falling at `speed` (window pixels/second), and the
## toys there gave it `bounce` (Toy.landed_on(); ZERO: none). Returns the
## bounce it takes.
func landed(_at: Vector2, _speed: float, bounce: Vector2) -> Vector2:
	return bounce


## The game's over: done, given up, or the slimeling was picked up, flung or
## went home. Let go of anything it was holding on to.
func ended() -> void:
	pass
