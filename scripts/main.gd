extends Node2D
## Slime Buddy: a desktop pet.
##
## How it works: the game window is borderless, transparent, always on top and
## covers the usable area of one monitor (app/desktop_window.gd). Carry the
## slime onto another monitor and the window moves there with it. Every frame
## the OS gets a polygon around the things that are actually there (the slime,
## snacks, its toys, bubbles) and clicks anywhere else fall straight through to the
## windows behind (app/click_through.gd).
##
## In a browser (the web version) there's no desktop to sit on: the page
## draws one, and app/browser_window.gd stands in for the desktop window.
##
## This script is the composition root: it creates the parts, connects them,
## and runs the ones that aren't nodes each frame. It holds no game logic.
##
##   slime/slime.gd           the slime (and its parts, in slime/)
##   world/pantry.gd, toybox.gd, fx.gd   snacks, its toys, and particles
##   app/desktop_window.gd    the window (app/browser_window.gd on the web)
##   app/hand.gd              mouse and touch: petting, poking, dragging, throwing
##   app/slime_menu.gd        the right-click menu (the slime's thought bubble)
##   app/appearance.gd        light or dark UI, following the OS
##   app/frame_pacer.gd       fewer frames while all is calm (util/render_quality.gd)
##   app/slime_effects.gd     the slime's signals -> particles
##   app/settings.gd, save_store.gd   choices, and saving between runs
##   app/slime_roster.gd      every slime you have, and which one is out
##
## More than one slime can be out at once (`slimes`): the active one, whose
## menu it is, and others beside it (add_slime()). Toys bounce off them all
## and the hand works on whichever is under the cursor; what a toy does to
## a slime goes to the one it happened at (_slime_near()).

## Set to a Vector2 to fake the cursor position (for testing); null = real cursor.
var cursor_override: Variant = null

var settings := Settings.new()
## Seconds between saves while it runs, in case it doesn't get to save on
## the way out (a crash, the power going). It also saves when you quit, when
## the window loses focus and after changes in the menu.
const SAVE_EVERY := 120.0

var store := SaveStore.new()
## Every slime you have; `slime` is the active one's (slime_roster.gd).
var roster := SlimeRoster.new()
var appearance := Appearance.new(settings)
var desktop: DesktopWindow
var click_through: ClickThrough  # Not in a browser.
var hand: Hand
var menu: SlimeMenu
var _carry_tips := 0  # Times the slime has explained the chalk this run.
var pantry: Pantry
var toybox: Toybox
## The active slime: the one whose menu it is.
var slime: Slime
## Every slime out on the screen: the active one first, then any others in
## the order they came out (each later one is drawn on top).
var slimes: Array[Slime] = []
var _ids := {}  # The other slimes out (not the active one) -> their roster ids.
var fx: Fx
var effects: SlimeEffects  # The active slime's.
var _effects := {}  # The other slimes' (Slime -> SlimeEffects).
var pacer: FramePacer
var friends := SlimeFriends.new()  # What slimes out together do with each other.

var _save_t := 0.0
## In the browser, what the page calls when it's hidden or closed (kept, so
## the browser can keep calling it).
var _on_page_hidden: JavaScriptObject
var _first_run := false
var _just_named := false  # An older save's slime, just given its name.


