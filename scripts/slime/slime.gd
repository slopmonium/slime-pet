class_name Slime
extends Node2D
## The slime. This is the one object the rest of the app talks to: a facade
## over the parts it's made of, each with one job:
##
##   body.gd          its jelly body: physics, shape, where it is on screen
##   brain.gd         what it's doing: a state machine (states/) that picks
##                    activities (activities/) when it's bored
##   needs.gd         hunger, happiness, energy, snacks eaten
##   feelings.gd      short-lived feelings (happy, surprised, dizzy...), blinking
##   attention.gd     how lively it is; it calms down when left alone
##   appetite.gd      finding and eating snacks
##   gaze.gd          where its eyes look
##   belly.gd         snacks being digested
##   speech.gd        what it's saying or thinking
##   mood.gd          its mood (stats card) and facial expression
##   form.gd          its shape: itself, or a cube for a while (sugar cube)
##   slime_hat.gd     the hat it's wearing, if any (hats/), its scarf, and
##                    cat ears after a kitty fruit
##   slime_view.gd, skin_painter.gd, overlay.gd   drawing it
##
## The parts reach each other only through this object (it's also their
## mediator), and it runs them in a fixed order every frame (_process).
##
## It doesn't draw particles itself: it reports what happens to it through
## the signals below, and app/slime_effects.gd turns those into particles.
##
## `position` is the middle of the bottom of its body (its "feet") in window
## pixels; it follows the body every frame.

signal felt_love(at: Vector2, amount: int)  # Hearts.
signal recolored  # Changed colour.
signal landed(at: Vector2, impact: float)
signal splatted(at: Vector2, speed: float)  # Hit a wall.
signal snored(at: Vector2)
signal ate(kind: int)
signal hummed(at: Vector2)
signal blew_bubble(at: Vector2, radius: float)
signal twirled(at: Vector2)
signal shook(at: Vector2, half_width: float)  # Shook itself off: droplets fly.
signal transformed(at: Vector2, radius: float)  # Turned into a cube, or back: poof!
signal hat_changed(at: Vector2, radius: float)  # Put on a hat, or took it off.
signal dug(at: Vector2)  # Dirt flies as it digs for treasure.
signal got_better(at: Vector2)  # Earned a star at one of its games.

const COLOR_NAMES: PackedStringArray = ["Mint", "Sky", "Bubblegum", "Grape", "Lemon", "Tangerine", "Rainbow"]
const COLORS := [
	Color(0.37, 0.84, 0.63), Color(0.41, 0.74, 1.0), Color(1.0, 0.55, 0.77), Color(0.66, 0.55, 1.0),
	Color(1.0, 0.83, 0.36), Color(1.0, 0.63, 0.36), Color(1.0, 1.0, 1.0),
]
const RAINBOW := 6

# --- Set by the app ---
var world := Rect2(0, 0, 1280, 720):  # Play area, in window pixels.
	set(v):
		world = v
		if body:
			body.world = v
## Where it can be carried beyond the play area (the other monitors), in
## window pixels; empty if there's only one.
var reach := Rect2():
	set(v):
		reach = v
		if body:
			body.reach = v
var base_px := 1.0  # Size before growing: screen scale * chosen size.
var ui := 1.0  # Screen scale, for text and bubbles.
var palette := UiPalette.light()  # Colours of its bubbles and stats card.
var quality := RenderQuality.preset(RenderQuality.DEFAULT):  # How finely it's drawn.
	set(v):
		quality = v
		if view:
			view.quality = v
var pantry: Pantry  # Where the snacks are.
var toys: Toybox  # Its toys.
var cursor := Vector2(-99999, -99999)
var hovered := false
## Its jelly arm, while it holds something (the chalk): returns [points
## (window pixels, from inside its body out to its hand), radii], or [].
var arm := Callable()
var show_bubbles := true  # Its speech and thought bubbles: off while its menu is open.
## In its menu, what you're pointing at ("snack", "game", "nap", "pet",
## "color", "hat"; "" for nothing) and where: it looks, and reacts.
var menu_mood := &""
var menu_focus := Vector2.INF
const NO_TIME := 0.45  # How long a shake of the head ("no") takes: once each way.
const NO_TURN := 0.3  # How far it turns its head then (radians).
var _no_t := 0.0  # Time left on one.

