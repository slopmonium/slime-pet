class_name SlimeActivityCatalog
extends RefCounted
## All the activities, and a weighted random pick among them.

var _s: Slime
var _all: Array[SlimeActivity] = []


func _init(slime: Slime) -> void:
	_s = slime
	for script: GDScript in [DanceActivity, StretchActivity, MeltActivity, SpinActivity, BubblesActivity, BoingActivity, PounceActivity, LookActivity, PlayBallActivity, ShakeActivity, SlitherActivity]:
		_all.append(script.new(slime))


## The activity called `activity_name`, or null.
func find(activity_name: String) -> SlimeActivity:
	for a in _all:
		if a.name == activity_name:
			return a
	return null


## Picks an activity by weight, never `last` twice in a row. Null if none fits.
func pick(last: String) -> SlimeActivity:
	var w: Array[float] = []
	for a in _all:
		w.append(a.weight())
	var hyper := _s.feelings.hyper > 0.0
	for i in _all.size():
		if hyper and _all[i].hyped:
			w[i] = w[i] * 2.5
		if _all[i].name == last:
			w[i] = 0.0
	var total := 0.0
	for x in w:
		total += x
	var r := randf() * total
	for i in _all.size():
		r -= w[i]
		if r < 0.0 and w[i] > 0.0:
			return _all[i]
	return null