func _ready() -> void:
	get_tree().auto_accept_quit = false  # Save before quitting.
	UiFont.install()
	# The window only draws 2D: the slime's 3D body is drawn on a small stage
	# of its own (slime/slime_view.gd), which costs far less than 3D over the
	# whole screen.
	get_window().disable_3d = true
	if OS.has_feature("web"):
		desktop = BrowserWindow.new(get_window(), settings)
	else:
		desktop = DesktopWindow.new(get_window(), settings)

	# Children update in this order every frame: snacks, slime, toys, particles.
	pantry = Pantry.new()
	pantry.name = "Food"
	add_child(pantry)
	toybox = Toybox.new()
	toybox.name = "Toys"
	slime = Slime.new()
	slime.name = "Slime"
	add_child(slime)
	slimes.append(slime)
	add_child(toybox)
	fx = Fx.new()
	fx.name = "Fx"
	add_child(fx)
	pantry.snack_released.connect(slime.notice)  # It goes for a snack once you let go.
	effects = _wire_slime(slime)
	_connect_toys()

	hand = Hand.new(slimes, pantry, toybox, fx, _read_cursor)
	hand.touched.connect(func(s: Slime) -> void: s.interacted())
	hand.menu_requested.connect(_open_menu)
	hand.carry_started.connect(_carry_tip)

	menu = SlimeMenu.new(slime, settings)
	menu.name = "Menu"
	menu.desktop = not OS.has_feature("web")
	_connect_menu()
	add_child(menu)

	# Full frame rate while any of these is busy (app/frame_pacer.gd).
	pacer = FramePacer.new([
		hand.is_busy, _any_lively, pantry.is_busy,
		toybox.is_busy,
		menu.is_busy,
	])

	desktop.world_changed.connect(_apply_world)
	var x_frac := _load()
	menu.roster = roster
	appearance.refresh()
	appearance.changed.connect(_apply_look)
	_apply_look()
	_apply_quality()
	_apply_sound()
	desktop.open()
	hand.reset()
	slime.place(Vector2(desktop.world.size.x * x_frac, desktop.world.end.y))
	if _first_run:
		if DisplayServer.is_touchscreen_available():
			slime.say("Hi, I'm %s!\nDrag me, tap me,\ntouch and hold for snacks!" % slime.pet_name, 8.0)
		else:
			slime.say("Hi, I'm %s!\nDrag me, pet me,\nright-click me for snacks!" % slime.pet_name, 8.0)
	elif _just_named:
		slime.say("Guess what? I have a name now:\nI'm %s!\n(You can change it in the menu.)" % slime.pet_name, 8.0)

	if OS.has_feature("web"):
		_save_when_page_hidden()
	else:
		# While something's dragged, or the menu's open, the whole window
		# takes the mouse.
		var sources: Array[Object] = [pantry, toybox, fx]
		sources.append_array(slimes)
		click_through = ClickThrough.new(get_window(), sources, func() -> bool: return hand.is_dragging() or menu.is_busy())
		hand.drag_started.connect(click_through.take_whole_window)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_save()  # A browser tab can be closed without warning.


func quit() -> void:
	_save()
	get_tree().quit()


func _process(delta: float) -> void:
	hand.sense(delta)
	_follow_slime_across_screens()
	hand.update(delta)
	if slimes.size() > 1:
		friends.tick(delta, slimes)
	menu.tick(delta, hand.position)
	# The menu's where its bubbles would be; it waits to see what you pick.
	var card := menu.is_visitor_card()
	for s in slimes:
		var asked := menu.is_busy() and (s == slime) != card and (s == slime or s.host != null)
		s.show_bubbles = not asked
		if asked:
			s.brain.delay_next(1.0)
	_save_t += delta
	if _save_t > SAVE_EVERY:
		_save()
	desktop.poll(delta)
	appearance.poll(delta)
	pacer.update(delta)


## While a slime is carried onto another monitor, the window moves there.
func _follow_slime_across_screens() -> void:
	if hand.held_slime() != null:
		var i := desktop.screen_at(hand.position)
		if i >= 0 and i != desktop.screen:
			desktop.move_to(i)


## The menu, while it's open, gets the mouse and keys first.
func _unhandled_input(event: InputEvent) -> void:
	if menu.handle(event):
		return
	hand.handle(event)


func _read_cursor() -> Vector2:
	if cursor_override != null:
		return cursor_override
	return desktop.cursor()


## Wires up a slime that's out: its snacks and toys, its particles
## (returned), and what it does to the toys.
func _wire_slime(s: Slime) -> SlimeEffects:
	s.pantry = pantry
	s.toys = toybox
	var fx_of := SlimeEffects.new(s, fx)
	s.landed.connect(toybox.stepped_on)
	s.ate.connect(func(_kind: int) -> void: toybox.crumbs(Vector2(s.mouth().x, s.world.end.y)))
	return fx_of


func _any_lively() -> bool:
	for s in slimes:
		if s.is_lively():
			return true
	return false