var color_index := 0
var treasure := 0  # Worth of the treasure you've collected (coins 1, gems 5).
var time := 0.0  # Seconds since it started; drives breathing and animations.

# --- Parts ---
var body := SlimeBody.new()
var needs := SlimeNeeds.new()
var feelings := SlimeFeelings.new()
var favourites := SlimeFavourites.new()  # The games you play with it most.
var skills := SlimeSkills.new()  # How good it's got at each game (practice makes perfect).
var speech := SlimeSpeech.new()
var attention := SlimeAttention.new()
var belly := SlimeBelly.new()
var form := SlimeForm.new()
var brain: SlimeBrain
var gaze: SlimeGaze
var appetite: SlimeAppetite
var view: SlimeView
## What it's called (slime_names.gd). The roster keeps it with its save.
var pet_name := ""
## The slime it's visiting, or null at home. A visitor sticks near its host
## and doesn't get toys out (they're its host's).
var host: Slime = null
## The slime it's out with on a visit (its visitor, or its host), or null.
## They play together (friends.gd).
var pal: Slime = null
var hat: SlimeHat
## The scarf it's wearing (with any hat), if any, and every scarf it has
## knitted (Scarf patterns, oldest first).
var scarf: SlimeHat
var scarves: Array[int] = []
## Its cat ears and tuft of fur, while it's a cat (a kitty fruit: CatEars).
var ears: SlimeHat
var _painter: SlimeSkinPainter
var _overlay: SlimeOverlay

var _greet := false


func _init() -> void:
	brain = SlimeBrain.new(self)
	gaze = SlimeGaze.new(self)
	appetite = SlimeAppetite.new(self)
	_painter = SlimeSkinPainter.new(self)
	_overlay = SlimeOverlay.new(self)
	hat = SlimeHat.new(self)
	scarf = SlimeHat.new(self, &"scarf")
	ears = SlimeHat.new(self, &"ears")
	body.landed.connect(brain.on_land)
	body.hit_wall.connect(_on_hit_wall)
	feelings.swallowed.connect(_on_swallowed)
	form.changed.connect(_on_form_changed)
	form.cat_changed.connect(_on_cat_changed)


func _ready() -> void:
	add_child(_overlay)
	view = SlimeView.new()
	view.quality = quality
	add_child(view)
	body.setup()
	view.setup(body.soft)
	view.belly_canvas.draw.connect(func() -> void: _painter.draw_belly(view.belly_canvas, view.skin_scale))
	view.face_canvas.draw.connect(func() -> void: _painter.draw_face(view.face_canvas, view.skin_scale))
	body.update_bounds()
	_read_body()


# ---------------------------------------------------------------- Commands


## Puts it at `at` (its feet), dropping it if that's in the air.
func place(at: Vector2) -> void:
	at = body.place(at, base_px * growth())
	brain.placed(at.y < world.end.y - 1.0)
	_read_body()
	if _greet:
		_greet = false
		feelings.happy = 2.0
		brain.start_hop(Vector2(0.0, -560.0 * sqrt(body.px)))


## Moves it back on screen (after the play area changed). Not while it's
## held: the hand decides where it is then.
func keep_inside() -> void:
	if brain.state != SlimeBrain.State.HELD and body.keep_inside():
		_read_body()


## The window moved by `-offset`: keeps it at the same spot on the desktop,
## moving as it was.
func shift(offset: Vector2) -> void:
	body.shift(offset)
	hat.shift(offset)
	scarf.shift(offset)
	ears.shift(offset)
	cursor += offset
	_read_body()


