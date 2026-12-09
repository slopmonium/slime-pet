class_name ContextMenu
extends PopupMenu
## The right-click menu. It only reports what was picked (signals); main.gd
## decides what that does.

signal feed_chosen(kind: int)
signal pet_chosen
signal nap_chosen
signal color_chosen(index: int)
signal size_chosen(index: int)
signal on_top_toggled
signal next_screen_chosen
signal quit_chosen
signal used  # After any choice but Quit.

# Every item gets its own id. (Items added without one, like separators,
# get their index as id, which could clash with these.)
enum { ID_PET = 1, ID_NAP, ID_ON_TOP, ID_NEXT_SCREEN, ID_QUIT, ID_FEED = 100, ID_COLOR = 200, ID_SIZE = 300, ID_OTHER = 900 }

var _feed := PopupMenu.new()
var _color := PopupMenu.new()
var _size := PopupMenu.new()


func _init(ui_scale: float) -> void:
	for i in Food.NAMES.size():
		_feed.add_item(Food.NAMES[i], ID_FEED + i)
	for i in Slime.COLOR_NAMES.size():
		_color.add_radio_check_item(Slime.COLOR_NAMES[i], ID_COLOR + i)
	for i in Settings.SIZE_NAMES.size():
		_size.add_radio_check_item(Settings.SIZE_NAMES[i], ID_SIZE + i)
	add_submenu_node_item("Feed", _feed, ID_OTHER + 1)
	add_item("Pet", ID_PET)
	add_item("Nap", ID_NAP)
	add_separator("", ID_OTHER + 2)
	add_submenu_node_item("Color", _color, ID_OTHER + 3)
	add_submenu_node_item("Size", _size, ID_OTHER + 4)
	add_check_item("Always on top", ID_ON_TOP)
	add_item("Move to next screen", ID_NEXT_SCREEN)
	add_separator("", ID_OTHER + 5)
	add_item("Quit", ID_QUIT)
	for m: PopupMenu in [self, _feed, _color, _size]:
		m.id_pressed.connect(_on_id)
	theme = _make_theme(ui_scale)


## Shows the menu at `at`, up to date: Nap or Wake up, the ticks, and the
## highlight in the slime's colour.
func open(at: Vector2, asleep: bool, on_top: bool, screens: int, color_index: int, size_choice: int, accent: Color) -> void:
	set_item_text(get_item_index(ID_NAP), "Wake up" if asleep else "Nap")
	set_item_checked(get_item_index(ID_ON_TOP), on_top)
	set_item_disabled(get_item_index(ID_NEXT_SCREEN), screens < 2)
	for i in _color.item_count:
		_color.set_item_checked(i, i == color_index)
	for i in _size.item_count:
		_size.set_item_checked(i, i == size_choice)
	var hover := theme.get_stylebox("hover", "PopupMenu") as StyleBoxFlat
	hover.bg_color = Color(accent, 0.35)
	reset_size()
	popup_on_parent(Rect2i(Vector2i(at), Vector2i.ZERO))


func _on_id(id: int) -> void:
	if id >= ID_OTHER:
		return
	if id >= ID_SIZE:
		size_chosen.emit(id - ID_SIZE)
	elif id >= ID_COLOR:
		color_chosen.emit(id - ID_COLOR)
	elif id >= ID_FEED:
		feed_chosen.emit(id - ID_FEED)
	else:
		match id:
			ID_PET:
				pet_chosen.emit()
			ID_NAP:
				nap_chosen.emit()
			ID_ON_TOP:
				on_top_toggled.emit()
			ID_NEXT_SCREEN:
				next_screen_chosen.emit()
			ID_QUIT:
				quit_chosen.emit()
				return
	used.emit()


static func _make_theme(u: float) -> Theme:
	var th := Theme.new()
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
