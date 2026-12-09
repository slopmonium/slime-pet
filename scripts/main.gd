extends Node2D
## Slime Buddy: a desktop pet.
##
## How it works: the game window is borderless, transparent, always on top and
## covers the usable area of one screen (everything except the taskbar/dock).
## Every frame we give the OS a polygon around the things that are actually
## there (the slime, snacks, bubbles) via Window.mouse_passthrough_polygon.
## Clicks anywhere else fall straight through to the windows behind.
##
## The slime itself is 3D, seen through an orthographic camera set up so that
## one 3D unit is one window pixel (with y flipped: 3D y points up). Snacks,
## particles and speech bubbles are 2D and draw on top.

const Slime := preload("res://scripts/slime.gd")
const Food := preload("res://scripts/food.gd")
const Fx := preload("res://scripts/fx.gd")
const Passthrough := preload("res://scripts/passthrough.gd")

const SAVE_PATH := "user://slime_buddy.cfg"
const SIZE_NAMES: PackedStringArray = ["Small", "Normal", "Big"]
const SIZE_MULTS: PackedFloat32Array = [0.75, 1.0, 1.35]
const DRAG_START := 6.0  # Pixels the mouse must move before a press becomes a drag.
const RUB_PER_PET := 150.0  # Pixels of rubbing per pet.

# Every menu item gets its own id. (Items added without one, like separators,
# get their index as id, which could clash with these.)
enum { ID_PET = 1, ID_NAP, ID_ON_TOP, ID_NEXT_SCREEN, ID_QUIT, ID_FEED = 100, ID_COLOR = 200, ID_SIZE = 300, ID_OTHER = 900 }

## Set to a Vector2 to fake the cursor position (for testing); null = real cursor.
var cursor_override: Variant = null

var world := Rect2()
var ui_scale := 1.0
var size_choice := 1
var screen_index := -1
var on_top := true

var slime: Slime
var fx: Fx
var camera: Camera3D
var food_layer: Node2D
var menu: PopupMenu
var feed_menu: PopupMenu
var color_menu: PopupMenu
var size_menu: PopupMenu

var mouse := Vector2.ZERO
var mouse_vel := Vector2.ZERO
var dragging: Variant = null  # The slime or a Food while the mouse holds it.

var _mouse_prev := Vector2.ZERO
var _press_pos := Vector2.ZERO
var _press_on_slime := false
var _rub := 0.0
var _hover_t := 0.0
var _last_poly := PackedVector2Array()
var _full_window_input := false
var _save_t := 0.0
var _screen_t := 0.0
var _usable := Rect2i()
var _first_run := false


func _ready() -> void:
	var win := get_window()
	win.borderless = true
	win.transparent = true
	get_viewport().transparent_bg = true
	get_tree().auto_accept_quit = false  # Save before quitting.

	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.near = 10.0
	camera.far = 4000.0
	add_child(camera)
	camera.current = true

	food_layer = Node2D.new()
	food_layer.name = "Food"
	add_child(food_layer)
	slime = Slime.new()
	slime.name = "Slime"
	add_child(slime)
	fx = Fx.new()
	fx.name = "Fx"
	add_child(fx)
	slime.fx = fx

	var x_frac := _load()
	if screen_index < 0 or screen_index >= DisplayServer.get_screen_count():
		screen_index = win.current_screen
	_fit_to_screen()
	win.always_on_top = on_top
	mouse = _read_mouse()
	_mouse_prev = mouse
	slime.place(Vector2(world.size.x * x_frac, world.end.y))
	_build_menu()
	if _first_run:
		slime.say("Hi! Drag me, pet me,\nright-click me for snacks!", 8.0)
	# Update the click-through shape once everything has moved this frame.
	RenderingServer.frame_pre_draw.connect(_update_passthrough)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit()


func quit() -> void:
	_save()
	get_tree().quit()


func _process(delta: float) -> void:
	_mouse_prev = mouse
	mouse = _read_mouse()
	var v := (mouse - _mouse_prev) / maxf(delta, 0.001)
	mouse_vel = mouse_vel.lerp(v, clampf(delta * 20.0, 0.0, 1.0))
	slime.cursor = mouse
	slime.foods = food_layer.get_children()
	_update_drag(delta)
	_update_hover(delta)

	_save_t += delta
	if _save_t > 30.0:
		_save()
	_screen_t += delta
	if _screen_t > 2.0:
		_screen_t = 0.0
		_check_screen()