## Puts on the hat `id` (HatCatalog), or takes its hat off (""), with a
## happy wiggle and a word about it.
func wear_hat(id: String) -> void:
	if id == hat.id():
		return
	hat.wear(id)
	body.soft.wobble(4.0)
	body.soft.squeeze(3.0)
	feelings.happy = maxf(feelings.happy, 1.2)
	if hat.design != null and not is_asleep():
		say(hat.design.cheer, 2.5)
	hat_changed.emit(Vector2(head().x, minf(head().y, hat.top_y()) + 10.0 * body.px), 44.0 * body.px)


## Puts on the scarf `id` (one it has knitted: "scarf_<pattern>"), or takes
## its scarf off ("").
func wear_scarf(id: String) -> void:
	if id == scarf.id():
		return
	var pattern := _scarf_pattern(id)
	scarf.wear_design(Scarf.new(pattern) if pattern >= 0 else null)
	body.soft.wobble(3.0)
	feelings.happy = maxf(feelings.happy, 1.1)
	if scarf.design != null and not is_asleep():
		say(scarf.design.cheer, 2.0)
	hat_changed.emit(body.rect.get_center(), 50.0 * body.px)


## It finished knitting a scarf of `pattern`: it keeps it, and puts it on.
func knitted(pattern: int) -> void:
	if pattern not in scarves:
		scarves.append(pattern)
	wear_scarf("scarf_%d" % pattern)


## The pattern of a scarf it has (from its id), or -1.
func _scarf_pattern(id: String) -> int:
	if not id.begins_with("scarf_"):
		return -1
	var pattern := int(id.trim_prefix("scarf_"))
	return pattern if pattern in scarves else -1


func set_color(i: int) -> void:
	color_index = clampi(i, 0, COLORS.size() - 1)
	body.soft.wobble(5.0)
	feelings.happy = maxf(feelings.happy, 0.8)
	recolored.emit()


## The mouse button went down on it: it dents under your finger.
func press(at: Vector2) -> void:
	feelings.press = 0.12
	body.press(at)


## Its ball bounced off it at `at`, going `speed` pixels/second.
func bonked(at: Vector2, speed: float) -> void:
	body.bump(at, speed)
	if brain.state == SlimeBrain.State.SLEEP:
		if speed > 900.0:
			brain.wake(true)
	elif brain.activity_name() != "ball" and speed > 500.0:
		feelings.surprise = maxf(feelings.surprise, 0.4)


## A toy ran into it (the trampoline, as you carry it about): it's pushed
## `by` (screen pixels) out of the way, carried along at the toy's speed
## `vel` (pixels/second) and dented in where it was hit (`at`). The floor
## stops it being pushed down.
func shoved(by: Vector2, vel: Vector2, at: Vector2) -> void:
	if brain.state == SlimeBrain.State.HELD:
		return
	by.y = minf(by.y, maxf(body.bounds().end.y - body.rect.end.y, 0.0))
	if by.length_squared() < 1.0e-4:
		body.bump(at, vel.length() * 0.3)
		return
	var n := by.normalized()
	body.shift(by)
	var v := Vector2(body.soft.com_vel.x, -body.soft.com_vel.y)
	var rel := (vel - v).dot(n)
	if rel > 0.0:
		var dv := Vector3(n.x, -n.y, 0.0) * rel
		body.soft.add_velocity(dv)
		body.soft.com_vel += dv  # (So a boing this frame launches from the new speed.)
		body.bump(at, rel)
	_read_body()
	if brain.state == SlimeBrain.State.SLEEP:
		if rel > 700.0:
			brain.wake(true)
	elif rel > 450.0:
		feelings.surprise = maxf(feelings.surprise, 0.5)