## The slime that something at `at` happened to: the one whose body is
## there (the nearest, if they overlap), else the active one.
func _slime_near(at: Vector2) -> Slime:
	if slimes.size() == 1:
		return slime
	var best := slime
	var best_d := INF
	for s in slimes:
		var r := s.body.rect
		if not r.grow(24.0 * desktop.ui_scale).has_point(at):
			continue
		var d := r.get_center().distance_squared_to(at)
		if d < best_d:
			best = s
			best_d = d
	return best


## Toys bounce off the slimes' bodies, and the slime hit reacts.
func _connect_toys() -> void:
	toybox.obstacles = func() -> Array:
		var out := []
		for s in slimes:
			var v := s.body.soft.com_vel
			out.append([s.body.rect, Vector2(v.x, -v.y), s.get_instance_id()])
		return out
	toybox.hit_body.connect(func(at: Vector2, speed: float) -> void: _slime_near(at).bonked(at, speed))
	toybox.shoved_body.connect(func(by: Vector2, vel: Vector2, at: Vector2) -> void: _slime_near(at).shoved(by, vel, at))
	toybox.cursor = _read_cursor
	toybox.grabbed.connect(slime.offer_toy)
	toybox.thrown.connect(slime.offer_toy)
	toybox.grabbed.connect(slime.played_with)
	toybox.thrown.connect(slime.played_with)
	toybox.tapped.connect(slime.played_with)
	toybox.gone.connect(func(at: Vector2) -> void: fx.sparkles(at, 6))
	toybox.happened.connect(_on_toy_happened)


## What a toy did. Bumps and splashes go to the slime they happened at;
## games and slimelings are the active slime's.
func _on_toy_happened(what: StringName, at: Vector2, amount: float) -> void:
	match what:
		&"treasure":
			slime.found_treasure(int(amount))
			fx.sparkles(at, 8, Color(1.0, 0.9, 0.45))
			_save()
		&"rain":
			_slime_near(at).rained_on(at)
		&"merge":
			slime.absorb(at)
		&"merge_in":
			slime.absorb(at)
			fx.puff(at, slime.body_color(), 7, 6.0)
		&"merge_out":
			slime.let_out(at, amount)
			fx.puff(at, slime.body_color(), 6, 5.0)
		&"kid_merge", &"kid_split":
			fx.puff(at, slime.body_color(), 5, 4.0)
		&"toppled":
			slime.tower_fell(at)
		&"snow_burst":
			fx.puff(at, Snowball.SNOW, 6, 6.0)
		&"snow_hit":
			fx.puff(at, Snowball.SNOW, 10, 9.0)
			slime.hit_you(at)
		&"snow_splat":
			fx.puff(at, Snowball.SNOW, 10, 9.0)
			_slime_near(at).snowed(at, amount)
		&"poof":
			if amount > 0.0:
				fx.puff(at, Color(0.55, 0.55, 0.62), 9, 9.0)  # A trick fizzled: smoke.
			else:
				fx.puff(at, Color(1.0, 1.0, 1.0, 0.9), 6, 7.0)
				fx.sparkles(at, 8)
		&"encore":
			fx.sparkles(at, 4)
			slime.encore()
		&"gift":
			fx.sparkles(at, 10, Color(1.0, 0.7, 0.85))
			_slime_near(at).got_gift(at)
		&"balloon_bat":
			slime.counted(int(amount))
		&"balloon_down":
			slime.rally_over(int(amount))
		&"chirp":
			fx.note(at)
		&"splash":
			fx.drops(at, Color(0.55, 0.78, 1.0, 0.9), int(3.0 * amount), 120.0 + 40.0 * amount)
		&"strike":
			fx.sparkles(at, 5)
		&"goal":
			fx.sparkles(at, 12, Color(1.0, 0.95, 0.6))
		&"save":
			fx.puff(at, Color(1.0, 1.0, 1.0, 0.85), 6, 7.0)
		&"boing":
			_slime_near(at).boinged(amount)
		&"launch":
			fx.puff(at, Color(1.0, 1.0, 1.0, 0.8), 6, 6.0)
			fx.sparkles(at, 3)
		&"note":
			fx.note(at)
		&"melting", &"melted":
			slime.snowman_melting(what == &"melted")
		&"batted":
			fx.puff(at, Color(1.0, 1.0, 1.0, 0.7), 4, 5.0)
		&"thunk":
			fx.puff(at, Color(1.0, 1.0, 1.0, 0.7), 4, 5.0)
		&"rubbed":
			fx.puff(at, Color(0.95, 0.95, 0.92, 0.8), 10, 8.0)


