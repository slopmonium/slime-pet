class_name SlimeNeeds
extends RefCounted
## The slime's needs: how full, happy and rested it is (0-100 each), and how
## many snacks it has eaten (which makes it grow). They drain over time and
## are saved between runs.

# Drain per second. Full -> empty: hunger 3 h, happiness 6 h, energy 40 min awake.
const FULL_DECAY := 100.0 / (3.0 * 3600.0)
const HAPPY_DECAY := 100.0 / (6.0 * 3600.0)
const ENERGY_DECAY := 100.0 / (40.0 * 60.0)
const ENERGY_REGEN := 0.45  # Per second while asleep (empty -> full in ~4 min).
const TOO_FULL := 97.0  # Above this it only has room for treats (candy, berries).

var fullness := 55.0
var happiness := 75.0
var energy := 100.0
var snacks := 0


## Time passing. Being hungry makes it sad faster; a sugar rush (`hyper`)
## makes it tire more slowly.
func drain(delta: float, awake: bool, hyper: bool) -> void:
	fullness = maxf(0.0, fullness - delta * FULL_DECAY)
	happiness = maxf(0.0, happiness - delta * HAPPY_DECAY * (2.5 if fullness < 20.0 else 1.0))
	if awake:
		energy = maxf(0.0, energy - delta * ENERGY_DECAY * (0.5 if hyper else 1.0))


## Sleeping.
func rest(delta: float) -> void:
	energy = minf(100.0, energy + delta * ENERGY_REGEN)


func tire(amount: float) -> void:
	energy = maxf(0.0, energy - amount)


func cheer(amount: float) -> void:
	happiness = minf(100.0, happiness + amount)


func eat(kind: int) -> void:
	var e: Dictionary = Food.EFFECTS[kind]
	fullness = minf(100.0, fullness + e["full"])
	happiness = minf(100.0, happiness + e["happy"])
	energy = minf(100.0, energy + e["energy"])
	snacks += 1


## There's always room for dessert: treats get eaten even when it's full.
func has_room_for(kind: int) -> bool:
	return fullness < TOO_FULL or kind in [Food.Kind.CANDY, Food.Kind.BERRY, Food.Kind.SUGAR_CUBE, Food.Kind.KITTY_FRUIT]


## How big it has grown: up to 1.5x after 40 snacks.
func growth() -> float:
	return 1.0 + minf(snacks, 40) * 0.0125


## Catches up after the app was closed for `seconds`. It never starves while
## you're away: hunger and happiness stop dropping at a floor.
func catch_up(seconds: float) -> void:
	seconds = minf(seconds, 14.0 * 86400.0)
	fullness = maxf(fullness - seconds * FULL_DECAY, minf(fullness, 20.0))
	happiness = maxf(happiness - seconds * HAPPY_DECAY, minf(happiness, 40.0))
	energy = 100.0  # It napped while you were gone.


func to_dict() -> Dictionary:
	return {"fullness": fullness, "happiness": happiness, "energy": energy, "snacks": snacks}


func from_dict(d: Dictionary) -> void:
	fullness = clampf(float(d.get("fullness", fullness)), 0.0, 100.0)
	happiness = clampf(float(d.get("happiness", happiness)), 0.0, 100.0)
	energy = clampf(float(d.get("energy", energy)), 0.0, 100.0)
	snacks = maxi(0, int(d.get("snacks", 0)))