## Another slime ran into it (friends.gd): it's pushed `by` (screen pixels)
## out of the way, its speed changes by `dv` (pixels/second), and it dents in
## where they met (`at`), as hard as they met (`speed`).
func nudged(by: Vector2, dv: Vector2, at: Vector2, speed: float) -> void:
	if brain.state == SlimeBrain.State.HELD:
		return
	by.y = minf(by.y, maxf(body.bounds().end.y - body.rect.end.y, 0.0))
	if by != Vector2.ZERO:
		body.shift(by)
	if dv != Vector2.ZERO:
		var v := Vector3(dv.x, -dv.y, 0.0)
		body.soft.add_velocity(v)
		body.soft.com_vel += v
	if speed > 120.0 * sqrt(body.px):
		body.bump(at, speed)
	_read_body()
	if brain.state == SlimeBrain.State.SLEEP:
		if speed > 700.0:
			brain.wake(true)
	elif speed > 650.0 and not brain.activity is HugActivity:
		feelings.surprise = maxf(feelings.surprise, 0.4)


## You picked up or threw one of its toys: it wants to play.
func offer_toy(toy: Toy) -> void:
	brain.offer_toy(toy.kind)


## You joined in with one of its toys (picked it up, threw it, clicked it):
## it grows fonder of that game.
func played_with(toy: Toy) -> void:
	favourites.joined(toy.game if toy.game != "" else brain.game_for_toy(toy.kind))


## You picked `activity_name` from the Play menu.
func play(activity_name: String) -> void:
	brain.play(activity_name)
	favourites.joined(activity_name)


## You collected treasure it dug up, worth `value`.
func found_treasure(value: int) -> void:
	treasure += value
	feelings.happy = maxf(feelings.happy, 0.8)


## Rain from a cloud is falling on it at `at`: a little shower.
func rained_on(at: Vector2) -> void:
	feelings.wet = 1.2
	needs.cheer(0.04)
	if randf() < 0.3:
		body.bump(at, 300.0)
	if brain.state == SlimeBrain.State.IDLE:
		brain.offer_toy("cloud")  # Ooh, a shower.


## One of its slimelings hopped back in at `at`.
func absorb(at: Vector2) -> void:
	body.bump(at, 700.0)
	body.soft.wobble(3.0)
	body.soft.squeeze(2.0)
	feelings.happy = maxf(feelings.happy, 1.0)
	felt_love.emit(head(), 1)


## A slimeling that slammed into it popped back out of its `side` (-1 left)
## at `at`.
func let_out(at: Vector2, side: float) -> void:
	body.bump(at, 300.0)
	body.soft.squeeze(-2.5)
	body.soft.wobble(side * 4.0)
	feelings.happy = maxf(feelings.happy, 1.0)


## Its snowball got you (at `at`, your cursor): it laughs.
func hit_you(_at: Vector2) -> void:
	feelings.happy = maxf(feelings.happy, 1.5)
	needs.cheer(1.0)
	body.soft.squeeze(3.0)
	if speech.say_time <= 0.0 and speech.thought_time <= 0.0:
		say(["Hehe!", "Got you!", "Bullseye!"].pick_random(), 1.2)


## Your snowball hit it at `at`, `speed` pixels/second: splat! It squeals,
## then laughs, and throws one back (or starts a snowball fight).
func snowed(at: Vector2, speed: float) -> void:
	body.bump(at, minf(speed, 900.0))
	body.soft.wobble(signf(body.feet.x - at.x) * 4.0)
	feelings.surprise = maxf(feelings.surprise, 0.45)
	feelings.happy = maxf(feelings.happy, 1.4)
	needs.cheer(2.0)
	if brain.state == SlimeBrain.State.SLEEP:
		brain.wake(true)
	elif brain.activity:
		brain.activity.on_hit()
	else:
		brain.offer_toy("snowball")  # Oh, it's on!


## It landed on its trampoline, falling at `impact` (pixels/second at size
## 1): boing! Back up it goes, as high as the trampoline game says, or (if
## you threw it on) nearly as high as it fell, and then it wants to play.
func boinged(impact: float) -> void:
	if brain.state == SlimeBrain.State.HELD or brain.state == SlimeBrain.State.SLEEP:
		return
	var k := sqrt(body.px)
	var game := brain.activity as TrampolineActivity
	var v := Vector2.ZERO
	if game != null:
		v = game.on_boing(impact)
	elif brain.activity == null:
		var up := minf(impact * 0.8, 1600.0)
		if up > 380.0:
			v = Vector2(0.0, -up * k)
			brain.toy_offered = "trampoline"
	if v == Vector2.ZERO:
		return
	body.launch(Vector2(v.x - body.soft.com_vel.x, v.y))
	brain.boinged = true
	if game == null:
		brain.change(SlimeBrain.State.AIR)
		feelings.happy = maxf(feelings.happy, 1.2)