## The monitor, its scale or the chosen size changed: tell everyone. If the
## window moved, `shift` keeps everything where it was on the desktop.
func _apply_world(shift := Vector2.ZERO) -> void:
	if shift != Vector2.ZERO:
		hand.shift(shift)
		for s in slimes:
			s.shift(shift)
		pantry.shift(shift)
		toybox.shift(shift)
		fx.shift(shift)
	var world := desktop.world
	var size := desktop.ui_scale * settings.size_mult()
	for s in slimes:
		_fit_slime(s)
	fx.world = world
	fx.ui = size
	pantry.set_world(world, size)
	toybox.set_world(world, size)
	hand.ui_scale = desktop.ui_scale
	menu.style(appearance.palette, desktop.ui_scale)
	for s in slimes:
		s.keep_inside()


## Gives slime `s` the monitor and the chosen size.
func _fit_slime(s: Slime) -> void:
	s.world = desktop.world
	s.reach = desktop.reach
	s.ui = desktop.ui_scale
	s.base_px = desktop.ui_scale * settings.size_mult()  # It eases to its new size (body.grow()).


## Light or dark mode changed.
func _apply_look() -> void:
	for s in slimes:
		s.palette = appearance.palette
	menu.style(appearance.palette, desktop.ui_scale)


## The graphics quality changed (or the app is starting).
func _apply_quality() -> void:
	var q := RenderQuality.preset(settings.quality)
	for s in slimes:
		s.quality = q
	pacer.quality = q
	Toy.in_3d = settings.extras_3d


func _toggle_extras_3d() -> void:
	settings.extras_3d = not settings.extras_3d
	_apply_quality()


func _toggle_sound() -> void:
	settings.sound = not settings.sound
	_apply_sound()


## Sound on or off: mutes everything (the master bus).
func _apply_sound() -> void:
	AudioServer.set_bus_mute(0, not settings.sound)


# ---------------------------------------------------------------- Menu


func _connect_menu() -> void:
	menu.feed_chosen.connect(feed)
	menu.play_chosen.connect(slime.play)
	menu.clean_up_chosen.connect(_clean_up)
	menu.nap_chosen.connect(slime.toggle_sleep)
	menu.color_chosen.connect(slime.set_color)
	menu.hat_chosen.connect(_wear_hat)
	menu.scarf_chosen.connect(_wear_scarf)
	menu.size_chosen.connect(_set_size)
	menu.theme_chosen.connect(appearance.choose)
	menu.quality_chosen.connect(_set_quality)
	menu.on_top_toggled.connect(func() -> void: desktop.set_on_top(not settings.on_top))
	menu.extras_3d_toggled.connect(_toggle_extras_3d)
	menu.sound_toggled.connect(_toggle_sound)
	menu.next_screen_chosen.connect(_next_screen)
	menu.quit_chosen.connect(quit)
	menu.used.connect(_on_menu_used)
	menu.name_chosen.connect(_rename)
	menu.switch_chosen.connect(switch_to)
	menu.adopt_chosen.connect(func() -> void: adopt())
	menu.bye_chosen.connect(let_go)
	menu.invite_chosen.connect(func(id: String) -> void: invite(id))
	menu.send_home_chosen.connect(func(id: String) -> void: send_home(slime_out(id)))
	menu.hover_changed.connect(slime.menu_hover)
	menu.back_chosen.connect(slime.shake_head)


## "Clean up" from the menu: the slime stops what it's doing and every toy
## goes away.
func _clean_up() -> void:
	for s in slimes:
		s.stop_playing()
	toybox.put_all_away()


## You picked up the chalk: the first couple of times, the slime explains.
func _carry_tip() -> void:
	if _carry_tips < 2:
		_carry_tips += 1
		slime.say("Hold the button to draw!\nRight-click or shake\nto put it down.", 6.0)