## The cursor in window coordinates, even when it's over other apps.
func _read_mouse() -> Vector2:
	if cursor_override != null:
		return cursor_override
	return Vector2(DisplayServer.mouse_get_position() - get_window().position)


# ---------------------------------------------------------------- Screen


func _fit_to_screen() -> void:
	var win := get_window()
	_usable = DisplayServer.screen_get_usable_rect(screen_index)
	var full := Rect2i(DisplayServer.screen_get_position(screen_index), DisplayServer.screen_get_size(screen_index))
	var r := _usable
	if r.size.x < 200 or r.size.y < 200:
		r = full
	if r.size.x < 200 or r.size.y < 200:
		r = Rect2i(0, 0, 1280, 720)  # No real screen (e.g. headless).
	if r.size == full.size:
		# A borderless window exactly the size of the screen can be treated as
		# "fullscreen" by the OS or GPU driver, which may turn off transparency.
		r.size.y -= 1
	win.position = r.position
	win.size = r.size
	world = Rect2(Vector2.ZERO, Vector2(r.size))
	camera.size = world.size.y
	camera.position = Vector3(world.size.x * 0.5, -world.size.y * 0.5, 1500.0)
	ui_scale = _detect_ui_scale()
	_apply_world()


func _detect_ui_scale() -> float:
	var s := DisplayServer.screen_get_scale(screen_index)  # 2 on Retina Macs, 1 elsewhere.
	if OS.get_name() != "macOS":
		var dpi := DisplayServer.screen_get_dpi(screen_index)
		if dpi > 0:
			s = maxf(s, dpi / 96.0)
	return clampf(snappedf(s, 0.25), 1.0, 3.0)


func _apply_world() -> void:
	var s := ui_scale * SIZE_MULTS[size_choice]
	slime.world = world
	slime.ui = ui_scale
	slime.base_px = s
	fx.world = world
	fx.ui = s
	for f: Food in food_layer.get_children():
		f.world = world
		f.ui = s
	slime.keep_inside()


func _check_screen() -> void:
	if screen_index >= DisplayServer.get_screen_count():
		screen_index = 0
		_fit_to_screen()
	elif DisplayServer.screen_get_usable_rect(screen_index) != _usable:
		_fit_to_screen()


func _next_screen() -> void:
	screen_index = (screen_index + 1) % DisplayServer.get_screen_count()
	for f in food_layer.get_children():
		f.queue_free()
	_fit_to_screen()
	slime.place(Vector2(world.size.x * 0.5, world.end.y - 300.0 * ui_scale))


# ---------------------------------------------------------------- Mouse


func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_on_left_press(mb.position)
			else:
				_on_left_release(mb.position)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_open_menu(mb.position)
		return
	var mm := event as InputEventMouseMotion
	if mm and _press_on_slime and dragging == null:
		if mm.position.distance_to(_press_pos) > DRAG_START * ui_scale:
			_begin_drag(slime, _press_pos)


func _on_left_press(p: Vector2) -> void:
	_press_pos = p
	_press_on_slime = false
	if fx.pop_at(p):
		return
	var f := _food_at(p)
	if f:
		_begin_drag(f, p)
	elif slime.hit(p):
		_press_on_slime = true
		slime.press(p)


func _on_left_release(p: Vector2) -> void:
	if dragging != null:
		_end_drag()
	elif _press_on_slime and slime.hit(p):
		slime.poke()
	_press_on_slime = false


func _food_at(p: Vector2) -> Food:
	var items := food_layer.get_children()
	items.reverse()
	for f: Food in items:
		if not f.eaten and f.position.distance_to(p) <= f.radius * 1.3 + 6.0 * ui_scale:
			return f
	return null


func _begin_drag(obj: Node2D, at: Vector2) -> void:
	dragging = obj
	_press_on_slime = false
	obj.grab(at)
	_set_full_window_input()


func _update_drag(delta: float) -> void:
	if dragging == null:
		return
	if not is_instance_valid(dragging) or dragging.is_queued_for_deletion():
		dragging = null  # The snack got eaten out of your hand.
		return
	dragging.drag_to(mouse, mouse_vel, delta)