## You clicked its magic hat: it does another trick.
func encore() -> void:
	brain.offer_toy("magic")


## You gave it a present (flowers): it's delighted.
func got_gift(_at: Vector2) -> void:
	needs.cheer(6.0)
	feelings.happy = 2.0
	body.soft.squeeze(4.0)
	body.soft.wobble(3.0)
	felt_love.emit(head(), 3)


## Its block tower fell down: oh no! It goes to see.
## Its snowman is melting (`gone`: it's melted): it comes to watch, sadly.
func snowman_melting(gone: bool) -> void:
	if brain.state == SlimeBrain.State.SLEEP:
		return
	if gone:
		if brain.activity_name() != "snowman":
			say("*sniff*", 1.4)
		return
	brain.offer_toy("snowman")


func tower_fell(_at: Vector2) -> void:
	if brain.state == SlimeBrain.State.SLEEP:
		return
	feelings.surprise = maxf(feelings.surprise, 0.6)
	brain.offer_toy("blocks")


## Its balloon was batted up again: it counts out loud. (You clicked it, if
## it wasn't playing: it joins in.)
func counted(n: int) -> void:
	if brain.activity == null:
		brain.offer_toy("balloon")
	var counting := speech.say_time <= 0.0 or speech.text.trim_suffix("!").is_valid_int()
	if n >= 2 and counting and speech.thought_time <= 0.0:
		say("%d!" % n, 0.9)  # (It doesn't talk over anything else it's saying.)


## Its balloon touched the floor after `n` bats: the rally's over.
func rally_over(n: int) -> void:
	if skills.record("balloon", n):
		say("%d! A new record!" % n, 2.2)
		needs.cheer(5.0)
		feelings.happy = 2.0
		felt_love.emit(head(), 3)
	elif n >= 10:
		say("Wow, %d!" % n, 1.8)
		needs.cheer(3.0)
		feelings.happy = 1.6
		felt_love.emit(head(), 2)
	elif n >= 3:
		say("%d!" % n, 1.2)
		needs.cheer(1.0)
	else:
		say("Oops!", 1.0)
		feelings.surprise = maxf(feelings.surprise, 0.3)


## It earned a star at `game` by playing it a lot: it's chuffed.
func improved(_game: String) -> void:
	feelings.happy = maxf(feelings.happy, 1.2)
	needs.cheer(2.0)
	got_better.emit(top())
	if speech.say_time <= 0.0:
		say(["Getting good at this!", "Practice makes perfect!", "I'm getting better!"].pick_random(), 2.0)


## A little jiggle, to show a touch and hold worked.
func jiggle() -> void:
	body.soft.wobble(4.0)


## "Clean up" from the menu: it stops whatever it's doing (its toys are
## put away by the app).
func stop_playing() -> void:
	brain.play_queued = ""
	brain.end_activity()


## Shakes its head: "no" (you went back in its menu).
func shake_head() -> void:
	if not is_asleep():
		_no_t = NO_TIME
		interacted()


func is_shaking_head() -> bool:
	return _no_t > 0.0


## You're pointing at `what` in its menu, at `at` (SlimeMenu.hover_changed):
## it looks at it, licks its lips at a snack, yawns at Nap, perks up at a
## game.
func menu_hover(what: StringName, at: Vector2) -> void:
	var was := menu_mood
	menu_mood = what
	menu_focus = at
	if what == was or is_asleep():
		return
	match what:
		&"nap":
			if feelings.yawn <= 0.0:
				feelings.yawn = 1.3
		&"game":
			body.soft.wobble(2.5)


