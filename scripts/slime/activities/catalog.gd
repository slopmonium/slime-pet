class_name SlimeActivityCatalog
extends RefCounted
## All the activities, and a weighted random pick among them.

## The games it plays with toys, by activity name, as the Play menu lists them.
const GAMES := {
	"ball": "Ball", "fetch": "Fetch", "plane": "Paper plane", "blocks": "Block tower",
	"cloud": "Rain cloud", "kite": "Kite", "dig": "Dig for treasure", "slimelings": "Slimelings",
	"snowball": "Snowball fight", "butterflies": "Butterflies", "magic": "Magic show",
	"balloon": "Balloon", "bird": "Bird friend", "chalk": "Chalk doodles",
	"football": "Soccer", "bowling": "Bowling", "trampoline": "Trampoline", "fishing": "Fishing",
	"leaves": "Leaf pile", "seesaw": "Seesaw", "xylophone": "Xylophone", "knitting": "Knitting", "snowman": "Snowman",
}

var _s: Slime
var _all: Array[SlimeActivity] = []


func _init(slime: Slime) -> void:
	_s = slime
	for script: GDScript in [DanceActivity, StretchActivity, MeltActivity, SpinActivity, BubblesActivity, BoingActivity, PounceActivity, LookActivity, PlayBallActivity, ShakeActivity, SlitherActivity,
			FetchActivity, PlaneActivity, BlocksActivity, CloudActivity, KiteActivity, DigActivity, SlimelingsActivity,
			SnowballActivity, ButterfliesActivity, MagicActivity, BalloonActivity, BirdActivity, ChalkActivity,
			TrampolineActivity, BowlingActivity, FootballActivity, FishingActivity, LeavesActivity,
			SeesawActivity, XylophoneActivity, KnittingActivity, SnowmanActivity]:
		_all.append(script.new(slime))


## The activity called `activity_name`, or null.
func find(activity_name: String) -> SlimeActivity:
	for a in _all:
		if a.name == activity_name:
			return a
	return null


## The activity that plays with toys of `kind`, or null.
func for_toy(kind: String) -> SlimeActivity:
	for a in _all:
		if a.toy == kind:
			return a
	return null


## Whether `activity_name` is one of its games (in the Play menu).
func is_game(activity_name: String) -> bool:
	return GAMES.has(activity_name)


## Picks an activity by weight, never `last` twice in a row. Null if none fits.
func pick(last: String) -> SlimeActivity:
	var w: Array[float] = []
	for a in _all:
		w.append(a.weight())
	var hyper := _s.feelings.hyper > 0.0
	for i in _all.size():
		if hyper and _all[i].hyped:
			w[i] = w[i] * 2.5
		if is_game(_all[i].name):
			w[i] *= _s.favourites.weight(_all[i].name)  # More of the games you play with it.
		if _all[i].name == last:
			w[i] = 0.0
		if _s.host != null and is_game(_all[i].name) and not (_all[i].name == "ball" and _s.toys.ball() != null):
			w[i] = 0.0  # A visitor doesn't get its host's toys out (it plays with a ball that's out).
	var total := 0.0
	for x in w:
		total += x
	var r := randf() * total
	for i in _all.size():
		r -= w[i]
		if r < 0.0 and w[i] > 0.0:
			return _all[i]
	return null
