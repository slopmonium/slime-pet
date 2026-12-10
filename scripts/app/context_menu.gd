class_name ContextMenu
extends PopupMenu
## The right-click menu. It only reports what was picked (signals); main.gd
## decides what that does.
##
## It's drawn at the monitor's UI scale (fonts, spacing, and its icons, which
## are vector drawings rendered at that scale), in the light or dark palette.

signal feed_chosen(kind: int)
signal play_chosen(activity_name: String)
signal pet_chosen
signal nap_chosen
signal color_chosen(index: int)
signal hat_shop_chosen
signal size_chosen(index: int)
signal theme_chosen(index: int)
signal quality_chosen(index: int)
signal on_top_toggled
signal next_screen_chosen
signal quit_chosen
signal used  # After any choice but Quit.

# Every item gets its own id. (Items added without one, like separators,
# get their index as id, which could clash with these.)
enum {
	ID_PET = 1, ID_NAP, ID_ON_TOP, ID_NEXT_SCREEN, ID_QUIT, ID_HAT_SHOP,
	ID_FEED = 100, ID_COLOR = 200, ID_SIZE = 300, ID_THEME = 400, ID_QUALITY = 500, ID_PLAY = 600, ID_OTHER = 900,
}

# The icons, drawn in a 16x16 box. INK and PAPER are replaced by colours.
const _ICONS := {
	"unchecked": '<rect x="2.75" y="2.75" width="10.5" height="10.5" rx="3" fill="none" stroke="INK" stroke-width="1.5"/>',
	"checked": '<rect x="2" y="2" width="12" height="12" rx="3.5" fill="INK"/><path d="M4.9 8.3l2.1 2.1 4.2-4.6" fill="none" stroke="PAPER" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>',
	"radio_unchecked": '<circle cx="8" cy="8" r="5.25" fill="none" stroke="INK" stroke-width="1.5"/>',
	"radio_checked": '<circle cx="8" cy="8" r="5.25" fill="none" stroke="INK" stroke-width="1.5"/><circle cx="8" cy="8" r="2.75" fill="INK"/>',
	"submenu": '<path d="M6.5 4l4 4-4 4" fill="none" stroke="INK" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/>',
	"submenu_mirrored": '<path d="M9.5 4l-4 4 4 4" fill="none" stroke="INK" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/>',
}

var _feed := PopupMenu.new()
var _play := PopupMenu.new()
var _color := PopupMenu.new()
var _size := PopupMenu.new()
var _theme := PopupMenu.new()
var _quality := PopupMenu.new()


func _init() -> void:
	for i in Food.NAMES.size():
		_feed.add_item(Food.NAMES[i], ID_FEED + i)
	var games := SlimeActivityCatalog.GAMES.keys()
	for i in games.size():
		_play.add_item(SlimeActivityCatalog.GAMES[games[i]], ID_PLAY + i)
	for i in Slime.COLOR_NAMES.size():
		_color.add_radio_check_item(Slime.COLOR_NAMES[i], ID_COLOR + i)
	for i in Settings.SIZE_NAMES.size():
		_size.add_radio_check_item(Settings.SIZE_NAMES[i], ID_SIZE + i)
	for i in Settings.LOOK_NAMES.size():
		_theme.add_radio_check_item(Settings.LOOK_NAMES[i], ID_THEME + i)
	for i in RenderQuality.NAMES.size():
		_quality.add_radio_check_item(RenderQuality.NAMES[i], ID_QUALITY + i)
	add_submenu_node_item("Feed", _feed, ID_OTHER + 1)
	add_submenu_node_item("Play", _play, ID_OTHER + 8)
	add_item("Pet", ID_PET)
	add_item("Nap", ID_NAP)
	add_separator("", ID_OTHER + 2)
	add_submenu_node_item("Color", _color, ID_OTHER + 3)
	add_item("Hat Shop…", ID_HAT_SHOP)
	add_submenu_node_item("Size", _size, ID_OTHER + 4)
	add_submenu_node_item("Theme", _theme, ID_OTHER + 6)
	add_submenu_node_item("Quality", _quality, ID_OTHER + 7)
	add_check_item("Always on top", ID_ON_TOP)
	add_item("Move to next screen", ID_NEXT_SCREEN)
	add_separator("", ID_OTHER + 5)
	add_item("Quit", ID_QUIT)
	for m in _menus():
		m.id_pressed.connect(_on_id)
	style(UiPalette.light(), 1.0)


## The web version: no Always on top, Move to next screen or Quit.
func drop_desktop_items() -> void:
	for id in [ID_ON_TOP, ID_NEXT_SCREEN, ID_OTHER + 5, ID_QUIT]:
		remove_item(get_item_index(id))