## Clicked.
func poke() -> void:
	if brain.state == SlimeBrain.State.SLEEP:
		brain.wake(true)
		return
	if brain.state == SlimeBrain.State.HELD:
		return
	needs.cheer(1.0)
	feelings.happy = maxf(feelings.happy, 0.8)
	body.soft.squeeze(4.0)
	felt_love.emit(head(), 1)
	brain.poked()


## You gave it the name `new_name`: it's delighted.
func rename(new_name: String) -> void:
	pet_name = new_name
	if brain.state == SlimeBrain.State.SLEEP:
		return
	feelings.happy = 1.6
	body.soft.squeeze(3.0)
	body.soft.wobble(3.0)
	say(["I'm %s!", "%s! I love it!", "Call me %s!"].pick_random() % new_name, 2.5)
	felt_love.emit(head(), 2)


## Rubbed.
func pet() -> void:
	if brain.state == SlimeBrain.State.HELD:
		return
	needs.cheer(4.0)
	feelings.happy = 1.6
	body.soft.squeeze(3.0)
	brain.delay_next(1.5)
	speech.forget("love")
	if form.is_cat() and brain.state != SlimeBrain.State.SLEEP and randf() < 0.5:
		say(["Purrr...", "Mrrrp!", "Prrr..."].pick_random(), 1.6)
	felt_love.emit(head(), 1 if brain.state == SlimeBrain.State.SLEEP else 2)


## The cursor is moving over it: the jelly ripples along with it.
func stroke(at: Vector2, mouse_vel: Vector2) -> void:
	body.stroke(at, mouse_vel)


## A snack appeared.
func notice(f: Food) -> void:
	brain.notice(f)


func toggle_sleep() -> void:
	brain.toggle_sleep()


func go_to_sleep() -> void:
	brain.go_to_sleep()


func grab(at: Vector2) -> void:
	brain.grabbed()
	body.grab(at)


func drag_to(mouse: Vector2, _mouse_vel: Vector2, _delta: float) -> void:
	body.drag_to(mouse)


func release(mouse_vel: Vector2) -> void:
	var v := mouse_vel.limit_length(2600.0)
	body.release(v)
	brain.thrown()
	if v.length() > 900.0:
		feelings.happy = 1.2  # Wheee!


## Jumps with velocity `v` (screen pixels/second, y down). Tiring.
func launch(v: Vector2) -> void:
	body.launch(v)
	needs.tire(0.25)


func say(text: String, duration: float) -> void:
	speech.say(text, duration)


func think(kind: String, duration: float) -> void:
	speech.think(kind, duration)


## The user did something with it (or its snacks, or its menu).
func interacted() -> void:
	attention.interacted()


## Catches its needs up after the app was closed for `seconds`.
func time_away(seconds: float) -> void:
	if seconds < 60.0:
		return
	needs.catch_up(seconds)
	if seconds > 3.0 * 3600.0:
		_greet = true
		say("You're back!", 4.0)


# ---------------------------------------------------------------- Queries


func growth() -> float:
	return needs.growth()


## How many of its slimelings are out (not back inside it for a while).
func _kids_out() -> int:
	var n := 0
	for k in toys.all("slimeling"):
		if not (k as Slimeling).in_big_slime():
			n += 1
	return n


func body_color() -> Color:
	if color_index == RAINBOW:
		return Color.from_hsv(fmod(time * 0.04, 1.0), 0.5, 1.0)
	return COLORS[color_index]


func hit(p: Vector2) -> bool:
	return body.hit(p) or hat.hit(p) or scarf.hit(p) or ears.hit(p)


func head() -> Vector2:
	return body.head()


## Top middle of the slime, hat and all.
func top() -> Vector2:
	var h := body.head()
	return Vector2(h.x, minf(h.y, minf(hat.top_y(), ears.top_y())))


## Where it holds things up on its head (a butterfly, the paper plane, a
## snowball, a block, a bird): on its hat, at the spot that suits the hat
## (a flat top, a pom-pom, a brim: HatDesign.hold), or on top of its head.
func hold_point() -> Vector2:
	var p := hat.hold_point()
	return p if p != Vector2.INF else body.head()