## Right-click (or touch and hold): the menu; on the visitor, its card.
func _open_menu(at: Vector2) -> void:
	var guest := visitor()
	var on_guest := guest != null and hand.slime_at(at) == guest
	menu.open(desktop.screen_count(), on_guest)
	(guest if on_guest else slime).interacted()


# ---------------------------------------------------------------- Your slimes


## Brings out your slime `id` in place of this one, in a poof, where this one
## stood. This one's snapshot goes back into its record; the other comes out
## just as it was saved (slimes that aren't out are paused, so no time has
## passed for it). Whatever was going on (a cube or cat form, snacks in its
## belly, what it was saying or doing) goes with the old one, and so do its
## slimelings; the toys stay. Returns false if `id` isn't one of yours, or is
## already out.
func switch_to(id: String) -> bool:
	if id == roster.active_id or roster.find(id).is_empty():
		return false
	var beside := slime_out(id)
	if beside != null:
		remove_slime(beside)  # Out beside it: it goes in first.
	var guest := visitor()
	if guest != null:
		_poof(guest.body_color(), guest)
		remove_slime(guest)  # The visit's over: it goes home first.
	hand.let_go(slime)
	_poof(slime.body_color())
	for kid: Toy in toybox.all("slimeling"):
		fx.puff(kid.position, slime.body_color().lightened(0.5), 5, 6.0)
		(kid as Slimeling).leave_now()
	roster.keep_active(slime.snapshot())
	roster.set_active(id)
	var rec := roster.active()
	slime.become(rec["pet"], rec["name"])
	_poof(slime.body_color())
	slime.feelings.happy = 1.5
	slime.say("Hi, it's me, %s!" % slime.pet_name, 3.0)
	_save()
	return true


## Adopts a new slime (a random color, a name none of yours has) and brings
## it out. Returns its id, or "" if you already have SlimeRoster.MAX.
func adopt() -> String:
	if roster.is_full():
		return ""
	var pet := SlimeNeeds.new().to_dict()
	var colors := range(Slime.RAINBOW)
	if colors.size() > 1:
		colors.erase(slime.color_index)
	pet["color"] = colors.pick_random()
	var rec := roster.add(pet, SlimeNames.pick(_slime_names()))
	switch_to(rec["id"])
	slime.say("Hi, I'm %s!\nNice to meet you!" % slime.pet_name, 5.0)
	return rec["id"]


## Says goodbye to your slime `id` for good. You always keep one: returns
## false for the last one. If it's the one out, the next one comes out first.
func let_go(id: String) -> bool:
	if roster.size() <= 1 or roster.find(id).is_empty():
		return false
	var beside := slime_out(id)
	if beside != null:
		remove_slime(beside)
	if id == roster.active_id:
		var ids := roster.ids()
		var i := ids.find(id)
		switch_to(ids[i + 1] if i + 1 < ids.size() else ids[i - 1])
	roster.remove(id)
	_save()
	return true


func _slime_names() -> PackedStringArray:
	var out := PackedStringArray()
	for rec in roster.slimes:
		out.append(rec["name"])
	return out


## Brings your slime `id` out beside the active one, at `at` (beside it if
## INF), just as it was saved. Returns it, or null if `id` isn't one of
## yours, or is out already. It works like the active one in every way but
## the menu, which stays the active one's.
func add_slime(id: String, at := Vector2.INF) -> Slime:
	var rec := roster.find(id)
	if rec.is_empty() or id == roster.active_id or slime_out(id) != null:
		return null
	var s := Slime.new()
	s.name = "Slime_" + id
	add_child(s)
	move_child(s, slimes[-1].get_index() + 1)  # Drawn over the slimes out already, under the toys.
	slimes.append(s)
	_ids[s] = id
	_effects[s] = _wire_slime(s)
	s.restore(rec["pet"])
	s.pet_name = rec["name"]
	_fit_slime(s)
	s.palette = appearance.palette
	s.quality = RenderQuality.preset(settings.quality)
	if at == Vector2.INF:
		var side := -1.0 if slime.position.x > desktop.world.get_center().x else 1.0
		at = Vector2(slime.position.x + side * 220.0 * desktop.ui_scale * settings.size_mult(), desktop.world.end.y)
	s.place(at)
	s.keep_inside()
	if click_through != null:
		click_through.add_source(s)
	return s


