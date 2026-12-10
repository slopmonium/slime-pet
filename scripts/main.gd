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
##   app/context_menu.gd      the right-click menu
##   app/hat_shop.gd          the hat shop window (from the menu)
##   app/appearance.gd        light or dark UI, following the OS
##   app/frame_pacer.gd       fewer frames while all is calm (util/render_quality.gd)
##   app/slime_effects.gd     the slime's signals -> particles
##   app/settings.gd, save_store.gd   choices, and saving between runs

## Set to a Vector2 to fake the cursor position (for testing); null = real cursor.
var cursor_override: Variant = null

var settings := Settings.new()
var store := SaveStore.new()
var appearance := Appearance.new(settings)
var desktop: DesktopWindow
var click_through: ClickThrough  # Not in a browser.
var hand: Hand
var menu: ContextMenu
var shop: HatShop
var _closing_tap := false  # Ignoring the rest of the press that closed the shop.
var _carry_tips := 0  # Times the slime has explained the chalk this run.
var pantry: Pantry
var toybox: Toybox
var slime: Slime
var fx: Fx
var effects: SlimeEffects
var pacer: FramePacer

var _save_t := 0.0
var _first_run := false


func _ready() -> void:
	get_tree().auto_accept_quit = false  # Save before quitting.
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
	add_child(toybox)
	fx = Fx.new()
	fx.name = "Fx"
	add_child(fx)
	slime.pantry = pantry
	slime.toys = toybox
	pantry.snack_released.connect(slime.notice)  # It goes for a snack once you let go.
	effects = SlimeEffects.new(slime, fx)
	_connect_toys()

	hand = Hand.new(slime, pantry, toybox, fx, _read_cursor)
	hand.touched.connect(slime.interacted)
	hand.menu_requested.connect(_open_menu)
	hand.carry_started.connect(_carry_tip)

	menu = ContextMenu.new()
	if OS.has_feature("web"):
		menu.drop_desktop_items()
	_connect_menu()
	add_child(menu)
	shop = HatShop.new()
	shop.hat_chosen.connect(_wear_hat)
	add_child(shop)

	# Full frame rate while any of these is busy (app/frame_pacer.gd).
	pacer = FramePacer.new([
		hand.is_busy, slime.is_lively, pantry.is_busy,
		toybox.is_busy,
		menu.is_visible,
		shop.is_visible,  # Its pictures move.
	])

	desktop.world_changed.connect(_apply_world)
	var x_frac := _load()
	appearance.refresh()
	appearance.changed.connect(_apply_look)
	_apply_look()
	_apply_quality()
	desktop.open()
	hand.reset()
	slime.place(Vector2(desktop.world.size.x * x_frac, desktop.world.end.y))
	if _first_run:
		if DisplayServer.is_touchscreen_available():
			slime.say("Hi! Drag me, tap me,\ntouch and hold for snacks!", 8.0)
		else:
			slime.say("Hi! Drag me, pet me,\nright-click me for snacks!", 8.0)

	if not OS.has_feature("web"):
		click_through = ClickThrough.new(get_window(), [slime, pantry, toybox, fx], hand.is_dragging)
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
	_save_t += delta
	if _save_t > 30.0:
		_save()
	desktop.poll(delta)
	appearance.poll(delta)
	pacer.update(delta)


## While the slime is carried onto another monitor, the window moves there.
func _follow_slime_across_screens() -> void:
	if hand.is_holding(slime):
		var i := desktop.screen_at(hand.position)
		if i >= 0 and i != desktop.screen:
			desktop.move_to(i)


## In a browser, a tap or click outside the shop (it gets those inside it)
## closes it, and nothing else: the rest of that press is ignored.
func _input(event: InputEvent) -> void:
	var press: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.index == 0)
	if not press:
		if _closing_tap and (event is InputEventMouseMotion or event is InputEventScreenDrag):
			get_viewport().set_input_as_handled()
		return
	if event.pressed and shop.visible and shop.is_floating():
		shop.hide()
		_closing_tap = true
	if _closing_tap:
		get_viewport().set_input_as_handled()
		if not event.pressed and event is InputEventMouseButton:
			_closing_tap = false  # The mouse button comes after the touch.


func _unhandled_input(event: InputEvent) -> void:
	hand.handle(event)


func _read_cursor() -> Vector2:
	if cursor_override != null:
		return cursor_override
	return desktop.cursor()


## Toys bounce off the slime's body, and the slime reacts to them.
func _connect_toys() -> void:
	toybox.obstacle = func() -> Array:
		var v := slime.body.soft.com_vel
		return [slime.body.rect, Vector2(v.x, -v.y)]
	toybox.hit_body.connect(slime.bonked)
	toybox.cursor = _read_cursor
	toybox.grabbed.connect(slime.offer_toy)
	toybox.thrown.connect(slime.offer_toy)
	toybox.grabbed.connect(slime.played_with)
	toybox.thrown.connect(slime.played_with)
	toybox.tapped.connect(slime.played_with)
	toybox.gone.connect(func(at: Vector2) -> void: fx.sparkles(at, 6))
	toybox.happened.connect(_on_toy_happened)
	slime.landed.connect(toybox.stepped_on)
	slime.ate.connect(func(_kind: int) -> void: toybox.crumbs(Vector2(slime.mouth().x, slime.world.end.y)))