func mouth() -> Vector2:
	return body.mouth()


## Whether it's up to anything that needs smooth motion: in the air, held,
## busy with something. Sitting or sleeping isn't.
func is_lively() -> bool:
	return not body.grounded or not (brain.state == SlimeBrain.State.IDLE or brain.state == SlimeBrain.State.SLEEP)


func is_asleep() -> bool:
	return brain.state == SlimeBrain.State.SLEEP


func mood() -> String:
	return SlimeMood.describe(self)


func expression() -> String:
	return SlimeMood.expression(self)


## Turns into another of your slimes (`d`, its snapshot, called `new_name`)
## where this one stands: everything for the moment (its shape, what's in its
## belly, what it's saying, feeling and doing) goes, and the other's stats,
## looks and size come in at once. (The app hides the swap in a poof.)
func become(d: Dictionary, new_name: String) -> void:
	brain.play_queued = ""
	brain.toy_offered = ""
	brain.nap_queued = false
	brain.target_food = null
	brain.end_activity()  # Its toys are left where they are.
	form.reset()
	ears.wear_design(null)
	belly.clear()
	speech.clear()
	feelings.reset()
	_no_t = 0.0
	menu_mood = &""
	restore(d)
	pet_name = new_name
	attention.interacted()
	body.cube = 0.0
	# Small, standing where this one stood: it swells to its own size (the
	# body eases to it, body.grow()) as the poof clears.
	var at := body.place(Vector2(body.feet.x, world.end.y), base_px * growth() * 0.45)
	brain.placed(at.y < world.end.y - 1.0)
	_read_body()
	body.soft.wobble(5.0)


## What gets saved between runs.
func snapshot() -> Dictionary:
	var d := needs.to_dict()
	d["color"] = color_index
	d["hat"] = hat.id()
	d["scarf"] = scarf.id()
	d["scarves"] = scarves
	d["treasure"] = treasure
	d["favourites"] = favourites.to_dict()
	d["skills"] = skills.to_dict()
	return d


func restore(d: Dictionary) -> void:
	needs.from_dict(d)
	color_index = clampi(int(d.get("color", 0)), 0, COLORS.size() - 1)
	hat.wear(str(d.get("hat", "")))
	scarves.clear()
	for k: Variant in d.get("scarves", []):
		scarves.append(absi(int(k)))
	scarf.wear_design(null)
	var worn := _scarf_pattern(str(d.get("scarf", "")))
	if worn >= 0:
		scarf.wear_design(Scarf.new(worn))
	treasure = maxi(0, int(d.get("treasure", 0)))
	favourites.from_dict(d.get("favourites", {}))
	skills.from_dict(d.get("skills", {}))


## The areas that should catch the mouse: around the body and its bubbles.
func collect_regions(out: Array[PackedVector2Array]) -> void:
	# A rounded box around the body, snapped to a grid so the region doesn't
	# change every frame while the slime just sits there breathing.
	var r := Shapes.snap_rect(body.rect.grow(6.0 * body.px), 8.0)
	out.append(Shapes.chamfer_corners(r, _corner_cuts(r)))
	hat.collect_regions(out)
	scarf.collect_regions(out)
	ears.collect_regions(out)
	for ur in _overlay.ui_rects:
		out.append(Shapes.rect(Shapes.snap_rect(Rect2(ur.position + position, ur.size), 4.0)))


## How much of each corner of `r` (round the body) its click region can cut
## off: up to 30% of its shorter side, but never so much that the body's
## outline (where it leans or bulges into a corner) is cut too. On Windows
## the region also clips what's drawn. Snapped down to 8 pixels, so it
## doesn't change every frame.
func _corner_cuts(r: Rect2) -> PackedFloat32Array:
	var most := minf(r.size.x, r.size.y) * 0.3
	var cuts := PackedFloat32Array([most, most, most, most])
	var room := 6.0 * body.px * 1.5  # From the outline to the cut, across it.
	for p in body.hull:
		var dl := p.x - r.position.x
		var dr := r.end.x - p.x
		var dt := p.y - r.position.y
		var db := r.end.y - p.y
		cuts[0] = minf(cuts[0], dl + dt - room)
		cuts[1] = minf(cuts[1], dr + dt - room)
		cuts[2] = minf(cuts[2], dr + db - room)
		cuts[3] = minf(cuts[3], dl + db - room)
	for i in 4:
		cuts[i] = maxf(0.0, floorf(cuts[i] / 8.0) * 8.0)
	return cuts