## Puts away a slime that's out beside the active one (never the active
## one), saving it into its record first. Returns false if it isn't out.
func remove_slime(s: Slime) -> bool:
	if s == slime or s not in slimes:
		return false
	hand.let_go(s)
	s.stop_playing()  # Lets go of any toys.
	roster.keep(_ids[s], s.snapshot())
	friends.part(slimes)
	slimes.erase(s)
	_ids.erase(s)
	_effects.erase(s)
	s.host = null
	if s.pal != null:
		s.pal.pal = null
		s.pal = null
	_tell_menu()
	if click_through != null:
		click_through.remove_source(s)
	s.queue_free()
	return true


## Invites your slime `id` over to visit the active one: it pops in at the
## far side of the screen and hops over to say hi. It stays, eating and
## playing (its own stats and skills, saved to its own record), until you
## send it home (send_home()); one visitor at a time, so one already here
## goes home first. Visits only start this way: never on their own. Returns
## the visitor, or null if `id` is the active one or isn't one of yours.
func invite(id: String) -> Slime:
	if id == roster.active_id or roster.find(id).is_empty():
		return null
	var guest := visitor()
	if guest != null:
		if _ids[guest] == id:
			return guest  # Here already.
		send_home(guest)
	var w := desktop.world
	var side := -1.0 if slime.position.x > w.get_center().x else 1.0  # Away from its host.
	var edge := w.position.x if side < 0.0 else w.end.x
	guest = add_slime(id, Vector2(edge, w.end.y))
	if guest == null:
		return null
	guest.host = slime
	guest.pal = slime
	slime.pal = guest
	_poof(guest.body_color().lightened(0.3), guest)
	guest.feelings.happy = 1.5
	guest.interacted()
	guest.brain.chain_dir = -side
	guest.brain.hop_chain = 3
	guest.brain.hop(-side, 0.85)
	guest.say("Hi %s! It's me, %s!" % [slime.pet_name, guest.pet_name], 3.5)
	slime.feelings.happy = 1.5
	slime.interacted()
	slime.say("%s! You came!" % guest.pet_name, 3.0)
	_tell_menu()
	_save()
	return guest


## Sends the visitor home in a poof (its record keeps what it gained). Returns
## false if `s` isn't visiting.
func send_home(s: Slime) -> bool:
	if s == null or s.host == null or s not in slimes:
		return false
	var who := s.pet_name
	_poof(s.body_color(), s)
	remove_slime(s)
	slime.say("Bye, %s!\nCome back soon!" % who, 3.0)
	_save()
	return true


## The slime visiting the active one, or null.
func visitor() -> Slime:
	for s: Slime in _ids:
		if s.host != null:
			return s
	return null


## Lets the menu know who's visiting.
func _tell_menu() -> void:
	var guest := visitor()
	menu.guest = guest
	menu.guest_id = _ids[guest] if guest != null else ""


## Your slime `id` if it's out beside the active one, else null.
func slime_out(id: String) -> Slime:
	for s: Slime in _ids:
		if _ids[s] == id:
			return s
	return null


## A poof round slime `s` (the active one if null), hiding a swap: a cloud
## in `color`, and a ring of sparkles.
func _poof(color: Color, s: Slime = null) -> void:
	if s == null:
		s = slime
	var r := s.body.rect
	var c := r.get_center()
	var radius := maxf(r.size.x, r.size.y) * 0.5
	for i in 10:
		var p := c + Vector2.from_angle(i * TAU / 10.0) * radius * Vector2(0.55, 0.4)
		fx.puff(p, color.lightened(0.55 + 0.1 * (i % 3)), 2, 0.3 * radius / maxf(fx.ui, 0.01))
	fx.puff(c, Color(1, 1, 1, 0.9), 6, 0.4 * radius / maxf(fx.ui, 0.01))
	for i in 12:
		fx.sparkles(c + Vector2.from_angle(i * TAU / 12.0) * radius * 0.9, 1, Color(1.0, 1.0, 1.0))


