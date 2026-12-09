extends Node2D
## Slime Buddy: a desktop pet.
##
## How it works: the game window is borderless, transparent, always on top and
## covers the usable area of one screen (app/desktop_window.gd). Every frame
## the OS gets a polygon around the things that are actually there (the slime,
## snacks, bubbles) and clicks anywhere else fall straight through to the
## windows behind (app/click_through.gd).
##
## This script is the composition root: it creates the parts, connects them,
## and runs the ones that aren't nodes each frame. It holds no game logic.
##
##   slime/slime.gd           the slime (and its parts, in slime/)
##   world/pantry.gd, fx.gd   snacks, and particles
##   app/hand.gd              mouse: petting, poking, dragging, throwing
##   app/context_menu.gd      the right-click menu
##   app/slime_effects.gd     the slime's signals -> particles
##   app/settings.gd, save_store.gd   choices, and saving between runs

## Set to a Vector2 to fake the cursor position (for testing); null = real cursor.
var cursor_override: Variant = null

var settings := Settings.new()
var store := SaveStore.new()
var desktop: DesktopWindow
var click_through: ClickThrough
var hand: Hand
var menu: ContextMenu
var camera: Camera3D
var pantry: Pantry
var slime: Slime
var fx: Fx
var effects: SlimeEffects

var _save_t := 0.0
var _first_run := false


func _ready() -> void:
	get_tree().auto_accept_quit = false  # Save before quitting.
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.near = 10.0
	camera.far = 4000.0
	desktop = DesktopWindow.new(get_window(), camera, settings)
	add_child(camera)
	camera.current = true

	# Children update in this order every frame: snacks, slime, particles.
	pantry = Pantry.new()
	pantry.name = "Food"
	add_child(pantry)
	slime = Slime.new()
	slime.name = "Slime"
	add_child(slime)
	fx = Fx.new()
	fx.name = "Fx"
	add_child(fx)
	slime.pantry = pantry
	effects = SlimeEffects.new(slime, fx)

	hand = Hand.new(slime, pantry, fx, _read_cursor)
	hand.touched.connect(slime.interacted)
	hand.menu_requested.connect(_open_menu)

	desktop.world_changed.connect(_apply_world)
	var x_frac := _load()
	desktop.open()
	hand.reset()
	slime.place(Vector2(desktop.world.size.x * x_frac, desktop.world.end.y))

	menu = ContextMenu.new(desktop.ui_scale)
	_connect_menu()
	add_child(menu)
	if _first_run:
		slime.say("Hi! Drag me, pet me,\nright-click me for snacks!", 8.0)

	click_through = ClickThrough.new(get_window(), [slime, pantry, fx], hand.is_dragging)
	hand.drag_started.connect(click_through.take_whole_window)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit()


func quit() -> void:
	_save()
	get_tree().quit()


func _process(delta: float) -> void:
	hand.sense(delta)
	hand.update(delta)
	_save_t += delta
	if _save_t > 30.0:
		_save()
	desktop.poll(delta)


func _unhandled_input(event: InputEvent) -> void:
	hand.handle(event)


func _read_cursor() -> Vector2:
	if cursor_override != null:
		return cursor_override
	return desktop.cursor()


## The screen or the chosen size changed: tell everyone.
func _apply_world() -> void:
	var world := desktop.world
	var size := desktop.ui_scale * settings.size_mult()
	slime.world = world
	slime.ui = desktop.ui_scale
	slime.base_px = size
	fx.world = world
	fx.ui = size
	pantry.set_world(world, size)
	hand.ui_scale = desktop.ui_scale
	slime.keep_inside()


# ---------------------------------------------------------------- Menu


func _connect_menu() -> void:
	menu.feed_chosen.connect(feed)
	menu.pet_chosen.connect(slime.pet)
	menu.nap_chosen.connect(slime.toggle_sleep)
	menu.color_chosen.connect(slime.set_color)
	menu.size_chosen.connect(_set_size)
	menu.on_top_toggled.connect(func() -> void: desktop.set_on_top(not settings.on_top))
	menu.next_screen_chosen.connect(_next_screen)
	menu.quit_chosen.connect(quit)
	menu.used.connect(_on_menu_used)


func _open_menu(at: Vector2) -> void:
	menu.open(at, slime.is_asleep(), settings.on_top, desktop.screen_count(), slime.color_index, settings.size_choice, slime.body_color())


func _on_menu_used() -> void:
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


func _next_screen() -> void:
	pantry.clear()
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