# ---------------------------------------------------------------- Each frame


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	time += delta
	brain.begin_frame(delta)
	body.grow(delta, base_px * growth())
	body.reset_goals()
	form.tick(delta)
	if form.is_cube():
		body.cube_goal = 1.0
	attention.tick(delta)
	needs.drain(delta, brain.state != SlimeBrain.State.SLEEP, feelings.hyper > 0.0)
	speech.tick(delta)
	feelings.tick(delta)
	brain.muse(delta)

	brain.update(delta)
	if toys:
		body.puff_goal *= 1.0 - 0.05 * _kids_out()  # A little of it is out hopping about.
	if feelings.press > 0.0:
		body.squash_goal = 0.85
	if feelings.yawn > 0.0:
		body.squash_goal = 1.0 + sin(clampf(1.3 - feelings.yawn, 0.0, 1.0) * PI) * 0.2
	appetite.try_eat()
	gaze.update(delta)

	var held := brain.state == SlimeBrain.State.HELD
	var yaw := brain.yaw()
	if _no_t > 0.0:
		# Shaking its head: once to one side and once to the other.
		_no_t = maxf(0.0, _no_t - delta)
		yaw += sin((1.0 - _no_t / NO_TIME) * TAU) * NO_TURN
	body.shape(delta, held, yaw)
	body.step(delta, held)  # May report a landing (brain.on_land) or a wall hit.
	position = body.feet

	belly.tick(delta)
	view.show_body(body, body_color())
	hat.update(delta)  # Rides the body as it was just shown.
	scarf.update(delta)
	ears.tint = body_color()
	ears.update(delta)
	var room := hat.rect()
	for worn: SlimeHat in [scarf, ears]:
		var r := worn.rect()
		if r.has_area():
			room = room.merge(r) if room.has_area() else r
	var arm_shape: Array = arm.call() if arm.is_valid() else []
	if arm_shape.is_empty():
		arm_shape = [PackedVector2Array(), PackedFloat32Array()]
	var arm_room := view.show_arm(arm_shape[0], arm_shape[1], body_color())
	if arm_room.has_area():
		room = room.merge(arm_room) if room.has_area() else arm_room
	view.make_room(room)
	_overlay.layout()
	_overlay.queue_redraw()


func _read_body() -> void:
	body.read()
	position = body.feet


func _on_hit_wall(speed: float, side: float) -> void:
	var x := world.end.x if side > 0.0 else world.position.x
	splatted.emit(Vector2(x, body.soft.com.y * -1.0), speed)


func _on_form_changed(cube: bool) -> void:
	body.soft.squeeze(6.0 if cube else -5.0)
	body.soft.wobble(5.0)
	if cube:
		feelings.surprise = 1.0
	else:
		feelings.happy = 1.2
	transformed.emit(body.rect.get_center(), maxf(body.rect.size.x, body.rect.size.y) * 0.5)


## It turned into a cat (a kitty fruit), or back.
func _on_cat_changed(cat: bool) -> void:
	ears.wear_design(CatEars.new() if cat else null)
	body.soft.squeeze(4.0 if cat else -3.0)
	body.soft.wobble(5.0)
	if cat:
		feelings.happy = 1.4
		if not is_asleep():
			say("Meow!", 2.0)
	else:
		feelings.surprise = 0.8
	transformed.emit(body.rect.get_center(), maxf(body.rect.size.x, body.rect.size.y) * 0.5)


func _on_swallowed(hearts: int) -> void:
	if hearts > 0:
		felt_love.emit(head(), hearts)