## A new name for your slime `id`, typed in the menu.
func _rename(id: String, new_name: String) -> void:
	var rec := roster.find(id)
	if rec.is_empty():
		return
	if id == roster.active_id:
		slime.rename(new_name)
	elif slime_out(id) != null:
		slime_out(id).rename(new_name)
	rec["name"] = new_name
	roster.mark(id)
	_save()


func _on_menu_used() -> void:
	slime.interacted()
	_save()


func _wear_hat(id: String) -> void:
	slime.wear_hat(id)
	slime.interacted()
	_save()


func _wear_scarf(id: String) -> void:
	slime.wear_scarf(id)
	slime.interacted()
	_save()


## Drops in a snack of `kind` (Food.Kind) for the slime.
func feed(kind: int) -> void:
	var f := pantry.spawn(kind, slime.position.x)
	fx.sparkles(f.position, 6)
	slime.notice(f)


func _set_size(i: int) -> void:
	settings.set_size(i)
	_apply_world()


func _set_quality(i: int) -> void:
	settings.set_quality(i)
	_apply_quality()


func _next_screen() -> void:
	pantry.clear()
	toybox.clear()
	desktop.next_screen()
	for i in slimes.size():
		var x := desktop.world.size.x * (0.5 + 0.12 * ((i + 1) / 2) * (1.0 if i % 2 == 1 else -1.0))
		slimes[i].place(Vector2(x, desktop.world.end.y - 300.0 * desktop.ui_scale))


# ---------------------------------------------------------------- Saving


func _save() -> void:
	_save_t = 0.0
	roster.keep_active(slime.snapshot())
	for s: Slime in _ids:
		roster.keep(_ids[s], s.snapshot())
	store.save(settings, roster, slime.position.x / maxf(desktop.world.size.x, 1.0))


## In the browser: saves when the page is hidden or goes away (closing the
## tab or the browser, with the mouse or the keyboard, and switching away on
## a phone, after which the browser may close it without warning). It has to
## save right then, in the browser's event. Godot keeps user:// in memory and
## copies it into the browser's storage (IndexedDB) a little later, which a
## page that's closing doesn't live to finish; so the files just written are
## also kept in localStorage, which is written at once, and put back at the
## next start if they're newer (SaveStore.stash(), unstash()).
func _save_when_page_hidden() -> void:
	_on_page_hidden = JavaScriptBridge.create_callback(func(args: Array) -> void:
		# On the way out, "pagehide" comes first, while the page still counts
		# as visible.
		var leaving: bool = args.size() > 0 and args[0].type == "pagehide"
		if leaving or JavaScriptBridge.get_interface("document").visibilityState == "hidden":
			_save()
			store.stash()
			JavaScriptBridge.force_fs_sync())
	JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _on_page_hidden)
	JavaScriptBridge.get_interface("window").addEventListener("pagehide", _on_page_hidden)


## Names every slime that hasn't got one (saves from before names). Returns
## whether the active one just got its name.
func _name_slimes() -> bool:
	var taken := PackedStringArray()
	for rec in roster.slimes:
		if rec["name"] != "":
			taken.append(rec["name"])
	var named_active := false
	for rec in roster.slimes:
		if rec["name"] == "":
			rec["name"] = SlimeNames.pick(taken)
			taken.append(rec["name"])
			roster.mark(rec["id"])
			named_active = named_active or rec["id"] == roster.active_id
	return named_active


## Loads the save file. Returns where along the screen the slime was (0-1).
func _load() -> float:
	var saved := store.load_into(settings)
	if saved.is_empty():
		_first_run = true
		roster = SlimeRoster.new()
		roster.add(slime.snapshot(), SlimeNames.pick(PackedStringArray()))
		slime.pet_name = roster.active()["name"]
		return randf_range(0.55, 0.85)
	roster = saved["roster"]
	_just_named = _name_slimes()
	slime.restore(roster.active()["pet"])
	slime.pet_name = roster.active()["name"]
	slime.time_away(saved["away"])
	return clampf(saved["x"], 0.05, 0.95)