func _on_toy_happened(what: StringName, at: Vector2, amount: float) -> void:
	match what:
		&"treasure":
			slime.found_treasure(int(amount))
			fx.sparkles(at, 8, Color(1.0, 0.9, 0.45))
			_save()
		&"rain":
			slime.rained_on(at)
		&"merge":
			slime.absorb(at)
		&"toppled":
			slime.tower_fell(at)
		&"snow_burst":
			fx.puff(at, Snowball.SNOW, 6, 6.0)
		&"snow_hit":
			fx.puff(at, Snowball.SNOW, 10, 9.0)
			slime.hit_you(at)
		&"snow_splat":
			fx.puff(at, Snowball.SNOW, 10, 9.0)
			slime.snowed(at, amount)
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
			slime.got_gift(at)
		&"balloon_bat":
			slime.counted(int(amount))
		&"balloon_down":
			slime.rally_over(int(amount))
		&"chirp":
			fx.note(at)
		&"rubbed":
			fx.puff(at, Color(0.95, 0.95, 0.92, 0.8), 10, 8.0)


## The monitor, its scale or the chosen size changed: tell everyone. If the
## window moved, `shift` keeps everything where it was on the desktop.
func _apply_world(shift := Vector2.ZERO) -> void:
	if shift != Vector2.ZERO:
		hand.shift(shift)
		slime.shift(shift)
		pantry.shift(shift)
		toybox.shift(shift)
		fx.shift(shift)
	var world := desktop.world
	var size := desktop.ui_scale * settings.size_mult()
	slime.world = world
	slime.reach = desktop.reach
	slime.ui = desktop.ui_scale
	slime.base_px = size  # The slime eases to its new size (body.grow()).
	fx.world = world
	fx.ui = size
	pantry.set_world(world, size)
	toybox.set_world(world, size)
	hand.ui_scale = desktop.ui_scale
	menu.style(appearance.palette, desktop.ui_scale)
	_refresh_shop()
	slime.keep_inside()


## Light or dark mode changed.
func _apply_look() -> void:
	slime.palette = appearance.palette
	menu.style(appearance.palette, desktop.ui_scale)
	_refresh_shop()


## The graphics quality changed (or the app is starting).
func _apply_quality() -> void:
	var q := RenderQuality.preset(settings.quality)
	slime.quality = q
	pacer.quality = q


# ---------------------------------------------------------------- Menu


func _connect_menu() -> void:
	menu.feed_chosen.connect(feed)
	menu.play_chosen.connect(slime.play)
	menu.pet_chosen.connect(slime.pet)
	menu.nap_chosen.connect(slime.toggle_sleep)
	menu.color_chosen.connect(slime.set_color)
	menu.hat_shop_chosen.connect(_open_shop)
	menu.size_chosen.connect(_set_size)
	menu.theme_chosen.connect(appearance.choose)
	menu.quality_chosen.connect(_set_quality)
	menu.on_top_toggled.connect(func() -> void: desktop.set_on_top(not settings.on_top))
	menu.next_screen_chosen.connect(_next_screen)
	menu.quit_chosen.connect(quit)
	menu.used.connect(_on_menu_used)


## You picked up the chalk: the first couple of times, the slime explains.
func _carry_tip() -> void:
	if _carry_tips < 2:
		_carry_tips += 1
		slime.say("Hold the button to draw!\nRight-click or shake\nto put it down.", 6.0)


func _open_menu(at: Vector2) -> void:
	menu.open(at, slime.is_asleep(), settings.on_top, desktop.screen_count(), settings, slime.color_index, slime.body_color())


func _on_menu_used() -> void:
	slime.interacted()
	_save()


func _open_shop() -> void:
	shop.open(appearance.palette, desktop.ui_scale, slime.body_color(), slime.hat.id())


## The shop is open: restyles it (new palette or UI scale).
func _refresh_shop() -> void:
	if shop != null and shop.visible:
		_open_shop()


func _wear_hat(id: String) -> void:
	slime.wear_hat(id)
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
	slime.place(Vector2(desktop.world.size.x * 0.5, desktop.world.end.y - 300.0 * desktop.ui_scale))


# ---------------------------------------------------------------- Saving


func _save() -> void:
	_save_t = 0.0
	store.save(settings, slime.snapshot(), slime.position.x / maxf(desktop.world.size.x, 1.0))


## Loads the save file. Returns where along the screen the slime was (0-1).
func _load() -> float:
	var saved := store.load_into(settings)
	if saved.is_empty():
		_first_run = true
		return randf_range(0.55, 0.85)
	slime.restore(saved["pet"])
	slime.time_away(saved["away"])
	return clampf(saved["x"], 0.05, 0.95)