func _end_drag() -> void:
	if is_instance_valid(dragging):
		dragging.release(mouse_vel)
	dragging = null


func _update_hover(delta: float) -> void:
	var over := dragging == null and slime.hit(mouse)
	slime.hovered = over
	if over:
		_hover_t += delta
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			if mouse != _mouse_prev:
				slime.stroke(mouse, mouse_vel)  # The jelly ripples under the cursor.
			_rub += mouse.distance_to(_mouse_prev)  # Rub the slime to pet it.
			if _rub > RUB_PER_PET * ui_scale:
				_rub = 0.0
				slime.pet()
	else:
		_hover_t = 0.0
		_rub = maxf(0.0, _rub - delta * 300.0)
	slime.show_stats = over and _hover_t > 0.6


# ---------------------------------------------------------------- Click-through


func _update_passthrough() -> void:
	if dragging != null:
		_set_full_window_input()
		return
	var regions: Array[PackedVector2Array] = []
	slime.collect_regions(regions)
	for f: Food in food_layer.get_children():
		f.collect_regions(regions)
	fx.collect_regions(regions)
	var poly := Passthrough.combine(regions)
	if poly.size() < 3:
		# An empty polygon would make the whole window catch the mouse.
		poly = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)])
	if _full_window_input or poly != _last_poly:
		get_window().mouse_passthrough_polygon = poly
		_last_poly = poly
		_full_window_input = false


## While dragging, the whole window takes the mouse so a fast flick can't
## slip outside the shape and drop what you're holding.
func _set_full_window_input() -> void:
	if not _full_window_input:
		get_window().mouse_passthrough_polygon = PackedVector2Array()
		_full_window_input = true


# ---------------------------------------------------------------- Feeding


func spawn_food(kind: int) -> void:
	var f := Food.new()
	f.kind = kind
	f.world = world
	f.ui = ui_scale * SIZE_MULTS[size_choice]
	var side := -1.0 if randf() < 0.5 else 1.0
	var dist := randf_range(130.0, 300.0) * f.ui
	var x := slime.position.x + side * dist
	if x < 50.0 * f.ui or x > world.size.x - 50.0 * f.ui:
		x = slime.position.x - side * dist
	x = clampf(x, 30.0 * f.ui, world.size.x - 30.0 * f.ui)
	f.position = Vector2(x, maxf(40.0, world.end.y - 380.0 * f.ui))
	f.vel = Vector2(randf_range(-60.0, 60.0), -150.0)
	f.spin = randf_range(-4.0, 4.0)
	food_layer.add_child(f)
	fx.sparkles(f.position, 6)
	slime.notice(f)


# ---------------------------------------------------------------- Menu


func _build_menu() -> void:
	menu = PopupMenu.new()
	feed_menu = PopupMenu.new()
	color_menu = PopupMenu.new()
	size_menu = PopupMenu.new()
	for i in Food.NAMES.size():
		feed_menu.add_item(Food.NAMES[i], ID_FEED + i)
	for i in Slime.COLOR_NAMES.size():
		color_menu.add_radio_check_item(Slime.COLOR_NAMES[i], ID_COLOR + i)
	for i in SIZE_NAMES.size():
		size_menu.add_radio_check_item(SIZE_NAMES[i], ID_SIZE + i)
	menu.add_submenu_node_item("Feed", feed_menu, ID_OTHER + 1)
	menu.add_item("Pet", ID_PET)
	menu.add_item("Nap", ID_NAP)
	menu.add_separator("", ID_OTHER + 2)
	menu.add_submenu_node_item("Color", color_menu, ID_OTHER + 3)
	menu.add_submenu_node_item("Size", size_menu, ID_OTHER + 4)
	menu.add_check_item("Always on top", ID_ON_TOP)
	menu.add_item("Move to next screen", ID_NEXT_SCREEN)
	menu.add_separator("", ID_OTHER + 5)
	menu.add_item("Quit", ID_QUIT)
	for m: PopupMenu in [menu, feed_menu, color_menu, size_menu]:
		m.id_pressed.connect(_on_menu_id)
	menu.theme = _make_menu_theme()
	add_child(menu)