## Restyles the menu for a palette and UI scale.
func style(palette: UiPalette, ui_scale: float) -> void:
	var th := _make_theme(palette, ui_scale)
	for m in _menus():
		m.theme = th


## Shows the menu at `at`, up to date: Nap or Wake up, the ticks, and the
## highlight in the slime's colour.
func open(at: Vector2, asleep: bool, on_top: bool, screens: int, settings: Settings, color_index: int, accent: Color) -> void:
	set_item_text(get_item_index(ID_NAP), "Wake up" if asleep else "Nap")
	if get_item_index(ID_ON_TOP) >= 0:
		set_item_checked(get_item_index(ID_ON_TOP), on_top)
		set_item_disabled(get_item_index(ID_NEXT_SCREEN), screens < 2)
	_tick(_color, color_index)
	_tick(_size, settings.size_choice)
	_tick(_theme, settings.look)
	_tick(_quality, settings.quality)
	var hover := theme.get_stylebox("hover", "PopupMenu") as StyleBoxFlat
	hover.bg_color = Color(accent, 0.35)
	reset_size()
	popup_on_parent(Rect2i(Vector2i(at), Vector2i.ZERO))


func _menus() -> Array[PopupMenu]:
	return [self, _feed, _play, _color, _size, _theme, _quality]


static func _tick(menu: PopupMenu, chosen: int) -> void:
	for i in menu.item_count:
		menu.set_item_checked(i, i == chosen)


func _on_id(id: int) -> void:
	if id >= ID_OTHER:
		return
	if id >= ID_PLAY:
		play_chosen.emit(SlimeActivityCatalog.GAMES.keys()[id - ID_PLAY])
	elif id >= ID_QUALITY:
		quality_chosen.emit(id - ID_QUALITY)
	elif id >= ID_THEME:
		theme_chosen.emit(id - ID_THEME)
	elif id >= ID_SIZE:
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
			ID_HAT_SHOP:
				hat_shop_chosen.emit()
			ID_ON_TOP:
				on_top_toggled.emit()
			ID_NEXT_SCREEN:
				next_screen_chosen.emit()
			ID_QUIT:
				quit_chosen.emit()
				return
	used.emit()


static func _make_theme(p: UiPalette, u: float) -> Theme:
	var th := Theme.new()
	var panel := StyleBoxFlat.new()
	panel.bg_color = p.paper
	panel.border_color = p.rule
	panel.set_border_width_all(maxi(1, roundi(u)))
	panel.set_content_margin_all(6.0 * u)
	th.set_stylebox("panel", "PopupMenu", panel)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(0.37, 0.84, 0.63, 0.35)
	hover.set_corner_radius_all(int(6.0 * u))
	th.set_stylebox("hover", "PopupMenu", hover)
	var sep := StyleBoxLine.new()
	sep.color = p.rule
	sep.thickness = maxi(1, roundi(u))
	sep.grow_begin = -6.0 * u
	sep.grow_end = -6.0 * u
	th.set_stylebox("separator", "PopupMenu", sep)
	th.set_color("font_color", "PopupMenu", p.ink)
	th.set_color("font_hover_color", "PopupMenu", p.ink_strong)
	th.set_color("font_disabled_color", "PopupMenu", Color(p.ink, 0.4))
	th.set_font_size("font_size", "PopupMenu", int(15.0 * u))
	th.set_constant("v_separation", "PopupMenu", int(8.0 * u))
	th.set_constant("h_separation", "PopupMenu", int(6.0 * u))
	th.set_constant("item_start_padding", "PopupMenu", int(8.0 * u))
	th.set_constant("item_end_padding", "PopupMenu", int(10.0 * u))
	for icon_name: String in _ICONS:
		th.set_icon(icon_name, "PopupMenu", _icon(_ICONS[icon_name], p, u, 1.0))
		if icon_name.contains("checked"):
			th.set_icon(icon_name + "_disabled", "PopupMenu", _icon(_ICONS[icon_name], p, u, 0.4))
	return th


## Renders an icon (see _ICONS) at UI scale `u`, so it's sharp at any scale.
static func _icon(shape: String, p: UiPalette, u: float, alpha: float) -> ImageTexture:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16"><g opacity="%s">%s</g></svg>' % [
		alpha, shape.replace("INK", "#" + p.ink.to_html(false)).replace("PAPER", "#" + p.paper.to_html(false))]
	var img := Image.new()
	img.load_svg_from_string(svg, u)
	return ImageTexture.create_from_image(img)