func _make_menu_theme() -> Theme:
	var th := Theme.new()
	var u := ui_scale
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(1.0, 0.98, 0.95)
	panel.border_color = Color(0.82, 0.77, 0.88)
	panel.set_border_width_all(1)
	panel.set_content_margin_all(6.0 * u)
	th.set_stylebox("panel", "PopupMenu", panel)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(0.37, 0.84, 0.63, 0.35)
	hover.set_corner_radius_all(int(6.0 * u))
	th.set_stylebox("hover", "PopupMenu", hover)
	var sep := StyleBoxLine.new()
	sep.color = Color(0.82, 0.77, 0.88)
	sep.grow_begin = -6.0 * u
	sep.grow_end = -6.0 * u
	th.set_stylebox("separator", "PopupMenu", sep)
	th.set_color("font_color", "PopupMenu", Color(0.3, 0.24, 0.38))
	th.set_color("font_hover_color", "PopupMenu", Color(0.17, 0.12, 0.24))
	th.set_color("font_disabled_color", "PopupMenu", Color(0.3, 0.24, 0.38, 0.4))
	th.set_font_size("font_size", "PopupMenu", int(15.0 * u))
	th.set_constant("v_separation", "PopupMenu", int(8.0 * u))
	th.set_constant("item_start_padding", "PopupMenu", int(8.0 * u))
	th.set_constant("item_end_padding", "PopupMenu", int(10.0 * u))
	return th


func _open_menu(at: Vector2) -> void:
	var sleeping := slime.state == Slime.State.SLEEP
	menu.set_item_text(menu.get_item_index(ID_NAP), "Wake up" if sleeping else "Nap")
	menu.set_item_checked(menu.get_item_index(ID_ON_TOP), on_top)
	menu.set_item_disabled(menu.get_item_index(ID_NEXT_SCREEN), DisplayServer.get_screen_count() < 2)
	for i in color_menu.item_count:
		color_menu.set_item_checked(i, i == slime.color_index)
	for i in size_menu.item_count:
		size_menu.set_item_checked(i, i == size_choice)
	var hover := menu.theme.get_stylebox("hover", "PopupMenu") as StyleBoxFlat
	hover.bg_color = Color(slime.body_color(), 0.35)
	menu.reset_size()
	menu.popup_on_parent(Rect2i(Vector2i(at), Vector2i.ZERO))


func _on_menu_id(id: int) -> void:
	if id >= ID_OTHER:
		return
	if id >= ID_SIZE:
		size_choice = clampi(id - ID_SIZE, 0, SIZE_MULTS.size() - 1)
		_apply_world()
	elif id >= ID_COLOR:
		slime.set_color(id - ID_COLOR)
	elif id >= ID_FEED:
		spawn_food(id - ID_FEED)
	else:
		match id:
			ID_PET:
				slime.pet()
			ID_NAP:
				slime.toggle_sleep()
			ID_ON_TOP:
				on_top = not on_top
				get_window().always_on_top = on_top
			ID_NEXT_SCREEN:
				_next_screen()
			ID_QUIT:
				quit()
				return
	_save()


# ---------------------------------------------------------------- Saving


func _save() -> void:
	_save_t = 0.0
	var cfg := ConfigFile.new()
	slime.save_to(cfg)
	cfg.set_value("pet", "x", slime.position.x / maxf(world.size.x, 1.0))
	cfg.set_value("pet", "last_seen", Time.get_unix_time_from_system())
	cfg.set_value("settings", "size", size_choice)
	cfg.set_value("settings", "on_top", on_top)
	cfg.set_value("settings", "screen", screen_index)
	cfg.save(SAVE_PATH)


## Loads the save file. Returns where along the screen the slime was (0-1).
func _load() -> float:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		_first_run = true
		return randf_range(0.55, 0.85)
	size_choice = clampi(int(cfg.get_value("settings", "size", 1)), 0, SIZE_MULTS.size() - 1)
	on_top = bool(cfg.get_value("settings", "on_top", true))
	screen_index = int(cfg.get_value("settings", "screen", -1))
	slime.load_from(cfg)
	var now := Time.get_unix_time_from_system()
	slime.time_away(now - float(cfg.get_value("pet", "last_seen", now)))
	return clampf(float(cfg.get_value("pet", "x", 0.7)), 0.05, 0.95)
