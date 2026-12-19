class_name SlimeMenu
extends Node2D
## The right-click menu: the slime's thought bubble. It pops up over the
## slime's head, shaped like a slime itself (a gentle dome on top, with a
## faint face in it), with little bubbles trailing down to its head. It
## shows one page at a time and swaps in place:
##
##   What shall we do?  its stats; Feed >, Play >, Clean up, Nap (or Wake up), Style >, Settings >
##   Snack time!        the snacks, each with what it does
##   Let's play...      a search box; its four favorite games and Surprise
##                      me!; then every game A-Z in a short scrolling list,
##                      with the stars it has earned at each. Typing
##                      searches (Enter plays the highlighted game)
##   Looking good!      its colours, hats and the scarves it has knitted
##                      (it keeps them on as you try them)
##   Settings           size, theme, quality; 3D extras, on top, next screen, quit
##
## Reopened within a minute, it's on the page you were on last; after that,
## back on the first. Click outside it, right-click or press Escape to close
## it. A button you click squashes and springs back before it does anything. It only reports what was picked (signals);
## main.gd decides what that does. `hover_changed` says what you're pointing
## at, so the slime can react.
##
## It's drawn in the app's own window, at the monitor's UI scale, in the
## light or dark palette, in the slime's colour. While it's open the window
## takes the whole mouse (main.gd), so a click anywhere closes it.

signal feed_chosen(kind: int)
signal play_chosen(activity_name: String)
signal clean_up_chosen  # Put all the toys away and stop what it's doing.
signal nap_chosen
signal color_chosen(index: int)
signal hat_chosen(id: String)
signal scarf_chosen(id: String)  # "" for none.
signal size_chosen(index: int)
signal theme_chosen(index: int)
signal quality_chosen(index: int)
signal on_top_toggled
signal extras_3d_toggled
signal sound_toggled
signal next_screen_chosen
signal quit_chosen
signal back_chosen  # Back to the first page (the slime shakes its head).
signal used  # After any choice but Quit.
signal name_chosen(id: String, new_name: String)  # Typed a new name for your slime `id` (cleaned, not empty).
signal switch_chosen(id: String)  # Bring out your slime `id` instead.
signal adopt_chosen  # Adopt a new slime (it comes out).
signal bye_chosen(id: String)  # Say goodbye to your slime `id` for good.
signal invite_chosen(id: String)  # Invite your slime `id` over to visit.
signal send_home_chosen(id: String)  # The visitor, your slime `id`, goes home.
## You're pointing at something: what ("snack", "game", "nap", "clean",
## "color", "hat", or "" for nothing in particular) and where.
signal hover_changed(what: StringName, at: Vector2)

enum Page { MAIN, FEED, PLAY, STYLE, SETTINGS, SLIMES, VISITOR }
enum Kind { CHIP, SWATCH, HAT, SEGMENTS, TOGGLE, BACK, STATS, SEARCH, FAV, ROW }

const TITLES := ["What shall we do?", "Snack time!", "Let's play…", "Looking good!", "Settings", "Your slimes", "%s is visiting"]
const FOOD_HINTS: PackedStringArray = ["Filling", "Filling, and happy", "Sugar rush!", "A new color", "Turns it into a cube", "Turns it into a cat"]
const FOOD_ICONS: PackedStringArray = ["apple", "cookie", "candy", "berry", "sugar", "kitty"]
const THEME_NAMES: PackedStringArray = ["Auto", "Light", "Dark"]

# Sizes, in pixels at UI scale 1.
const PAD := 16.0  # Inside the bubble, round its contents.
const GAP := 9.0  # Between buttons.
const RADIUS := 26.0  # The bubble's corners.
const BULGE := 30.0  # How far its dome rises above the corners.
const HEADER := 30.0
const OUTLINE := 3.0
const MARGIN := 8.0  # Kept clear round it, on screen.
const POP_TIME := 0.3
const CLOSE_TIME := 0.12
const CLICK_TIME := 0.11  # A clicked button springs back for this long before it acts.
const STATS_H := 68.0  # The stats panel on the first page.
const BYE_WAIT := 2.0  # Seconds before Goodbye can be pressed.
const REMEMBER := 60.0  # Seconds closed before it forgets its page.
# The Play page.
const FAVORITES := 4  # Big buttons for its favorite games.
const LIST_ROWS := 6  # Rows of the A-Z list shown at once (it scrolls).
const ROW_H := 30.0  # Each row's height,
const ROW_GAP := 2.0  # and the gap between rows.
const SEARCH_MAX := 24  # Letters you can type.
const SLIME_ROW_H := 50.0  # A slime in the Slimes page's list,
const SLIME_ROWS := 4  # and how many show at once (it scrolls).

## On the desktop (not in a browser): Settings has Always on top, Move to
## next screen and Quit.
var desktop := true
## Your slimes, for the Slimes page (the app sets it).
var roster: SlimeRoster
## The slime visiting, and its roster id (main.gd keeps these up to date).
var guest: Slime = null
var guest_id := ""

var _slime: Slime
var _settings: Settings
var _palette := UiPalette.light()
var _ui := 1.0
var _u := 1.0  # Pixels per unit: the UI scale, shrunk if it wouldn't fit.
var _screens := 1
var _page := Page.MAIN
var _items: Array[Item] = []
var _box := Rect2()  # The bubble's body (below the dome), window pixels.
var _shown := Rect2()  # The body as drawn: it eases to _box when the page changes.
var _side := 1.0  # Which side of the slime's head it leans to.
var _pop := 0.0  # Opening, 0-1.
var _closing := false
var _swap := 1.0  # A new page fading in, 0-1.
var _hover: Item = null
var _hover_part := -1
var _pressed: Item = null
var _pressed_part := -1
var _press_k := 0.0  # How far the pressed button has squashed, 0-1.
var _bounce: Item = null  # The button just clicked, springing back.
var _bounce_t := 1.0  # Seconds since.
var _pending: Item = null  # What it does once it has sprung back.
var _pending_part := -1
var _pending_t := 0.0
var _last_page := Page.MAIN
var _closed_for := 999.0  # Seconds since it last closed.
# How the contents are drawn this frame (_draw()): the bubble's pop, and the
# contents shrunk to fit the bubble while it changes size.
var _xf_off := Vector2.ZERO
var _xf_grow := 1.0
var _c_origin := Vector2.ZERO
var _c_scale := 1.0
var _pointer := Vector2(-99999, -99999)
var _blink := 3.0
var _time := 0.0
var _hats: Array[HatDesign] = []
var _showcase := HatShowcase.new()
var _hat_grid := Rect2()  # Where the hat pictures go, local to the body.
var _box_style := StyleBoxFlat.new()
# The Play page: what you've typed, which match Enter plays, the A-Z list's
# scroll (rows; shown easing to where it's going), its window (local to the
# body) and scroll bar.
var _query := ""
var _sel := 0
var _scroll := 0.0
var _scroll_to := 0
var _list_view := Rect2()
var _list_rows := 0  # Rows in the list.
var _bar := Rect2()
# Dragging the list (with a finger or the mouse) or its scroll bar's thumb:
# what's being dragged, where the press started, the scroll then, and how
# fast it's moving (rows a second, for a fling when you let go).
enum Drag { NONE, MAYBE, LIST, BAR }
var _drag := Drag.NONE
var _drag_y := 0.0
var _drag_from := 0.0
var _drag_vel := 0.0
# Renaming it (tap its name in the stats): the text is typed into a hidden
# LineEdit, so a phone's keyboard comes up and pasting works; the menu draws
# the field itself.
var _naming := false
var _naming_id := ""  # Which slime's.
var _name_input := LineEdit.new()
# In a phone's browser: the page's text box, which brings the phone's keyboard
# up for the name and the search (null anywhere else), and whether you're
# typing a search with it.
var _keys := WebKeys.make()
var _keys_search := false
# The Slimes page: the slime picked in the list (its buttons are below it),
# whether you're being asked to confirm an adoption or a goodbye (and how long
# the goodbye question has been up), and which rows have their pictures drawn
# (from, and what they showed).
var _picked := ""
var _confirm_adopt := false
var _confirm_bye := false
var _confirm_t := 0.0
var _preview_from := -1
var _preview_key := ""


## A button, or a row of them, on a page.
class Item:
	var kind := Kind.CHIP
	var act := &""  # What clicking it does (see _do()).
	var arg: Variant = null
	var icon := ""
	var label := ""
	var hint := ""  # A second, smaller line.
	var more := false  # Opens a page (an arrow on it).
	var stars := 0
	var on := false  # Ticked, or the current choice.
	var off := false  # Can't be used now.
	var color := Color.WHITE
	var options := PackedStringArray()  # Kind.SEGMENTS
	var react := &""  # What the slime makes of it (hover_changed).
	var rect := Rect2()  # Local to the body's top left.
	var parts: Array[Rect2] = []  # Kind.SEGMENTS: each option.
	var design: HatDesign = null  # Kind.HAT: what its picture shows (none: a bare head).
	var home := Rect2()  # Kind.ROW: where it is in the list, unscrolled.
	var row := 0  # Kind.ROW: which row of the list.


func _init(slime: Slime, settings: Settings) -> void:
	_slime = slime
	_settings = settings
	visible = false
	z_index = 100
	_hats.append(null)  # No hat.
	_hats.append_array(HatCatalog.all())
	_showcase.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_showcase)
	var n := _name_input
	n.max_length = SlimeNames.MAX
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.self_modulate = Color(1, 1, 1, 0)  # Unseen, but it must be visible to take keys.
	n.context_menu_enabled = false
	n.shortcut_keys_enabled = true
	n.size = Vector2(1, 1)
	n.text_submitted.connect(func(_t: String) -> void: _finish_naming(true))
	n.editing_toggled.connect(func(on: bool) -> void:
		if not on and _naming:
			_finish_naming(true))  # It lost the keyboard some other way.
	add_child(n)
	if _keys != null:
		n.virtual_keyboard_enabled = false  # The page's own box brings it up.
		_keys.changed.connect(_keys_changed)
		_keys.submitted.connect(_keys_submitted)
		_keys.cancelled.connect(_keys_cancelled)
		_keys.closed.connect(_keys_closed)


## Restyles it for a palette and UI scale.
func style(palette: UiPalette, ui_scale: float) -> void:
	_palette = palette
	_ui = ui_scale
	if visible and not _closing:
		_relayout(false)


## Opens it over the slime: on the page you were on last if it's been closed
## less than a minute, else on the first. `visitor`: the visitor's card
## instead, over the visitor (its stats, and Send home).
func open(screens: int, visitor := false) -> void:
	_screens = screens
	_finish_naming(false)
	_stop_search_keys()
	_page = _last_page if _closed_for < REMEMBER else Page.MAIN
	if visitor and guest != null:
		_page = Page.VISITOR
	_clear_search()
	_closing = false
	_pending = null
	_bounce = null
	_press_k = 0.0
	_pop = 0.0
	_swap = 1.0
	_hover = null
	_pressed = null
	_drag = Drag.NONE
	_confirm_adopt = false
	_confirm_bye = false
	visible = true
	_relayout(true)


## The slime this page is about: the visitor on its card, else yours.
func _who() -> Slime:
	return guest if _page == Page.VISITOR and guest != null else _slime


## Whether it's open on the visitor's card.
func is_visitor_card() -> bool:
	return visible and _page == Page.VISITOR


func close() -> void:
	_finish_naming(true)
	_stop_search_keys()
	if visible and not _closing:
		_closing = true
		_pressed = null
		_set_hover(null, -1)


func is_open() -> bool:
	return visible and not _closing


## Whether it's on screen (opening, open or closing).
func is_busy() -> bool:
	return visible


## Every frame: where the pointer is (window pixels; far away if there's
## none), then it animates.
func tick(delta: float, pointer: Vector2) -> void:
	if not visible:
		_closed_for += delta
		_aim_keys()
		return
	_time += delta
	_pointer = pointer
	_bounce_t += delta
	_press_k = move_toward(_press_k, 1.0 if _pressed != null and _pressed == _hover else 0.0, delta / 0.06)
	if _pending != null and not _closing:
		_pending_t -= delta
		if _pending_t <= 0.0:
			var it := _pending
			_pending = null
			_do(it, _pending_part)
	if _closing:
		_pop -= delta / CLOSE_TIME
		if _pop <= 0.0:
			visible = false
			_closing = false
			_closed_for = 0.0
			_showcase.render_target_update_mode = SubViewport.UPDATE_DISABLED
			return
	else:
		if _page == Page.VISITOR and guest == null:
			close()  # It went home.
			return
		_pop = minf(1.0, _pop + delta / POP_TIME)
		var under := _item_at(pointer)
		_set_hover(under[0], under[1])
	_swap = minf(1.0, _swap + delta * 6.0)
	if _has_list():
		if _drag != Drag.LIST and _drag != Drag.BAR:  # A drag moves it itself.
			_scroll = lerpf(_scroll, float(_scroll_to), 1.0 - exp(-18.0 * delta))
			if absf(_scroll - _scroll_to) < 0.002:
				_scroll = _scroll_to
		_place_rows()
		if _page == Page.SLIMES:
			_show_slimes()
			if _confirm_bye:
				_count_down(delta)
	var k := 1.0 - exp(-16.0 * delta)
	_shown = Rect2(_shown.position.lerp(_box.position, k), _shown.size.lerp(_box.size, k))
	_blink -= delta
	if _blink < -0.13:
		_blink = randf_range(2.5, 6.0)
	_aim_keys()
	queue_redraw()


## Takes mouse and keyboard events while it's open; returns whether it
## used one (it uses all of them but motion).
func handle(event: InputEvent) -> bool:
	if not visible:
		return false
	var mb := event as InputEventMouseButton
	if mb:
		if _closing:
			return true
		if _naming and mb.pressed and _name_ok_rect().has_point(mb.position - _box.position):
			_finish_naming(true)
			return true
		if _naming and mb.pressed and not _name_rect().has_point(mb.position - _box.position):
			_finish_naming(true)  # Done: then the press does what it would have.
		if _has_list() and mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			_scroll_by(-1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
			return true
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and _drag != Drag.NONE:
			var was := _drag
			_drag = Drag.NONE
			if was != Drag.MAYBE:
				# Let go: it coasts on a little, then settles on a row.
				_scroll_to = clampi(roundi(_scroll + _drag_vel * 0.12), 0, _max_scroll())
				_pressed = null
				return true
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and _has_list() and _bar.has_area() \
				and _bar.grow_individual(12.0 * _u, 4.0 * _u, 12.0 * _u, 4.0 * _u).has_point(mb.position - _box.position):
			# The scroll bar (a finger-sized target round it): its thumb
			# jumps to where you pressed, then follows you.
			_drag = Drag.BAR
			_drag_vel = 0.0
			_drag_to_bar(mb.position.y)
			return true
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and _has_list() and _max_scroll() > 0 \
				and _list_view.has_point(mb.position - _box.position):
			# Maybe the start of a drag: a press that moves far enough
			# scrolls the list instead of pressing the row under it.
			_drag = Drag.MAYBE
			_drag_y = mb.position.y
			_drag_from = _scroll
			_drag_vel = 0.0
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if _pending != null:
				return true  # Already doing something.
			var under := _item_at(mb.position)
			if mb.pressed:
				if not _inside(mb.position):
					close()  # Clicked somewhere else.
				else:
					_pressed = under[0]
					_pressed_part = under[1]
			else:
				if _pressed != null and under[0] == _pressed and under[1] == _pressed_part and not _pressed.off:
					# It springs back, then acts.
					_bounce = _pressed
					_bounce_t = 0.0
					_pending = _pressed
					_pending_part = _pressed_part
					_pending_t = CLICK_TIME
				_pressed = null
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			close()
		return true
	var mm := event as InputEventMouseMotion
	if mm and _drag != Drag.NONE and _has_list() and not _closing:
		if _drag == Drag.BAR:
			_drag_to_bar(mm.position.y)
			return true
		var step := _row_step()
		if _drag == Drag.MAYBE and absf(mm.position.y - _drag_y) > 8.0 * _u:
			_drag = Drag.LIST
			_pressed = null  # Not a press on a row after all.
		if _drag == Drag.LIST:
			var was := _scroll
			_scroll = clampf(_drag_from - (mm.position.y - _drag_y) / step, 0.0, float(_max_scroll()))
			_scroll_to = roundi(_scroll)
			var dt := maxf(get_process_delta_time(), 0.001)
			_drag_vel = lerpf(_drag_vel, (_scroll - was) / dt, 0.5)
			return true
	var key := event as InputEventKey
	if key and _naming:
		return true  # The name field has the keyboard.
	if key and key.pressed and _page == Page.PLAY and not _closing and _type(key):
		return true
	if key and key.pressed and not key.echo:
		if key.keycode == KEY_ESCAPE:
			close()
		elif key.keycode == KEY_BACKSPACE and _page != Page.MAIN:
			_go(Page.MAIN)
			back_chosen.emit()
		return true
	return event is InputEventScreenTouch or event is InputEventScreenDrag


## While you're typing its name, Escape puts the old name back (before the
## name field sees it).
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if _naming and key and key.pressed and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_finish_naming(false)


## The areas that catch the mouse (while it's open the whole window does).
func collect_regions(out: Array[PackedVector2Array]) -> void:
	if visible:
		out.append(_outline(_shown.grow(OUTLINE * _u)))


# ---------------------------------------------------------------- Pages


func _go(page: Page) -> void:
	_finish_naming(true)
	_stop_search_keys()
	_page = page
	_last_page = page
	_confirm_adopt = false
	_confirm_bye = false
	_clear_search()
	_swap = 0.0
	_pressed = null
	_relayout(false)


## Does what item `it` (option `part`, for a row of them) is for.
func _do(it: Item, part: int) -> void:
	if it.off:
		return
	match it.act:
		&"page":
			_go(it.arg)
			return
		&"back":
			_go(Page.MAIN)
			back_chosen.emit()
			return
		&"feed":
			feed_chosen.emit(it.arg)
			close()
		&"play":
			play_chosen.emit(it.arg)
			close()
		&"surprise":
			var games: Array = SlimeActivityCatalog.GAMES.keys()
			play_chosen.emit(games.pick_random())
			close()
		&"name":
			_start_naming()
			return
		&"slime":
			if _picked != it.arg:
				_picked = it.arg
				_confirm_bye = false
				_confirm_adopt = false
		&"adopt":
			_confirm_adopt = true
			_confirm_bye = false
		&"adopt_no":
			_confirm_adopt = false
		&"adopt_yes":
			_confirm_adopt = false
			adopt_chosen.emit()
			_picked = roster.active_id
			_relayout(false)
			_scroll_to = _max_scroll()  # It's at the end.
			used.emit()
			return
		&"bring_out":
			switch_chosen.emit(_picked)
		&"invite":
			invite_chosen.emit(_picked)
		&"send_home":
			send_home_chosen.emit(it.arg)
			if _page == Page.VISITOR:
				close()
		&"guest_out":
			switch_chosen.emit(it.arg)
			close()
		&"rename_row":
			_start_naming(_picked)
			return
		&"bye":
			_confirm_bye = true
			_confirm_adopt = false
			_confirm_t = 0.0
		&"bye_no":
			_confirm_bye = false
		&"bye_yes":
			var id := _picked
			_confirm_bye = false
			bye_chosen.emit(id)
			_picked = roster.active_id
		&"search":
			if part == 0:
				_clear_search()
				_relayout(false)
			elif _keys != null and not _keys_search:
				_keys_search = true  # Tapped it on a phone: type with its keyboard.
				_keys.start(_query, _query.length(), _query.length(), SEARCH_MAX)
			return
		&"clean_up":
			clean_up_chosen.emit()
			close()
		&"nap":
			nap_chosen.emit()
			close()
		&"color":
			color_chosen.emit(it.arg)
		&"hat":
			hat_chosen.emit(it.arg)
		&"scarf":
			scarf_chosen.emit(it.arg)
		&"size":
			size_chosen.emit(part)
		&"theme":
			theme_chosen.emit(part)
		&"quality":
			quality_chosen.emit(part)
		&"on_top":
			on_top_toggled.emit()
		&"extras_3d":
			extras_3d_toggled.emit()
		&"sound":
			sound_toggled.emit()
		&"next_screen":
			next_screen_chosen.emit()
			close()
		&"quit":
			quit_chosen.emit()
			return
	used.emit()
	if is_open():
		_relayout(false)  # Ticks move.


func _build() -> Array[Item]:
	var out: Array[Item] = []
	if _page != Page.MAIN and _page != Page.VISITOR:
		out.append(_item(Kind.BACK, &"back", null, "back", ""))
	match _page:
		Page.MAIN:
			out.append(_item(Kind.STATS, &"name", null, "", ""))
			out.append(_more("apple", "Feed", Page.FEED, &"snack"))
			out.append(_more("ball", "Play", Page.PLAY, &"game"))
			out.append(_item(Kind.CHIP, &"clean_up", null, "clean", "Clean up", &"clean"))
			var asleep := _slime.is_asleep()
			out.append(_item(Kind.CHIP, &"nap", null, "wake" if asleep else "nap", "Wake up" if asleep else "Nap", &"" if asleep else &"nap"))
			out.append(_more("hat", "Style", Page.STYLE, &"hat"))
			out.append(_more("slimes", "Slimes", Page.SLIMES))
			out.append(_more("settings", "Settings", Page.SETTINGS))
		Page.VISITOR:
			out.append(_item(Kind.STATS, &"name", null, "", ""))
			out.append(_item(Kind.CHIP, &"guest_out", guest_id, "bring_out", "Bring out", &"hat"))
			out.append(_item(Kind.CHIP, &"send_home", guest_id, "home", "Send home"))
		Page.FEED:
			for i in Food.NAMES.size():
				var it := _item(Kind.CHIP, &"feed", i, FOOD_ICONS[i], Food.NAMES[i], &"snack")
				it.hint = FOOD_HINTS[i]
				out.append(it)
		Page.PLAY:
			var search := _item(Kind.SEARCH, &"search", null, "", "")
			out.append(search)
			if _query == "":
				for game in _favorites():
					var fav := _item(Kind.FAV, &"play", game, game, SlimeActivityCatalog.GAMES[game], &"game")
					fav.stars = _slime.skills.stars(game)
					out.append(fav)
				out.append(_item(Kind.FAV, &"surprise", null, "dice", "Surprise me!", &"game"))
			for game in _games(_query):
				var it := _item(Kind.ROW, &"play", game, game, SlimeActivityCatalog.GAMES[game], &"game")
				it.stars = _slime.skills.stars(game)
				out.append(it)
		Page.STYLE:
			for i in Slime.COLOR_NAMES.size():
				var it := _item(Kind.SWATCH, &"color", i, "", Slime.COLOR_NAMES[i], &"color")
				it.color = Slime.COLORS[i]
				it.on = i == _slime.color_index
				out.append(it)
			for d in _hats:
				var id := d.id if d != null else ""
				var it := _item(Kind.HAT, &"hat", id, "", d.title if d != null else "No hat", &"hat")
				it.on = id == _slime.hat.id()
				it.design = d
				out.append(it)
			# The scarves it has knitted, once there are any.
			if not _slime.scarves.is_empty():
				var none := _item(Kind.HAT, &"scarf", "", "", "No scarf", &"hat")
				none.on = _slime.scarf.design == null
				out.append(none)
				for k in _slime.scarves:
					var d := Scarf.new(k)
					var it := _item(Kind.HAT, &"scarf", d.id, "", d.title, &"hat")
					it.on = d.id == _slime.scarf.id()
					it.design = d
					out.append(it)
		Page.SLIMES:
			if roster == null:
				return out
			if roster.find(_picked).is_empty():
				_picked = roster.active_id
			var adopt := _item(Kind.CHIP, &"adopt", null, "adopt", "Adopt a slime")
			adopt.hint = "A new friend, out at once" if not roster.is_full() else "You have %d: that's the most" % SlimeRoster.MAX
			adopt.off = roster.is_full()
			adopt.on = _confirm_adopt  # Lit while it asks.
			out.append(adopt)
			for rec in roster.slimes:
				var row := _item(Kind.ROW, &"slime", rec["id"], "", rec["name"])
				row.on = rec["id"] == roster.active_id
				out.append(row)
			var who: String = roster.find(_picked)["name"]
			if _confirm_adopt and not roster.is_full():
				out.append(_item(Kind.CHIP, &"adopt_no", null, "back", "Not now"))
				out.append(_item(Kind.CHIP, &"adopt_yes", null, "adopt", "Adopt"))
			elif _confirm_bye:
				out.append(_item(Kind.CHIP, &"bye_no", null, "back", "Keep %s" % who))
				var yes := _item(Kind.CHIP, &"bye_yes", null, "bye", "Goodbye")
				_wait_label(yes)
				out.append(yes)
			else:
				var out_now := _picked == roster.active_id
				var bring := _item(Kind.CHIP, &"bring_out", null, "bring_out", "It's out" if out_now else "Bring out", &"hat")
				bring.off = out_now
				out.append(bring)
				if _picked == guest_id:
					out.append(_item(Kind.CHIP, &"send_home", guest_id, "home", "Send home"))
				else:
					var visit := _item(Kind.CHIP, &"invite", null, "visit", "Invite over")
					visit.off = out_now
					out.append(visit)
				out.append(_item(Kind.CHIP, &"rename_row", null, "rename", "Rename"))
				var bye := _item(Kind.CHIP, &"bye", null, "bye", "Say bye")
				bye.off = roster.size() <= 1
				out.append(bye)
		Page.SETTINGS:
			out.append(_segments(&"size", "size", "Size", Settings.SIZE_NAMES, _settings.size_choice))
			out.append(_segments(&"theme", "theme", "Theme", THEME_NAMES, _settings.look))
			out.append(_segments(&"quality", "quality", "Quality", RenderQuality.NAMES, _settings.quality))
			var extras := _item(Kind.TOGGLE, &"extras_3d", null, "extras_3d", "3D extras")
			extras.on = _settings.extras_3d
			out.append(extras)
			var sound := _item(Kind.TOGGLE, &"sound", null, "sound" if _settings.sound else "sound_off", "Sound")
			sound.on = _settings.sound
			out.append(sound)
			if desktop:
				var top := _item(Kind.TOGGLE, &"on_top", null, "pin", "Always on top")
				top.on = _settings.on_top
				out.append(top)
				var next := _item(Kind.CHIP, &"next_screen", null, "screen", "Move to next screen")
				next.off = _screens < 2
				out.append(next)
				out.append(_item(Kind.CHIP, &"quit", null, "quit", "Quit"))
	return out


func _item(kind: Kind, act: StringName, arg: Variant, icon: String, label: String, react := &"") -> Item:
	var it := Item.new()
	it.kind = kind
	it.act = act
	it.arg = arg
	it.icon = icon
	it.label = label
	it.react = react
	return it


func _more(icon: String, label: String, page: Page, react := &"") -> Item:
	var it := _item(Kind.CHIP, &"page", page, icon, label, react)
	it.more = true
	return it


func _segments(act: StringName, icon: String, label: String, options: PackedStringArray, choice: int) -> Item:
	var it := _item(Kind.SEGMENTS, act, choice, icon, label)
	it.options = options
	return it


# ---------------------------------------------------------------- Layout


## Builds the page and works out where everything goes. `fresh`: it's just
## opened (no easing from the last size).
func _relayout(fresh: bool) -> void:
	_items = _build()
	_u = _ui
	var size := _measure()
	# Too big for the screen (a small browser window): shrink it to fit.
	var room := _slime.world.size - Vector2.ONE * 2.0 * MARGIN * _ui - Vector2(0, (BULGE + 40.0) * _ui)
	var fit := minf(1.0, minf(room.x / size.x, room.y / size.y))
	if fit < 1.0:
		_u = _ui * fit
		size = _measure()
	_place(size, fresh)
	if fresh:
		_shown = _box
		_shown.size *= 0.6
	if _has_list():
		_place_rows()
	if _page == Page.PLAY and not get_window().has_focus():
		get_window().grab_focus()  # So typing reaches the search.
	if _page == Page.STYLE:
		_show_hats()
	elif _page == Page.SLIMES:
		_preview_key = ""  # Draw them afresh.
		_show_slimes()
	else:
		_showcase.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Sizes the page and lays out its items (local to the body's top left).
## Returns the body's size.
func _measure() -> Vector2:
	var u := _u
	var x := PAD * u
	var y := (PAD * 0.75 + HEADER) * u + GAP * u
	var inner := 0.0
	var list: Array[Item] = []
	for it in _items:
		if it.kind != Kind.BACK:
			list.append(it)
	match _page:
		Page.PLAY:
			inner = _measure_play(x, y)
			y = _list_view.end.y
		Page.SLIMES:
			var m := _measure_slimes(x, y)
			inner = m.x
			y = m.y
		Page.MAIN, Page.FEED, Page.VISITOR:
			var tall := 50.0 if _page == Page.FEED else 48.0
			var col := 0.0
			var stats: Item = null
			for it in list:
				if it.kind == Kind.STATS:
					stats = it
				else:
					col = maxf(col, _chip_width(it))
			col = maxf(col, (300.0 * u - 2.0 * x - GAP * u) * 0.5)
			if stats != null:
				list.erase(stats)
				stats.rect = Rect2(x, y, col * 2.0 + GAP * u, STATS_H * u)
				y += (STATS_H + GAP) * u
			for i in list.size():
				var c := i % 2
				var r := i / 2
				var w := col * 2.0 + GAP * u if i == list.size() - 1 and c == 0 else col  # An odd one out: all the way across.
				list[i].rect = Rect2(x + c * (col + GAP * u), y + r * (tall + GAP * 0.8) * u, w, tall * u)
			inner = col * 2.0 + GAP * u
			y += ceili(list.size() / 2.0) * (tall + GAP * 0.8) * u - GAP * 0.8 * u
		Page.STYLE:
			y += 16.0 * u  # "Color"
			var d := 30.0 * u
			var n := 0
			for it in list:
				if it.kind == Kind.SWATCH:
					it.rect = Rect2(x + n * (d + 9.0 * u), y, d, d)
					n += 1
			inner = n * d + (n - 1) * 9.0 * u
			y += d + 14.0 * u + 16.0 * u  # "Hats"
			var hats: Array[Item] = []
			var scarves: Array[Item] = []
			for it in list:
				if it.kind == Kind.HAT:
					(scarves if it.act == &"scarf" else hats).append(it)
			var cols := 5 if hats.size() > 8 else 4
			var tile := Vector2(66.0, 76.0) * u
			for it in hats + scarves:
				tile.x = maxf(tile.x, UiFont.weight(UiFont.LABEL).get_string_size(it.label, HORIZONTAL_ALIGNMENT_LEFT, -1, int(10.5 * u)).x + 10.0 * u)
			var grid_w := cols * tile.x + (cols - 1) * 8.0 * u
			inner = maxf(inner, grid_w)
			var top := y
			# The hats, then (under "Scarves") the scarves: one grid of pictures.
			for row: Array[Item] in [hats, scarves]:
				if row.is_empty():
					continue
				if row == scarves:
					y += 14.0 * u + 16.0 * u  # "Scarves"
				for i in row.size():
					row[i].rect = Rect2(x + (i % cols) * (tile.x + 8.0 * u), y + (i / cols) * (tile.y + 8.0 * u), tile.x, tile.y)
				var rows := ceili(row.size() / float(cols))
				y += rows * tile.y + (rows - 1) * 8.0 * u
			_hat_grid = Rect2(x, top, grid_w, y - top)
		Page.SETTINGS:
			var font := UiFont.weight(UiFont.LABEL)
			var fs := int(14.0 * u)
			var label_w := 0.0
			var seg_w := 0.0
			for it in list:
				if it.kind == Kind.SEGMENTS:
					label_w = maxf(label_w, 30.0 * u + font.get_string_size(it.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
					var w := 0.0
					for o in it.options:
						w += font.get_string_size(o, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13.0 * u)).x + 20.0 * u
					seg_w = maxf(seg_w, w)
			inner = label_w + 14.0 * u + seg_w
			for it in list:
				inner = maxf(inner, _chip_width(it))
			for it in list:
				var h := 32.0 * u if it.kind == Kind.SEGMENTS else 40.0 * u
				it.rect = Rect2(x, y, inner, h)
				if it.kind == Kind.SEGMENTS:
					it.parts.clear()
					var sx := x + inner - seg_w
					for o in it.options:
						var w := font.get_string_size(o, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13.0 * u)).x + 20.0 * u
						it.parts.append(Rect2(sx, y + 2.0 * u, w - 3.0 * u, h - 4.0 * u))
						sx += w
				y += h + GAP * u
			y -= GAP * u
	var width := maxf(inner + 2.0 * x, 260.0 * u)
	# The header: Back, on pages other than the first.
	for it in _items:
		if it.kind == Kind.BACK:
			it.rect = Rect2(x, PAD * 0.75 * u, 34.0 * u, HEADER * u)
	return Vector2(width, y + PAD * u)


## How wide a button needs to be for `it`.
func _chip_width(it: Item) -> float:
	var u := _u
	var fs := _label_size()
	var w := _icon_size() + 10.0 * u + UiFont.weight(UiFont.LABEL).get_string_size(it.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if it.hint != "":
		w = maxf(w, _icon_size() + 10.0 * u + UiFont.weight(UiFont.SMALL).get_string_size(it.hint, HORIZONTAL_ALIGNMENT_LEFT, -1, int(11.5 * u)).x)
	if it.more:
		w += 16.0 * u
	if it.stars > 0:
		w += 52.0 * u
	if it.kind == Kind.TOGGLE:
		w += 52.0 * u
	return w + 26.0 * u


func _icon_size() -> float:
	return (30.0 if _page == Page.MAIN or _page == Page.VISITOR else (32.0 if _page == Page.FEED else 24.0)) * _u


func _label_size() -> int:
	return int((16.0 if _page == Page.MAIN or _page == Page.VISITOR else (15.0 if _page == Page.FEED else 14.0)) * _u)


## Puts the bubble over the slime's head, leaning to the side with more
## room, and keeps it on screen. A new page keeps its bottom where it was.
func _place(size: Vector2, fresh: bool) -> void:
	var world := _slime.world
	var head := _who().top()
	var m := MARGIN * _u
	if fresh:
		_side = 1.0 if world.end.x - head.x > head.x - world.position.x else -1.0
	var bottom := head.y - 46.0 * _u
	var x := head.x - 70.0 * _u if _side > 0.0 else head.x + 70.0 * _u - size.x
	var box := Rect2(Vector2(x, bottom - size.y), size)
	var lo := world.position + Vector2(m, m + BULGE * _u)
	var hi := world.end - size - Vector2(m, m)
	box.position = box.position.clamp(lo, hi.max(lo))
	_box = box


## The pictures of the hats: on little heads in the slime's colour.
func _show_hats() -> void:
	var spots: Array[Rect2] = []
	var designs: Array[HatDesign] = []
	for it in _items:
		if it.kind == Kind.HAT:
			var r := it.rect
			spots.append(Rect2(r.position - _hat_grid.position + Vector2(3.0, 3.0) * _u, Vector2(r.size.x - 6.0 * _u, r.size.y - 22.0 * _u)))
			designs.append(it.design)
	_showcase.show_hats(designs, spots, Vector2i(_hat_grid.size.ceil()), _slime.body_color(), clampf(1.2 * _u, 1.0, 3.0))
	_showcase.render_target_update_mode = SubViewport.UPDATE_ALWAYS


# ---------------------------------------------------------------- Pointing


## [the item at window point `p` or null, which of its options or -1].
func _item_at(p: Vector2) -> Array:
	var q := p - _box.position
	for it in _items:
		if it.kind == Kind.STATS:
			if _name_rect().has_point(q):
				return [it, 0]
			continue
		if it.kind == Kind.ROW and (not _list_view.has_point(q) or _row_alpha(it) < 0.6):
			continue
		if it.kind == Kind.SEARCH:
			if it.rect.has_point(q):
				return [it, 0 if _query != "" and _clear_rect(it).has_point(q) else -1]
			continue
		var r := it.rect
		if it.kind == Kind.SEGMENTS:
			for i in it.parts.size():
				if it.parts[i].grow(2.0 * _u).has_point(q):
					return [it, i]
			continue
		if r.has_point(q):
			return [it, -1]
	return [null, -1]


func _inside(p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p, _outline(_box.grow(OUTLINE * _u)))


func _set_hover(it: Item, part: int) -> void:
	if it == _hover and part == _hover_part:
		return
	_hover = it
	_hover_part = part
	if it != null and not it.off:
		hover_changed.emit(it.react, _box.position + it.rect.get_center())
	else:
		hover_changed.emit(&"", Vector2.INF)


# ---------------------------------------------------------------- Drawing


## The bubble's outline round body `b`: a rounded box whose top rises in
## one gentle dome, like a slime.
func _outline(b: Rect2) -> PackedVector2Array:
	var r := minf(RADIUS * _u, minf(b.size.x, b.size.y) * 0.5)
	var bulge := minf(BULGE * _u, b.size.x * 0.12)
	var pts := PackedVector2Array()
	var x0 := b.position.x
	var y0 := b.position.y
	var x1 := b.end.x
	var y1 := b.end.y
	var span := x1 - x0 - 2.0 * r
	for i in 25:
		var t := i / 24.0
		pts.append(Vector2(x0 + r + span * t, y0 - bulge * pow(sin(PI * t), 1.5)))
	for corner: Array in [[Vector2(x1 - r, y0 + r), -PI * 0.5], [Vector2(x1 - r, y1 - r), 0.0], [Vector2(x0 + r, y1 - r), PI * 0.5], [Vector2(x0 + r, y0 + r), PI]]:
		for i in 7:
			var a: float = corner[1] + PI * 0.5 * i / 6.0
			if corner[1] == -PI * 0.5 and i == 0:
				continue  # The dome's last point.
			pts.append(corner[0] + Vector2(cos(a), sin(a)) * r)
	return pts


func _draw() -> void:
	if not visible:
		return
	var u := _u
	var p := _palette
	var accent := _who().body_color()
	var edge := p.edge(accent)
	var head := _who().top()
	var b := _shown
	# Pops out of the trailing bubbles, with a little overshoot.
	var t := clampf(_pop, 0.0, 1.0)
	var grow := 1.0 + 2.7 * pow(t - 1.0, 3) + 1.7 * pow(t - 1.0, 2) if not _closing else 0.85 + 0.15 * t
	var alpha := clampf(t * 2.5, 0.0, 1.0)
	var near := clampf(head.x + _side * 34.0 * u, b.position.x + 34.0 * u, b.end.x - 34.0 * u)
	var anchor := Vector2(near, b.end.y)
	# The little bubbles trailing down to its head.
	var to := head + Vector2(_side * 8.0 * u, -8.0 * u)
	if to.y > b.end.y + 14.0 * u:
		for i in 2:
			var c := anchor.lerp(to, 0.38 + i * 0.36)
			var r := (7.0 - i * 2.8) * u * clampf(t * 3.0 - i * 0.5, 0.0, 1.0)
			draw_circle(c, r + OUTLINE * u * 0.8, Color(edge, alpha))
			draw_circle(c, r, Color(p.paper, alpha))
	_xf_off = anchor - anchor * grow
	_xf_grow = grow
	draw_set_transform(_xf_off, 0.0, Vector2(grow, grow))
	var shape := _outline(b)
	# A soft shadow, and a jelly-thick edge underneath.
	var drop := shape.duplicate()
	for i in drop.size():
		drop[i] += Vector2(0, 9.0 * u)
	draw_colored_polygon(drop, Color(0, 0, 0, (0.08 if not p.dark else 0.2) * alpha))
	for i in drop.size():
		drop[i] += Vector2(0, -4.5 * u)
	draw_colored_polygon(drop, Color(edge, 0.55 * alpha))
	draw_colored_polygon(shape, Color(p.paper, alpha))
	var ring := shape.duplicate()
	ring.append(shape[0])
	draw_polyline(ring, Color(edge, alpha), OUTLINE * u, true)
	_draw_face(b, edge, alpha)
	var fade := alpha * (0.35 + 0.65 * _swap)
	# While the bubble eases to a new size, the contents shrink with it, so
	# they never stick out.
	_c_scale = 1.0
	if _box.size.x > 0.0 and _box.size.y > 0.0:
		_c_scale = clampf(minf(b.size.x / _box.size.x, b.size.y / _box.size.y), 0.05, 1.0)
	_c_origin = Vector2(b.position.x + (b.size.x - _box.size.x * _c_scale) * 0.5, b.position.y)
	_contents_xf()
	_draw_contents(Vector2.ZERO, accent, edge, fade)
	draw_set_transform(Vector2.ZERO)


func _title() -> String:
	return TITLES[_page] % _who().pet_name if _page == Page.VISITOR else TITLES[_page]


## Draws in the contents' own coordinates (the body's top left at 0, 0).
func _contents_xf() -> void:
	draw_set_transform(_xf_off + _xf_grow * _c_origin, 0.0, Vector2.ONE * _xf_grow * _c_scale)


## The same, with button `it` squashed or springing back round its middle.
func _item_xf(it: Item) -> void:
	var s := _item_scale(it)
	var c := it.rect.get_center()
	draw_set_transform(_xf_off + _xf_grow * (_c_origin + _c_scale * c * (1.0 - s)), 0.0, Vector2.ONE * _xf_grow * _c_scale * s)


## How big button `it` is drawn: squashed while pressed, springing back
## (with a little overshoot) once clicked.
func _item_scale(it: Item) -> float:
	if it.kind == Kind.SEGMENTS or it.kind == Kind.STATS or it.kind == Kind.SEARCH:
		return 1.0
	if it == _bounce and _bounce_t < 0.5:
		return 1.0 - 0.07 * exp(-9.0 * _bounce_t) * cos(26.0 * _bounce_t)
	if it == _pressed and it == _hover:
		return 1.0 - 0.07 * _press_k
	return 1.0


## A faint face in the dome, looking toward the pointer, blinking now and then.
func _draw_face(b: Rect2, edge: Color, alpha: float) -> void:
	var u := _u
	var bulge := minf(BULGE * u, b.size.x * 0.12)
	var c := Vector2(b.get_center().x, b.position.y - bulge * 0.36)
	var look := (_pointer - c).limit_length(300.0 * u) / (300.0 * u) if _pointer.x > -9999.0 else Vector2.ZERO
	var grey := Color(_palette.ink, (0.24 if not _palette.dark else 0.3) * alpha)
	var open := 1.0 if _blink > 0.0 else 0.15
	for side: float in [-1.0, 1.0]:
		var e := c + Vector2(side * 19.0 * u, -3.0 * u) + look * Vector2(3.0, 2.0) * u
		draw_colored_polygon(Shapes.ellipse(e, 4.2 * u, 6.0 * u * open, 0.0, 16), grey)
	var m := c + Vector2(0, 7.0 * u) + look * Vector2(2.0, 1.0) * u
	draw_arc(m + Vector2(0, -4.0 * u), 5.2 * u, 0.45, PI - 0.45, 10, grey, 2.4 * u, true)


func _draw_contents(o: Vector2, accent: Color, edge: Color, a: float) -> void:
	var u := _u
	var p := _palette
	var ink := Color(p.ink, a)
	# The heading.
	var title_x := o.x + PAD * u
	for it in _items:
		if it.kind == Kind.BACK:
			_item_xf(it)
			_draw_chip(o, it, accent, a)
			var ic := MenuIcons.texture("back", int(16.0 * u), p.ink)
			var r := it.rect
			draw_texture(ic, o + r.get_center() - ic.get_size() * 0.5 + _lift(it), Color(1, 1, 1, a))
			_contents_xf()
			title_x = o.x + r.end.x + 10.0 * u
	var tf := UiFont.weight(UiFont.TITLE)
	var ts := int(17.0 * u)
	draw_string(tf, Vector2(title_x, o.y + (PAD * 0.75 + HEADER * 0.5) * u + tf.get_ascent(ts) * 0.36), _title(), HORIZONTAL_ALIGNMENT_LEFT, -1, ts, ink)
	if _page == Page.STYLE:
		var sf := UiFont.weight(UiFont.LABEL)
		var ss := int(12.0 * u)
		var first_swatch: Item = null
		var first_hat: Item = null
		var first_scarf: Item = null
		for it in _items:
			if it.kind == Kind.SWATCH and first_swatch == null:
				first_swatch = it
			if it.kind == Kind.HAT and it.act == &"hat" and first_hat == null:
				first_hat = it
			if it.kind == Kind.HAT and it.act == &"scarf" and first_scarf == null:
				first_scarf = it
		draw_string(sf, o + Vector2(PAD * u, first_swatch.rect.position.y - 5.0 * u), "Color", HORIZONTAL_ALIGNMENT_LEFT, -1, ss, Color(ink, a * 0.6))
		draw_string(sf, o + Vector2(PAD * u, first_hat.rect.position.y - 5.0 * u), "Hats", HORIZONTAL_ALIGNMENT_LEFT, -1, ss, Color(ink, a * 0.6))
		if first_scarf != null:
			draw_string(sf, o + Vector2(PAD * u, first_scarf.rect.position.y - 5.0 * u), "Scarves", HORIZONTAL_ALIGNMENT_LEFT, -1, ss, Color(ink, a * 0.6))
	for it in _items:
		_item_xf(it)
		match it.kind:
			Kind.STATS:
				_draw_stats(o, it, accent, a)
			Kind.CHIP:
				_draw_chip(o, it, accent, a)
				_draw_chip_text(o, it, a)
			Kind.TOGGLE:
				_draw_chip(o, it, accent, a)
				_draw_chip_text(o, it, a)
				_draw_switch(o, it, accent, edge, a)
			Kind.SWATCH:
				_draw_swatch(o, it, edge, a)
			Kind.HAT:
				_draw_chip(o, it, accent, a)
			Kind.SEGMENTS:
				_draw_segments(o, it, accent, a)
			Kind.SEARCH:
				_draw_search(o, it, accent, a)
			Kind.FAV:
				_draw_fav(o, it, accent, a)
			Kind.ROW:
				_draw_row(o, it, accent, a)
	_contents_xf()
	if _page == Page.PLAY:
		_draw_play_extras(o, accent, a)
	if _page == Page.SLIMES:
		_draw_slimes_extras(o, accent, a)
	if _page == Page.STYLE:
		# Each hat's picture (from the one showcase image), on its tile.
		var lf := UiFont.weight(UiFont.LABEL)
		var tex := _showcase.get_texture()
		for it in _items:
			if it.kind == Kind.HAT:
				_item_xf(it)
				var r := it.rect
				var l := _lift(it)
				var src := Rect2(r.position - _hat_grid.position, r.size).intersection(Rect2(Vector2.ZERO, tex.get_size()))
				draw_texture_rect_region(tex, Rect2(o + l + _hat_grid.position + src.position, src.size), src, Color(1, 1, 1, a))
				draw_string(lf, o + l + Vector2(r.position.x, r.end.y - 7.0 * u), it.label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(10.5 * u), Color(ink, a))
				if it.on:
					_draw_tick(o + l + r.position + Vector2(r.size.x - 9.0 * u, 9.0 * u), accent, a)
		_contents_xf()


## Its stats, on the first page: its name and mood (and the treasure you've
## found), then how happy, full and lively it is, as three bars.
func _draw_stats(o: Vector2, it: Item, accent: Color, a: float) -> void:
	var u := _u
	var p := _palette
	var r := Rect2(o + it.rect.position, it.rect.size)
	_rounded(r, 14.0 * u, Color(p.track, p.track.a * 0.6 * a))
	var ink := Color(p.ink, a)
	var font := UiFont.weight(UiFont.LABEL)
	var x := r.position.x + 12.0 * u
	if _naming:
		_draw_name_field(o, accent, a)
	else:
		_draw_name(o, it, accent, a)
	var right := r.end.x - 12.0 * u
	var who := _who()
	if who.treasure > 0:
		var worth := str(who.treasure)
		var sf := int(13.0 * u)
		var w := font.get_string_size(worth, HORIZONTAL_ALIGNMENT_LEFT, -1, sf).x
		draw_string(font, Vector2(right - w, r.position.y + 22.0 * u), worth, HORIZONTAL_ALIGNMENT_LEFT, -1, sf, Color(ink, a * 0.8))
		# A coin (Treasure.draw_coin() would reset the drawing transform).
		var cc := Vector2(right - w - 10.0 * u, r.position.y + 17.5 * u)
		draw_circle(cc, 6.0 * u, Color(0.85, 0.6, 0.1, a))
		draw_circle(cc, 4.6 * u, Color(1.0, 0.82, 0.3, a))
		draw_circle(cc + Vector2(-1.5, -1.5) * u, 1.4 * u, Color(1, 1, 1, 0.7 * a))
	var values := [who.needs.happiness, who.needs.fullness, who.needs.energy]
	var cols := [Color(1.0, 0.45, 0.62), Color(1.0, 0.62, 0.3), Color(0.45, 0.7, 1.0)]
	var names := ["Happiness", "Food", "Energy"]
	var w3 := (r.size.x - 24.0 * u - 2.0 * 12.0 * u) / 3.0
	var cy := r.end.y - 17.0 * u
	for i in 3:
		var bx := x + i * (w3 + 12.0 * u)
		var c := Vector2(bx + 7.0 * u, cy)
		match i:
			0:
				draw_colored_polygon(Shapes.heart(c, 7.0 * u), Color(cols[0], a))
			1:
				var ic := MenuIcons.texture("apple", int(16.0 * u))
				draw_texture(ic, c - ic.get_size() * 0.5, Color(1, 1, 1, a))
			2:
				var bolt := PackedVector2Array([Vector2(1.5, -7.0), Vector2(-4.0, 1.0), Vector2(-0.5, 1.0), Vector2(-1.5, 7.0), Vector2(4.0, -1.5), Vector2(0.5, -1.5)])
				for j in bolt.size():
					bolt[j] = c + bolt[j] * u
				draw_colored_polygon(bolt, Color(1.0, 0.8, 0.25, a))
		var bar := Rect2(bx + 18.0 * u, cy - 4.5 * u, w3 - 18.0 * u, 9.0 * u)
		_rounded(bar, 4.5 * u, Color(Color.WHITE if not p.dark else p.paper.lightened(0.1), a))
		var fill := bar
		fill.size.x = maxf(bar.size.y, bar.size.x * clampf(values[i] / 100.0, 0.0, 1.0))
		_rounded(fill, 4.5 * u, Color(cols[i], a))
		draw_string(UiFont.weight(UiFont.SMALL), Vector2(bar.position.x, cy - 8.0 * u), names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, int(10.5 * u), Color(ink, a * 0.55))


## How far a button is raised: pointed at, it lifts; pressed, it goes down.
func _lift(it: Item) -> Vector2:
	if it.off:
		return Vector2.ZERO
	if it == _pressed and it == _hover:
		return Vector2(0, 2.0 * _u)
	if it == _hover and it.kind != Kind.SEGMENTS:
		return Vector2(0, -2.0 * _u)
	return Vector2.ZERO


## A chunky button: a rounded box on a thicker bottom edge.
func _draw_chip(o: Vector2, it: Item, accent: Color, a: float) -> void:
	var u := _u
	var p := _palette
	var hot := it == _hover and not it.off
	var lit := hot or (it.on and (it.kind == Kind.HAT or it.act == &"adopt"))
	var r := Rect2(o + it.rect.position + _lift(it), it.rect.size)
	var bg := (Color.WHITE if not p.dark else p.paper.lightened(0.08))
	var line := p.rule
	if lit:
		bg = accent.lerp(bg, 0.72 if not p.dark else 0.6)
		line = accent if not p.dark else accent.lightened(0.1)
	if it.act == &"quit" and hot:
		bg = Color(1.0, 0.55, 0.55).lerp(Color.WHITE if not p.dark else p.paper, 0.6)
		line = Color(0.92, 0.45, 0.45)
	var depth := (2.0 if it == _pressed and hot else (5.0 if hot else 3.0)) * u
	_rounded(Rect2(r.position + Vector2(0, depth), r.size), 13.0 * u, Color(line.darkened(0.12 if lit else 0.0), a * (0.5 if it.off else 1.0)))
	_rounded(r, 13.0 * u, Color(bg, a * (0.5 if it.off else 1.0)), Color(line, a * (0.5 if it.off else 1.0)), 2.5 * u)


func _draw_chip_text(o: Vector2, it: Item, a: float) -> void:
	var u := _u
	var r := Rect2(o + it.rect.position + _lift(it), it.rect.size)
	var fade := a * (0.45 if it.off else 1.0)
	var ink := Color(_palette.ink, fade)
	var x := r.position.x + 11.0 * u
	var cy := r.get_center().y
	if it.icon != "":
		var size := _icon_size() if it.kind != Kind.TOGGLE and _page != Page.SETTINGS else 24.0 * u
		var ic := MenuIcons.texture(it.icon, int(size))
		draw_texture(ic, Vector2(x, cy - ic.get_size().y * 0.5), Color(1, 1, 1, fade))
		x += ic.get_size().x + 9.0 * u
	var font := UiFont.weight(UiFont.LABEL)
	var fs := _label_size()
	if it.hint != "":
		draw_string(font, Vector2(x, cy - 1.0 * u), it.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		draw_string(UiFont.weight(UiFont.SMALL), Vector2(x, cy + 13.0 * u), it.hint, HORIZONTAL_ALIGNMENT_LEFT, -1, int(11.5 * u), Color(ink, fade * 0.65))
	else:
		draw_string(font, Vector2(x, cy + font.get_ascent(fs) * 0.36), it.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	var right := r.end.x - 12.0 * u
	if it.more:
		var c := Vector2(right - 3.0 * u, cy)
		draw_polyline(PackedVector2Array([c + Vector2(-3.5, -5.0) * u, c, c + Vector2(-3.5, 5.0) * u]), Color(ink, fade * 0.5), 2.4 * u, true)
	if it.stars > 0:
		for i in SlimeSkills.STARS:
			var sc := Vector2(right - (SlimeSkills.STARS - 1 - i) * 9.5 * u - 4.0 * u, cy)
			var gold := Color(1.0, 0.76, 0.2, fade) if i < it.stars else Color(_palette.track, _palette.track.a * fade * 1.5)
			draw_colored_polygon(Shapes.star(sc, 5.0 * u, 2.2 * u, 5), gold)


func _draw_switch(o: Vector2, it: Item, accent: Color, edge: Color, a: float) -> void:
	var u := _u
	var r := Rect2(o + it.rect.position + _lift(it), it.rect.size)
	var track := Rect2(Vector2(r.end.x - 52.0 * u, r.get_center().y - 11.0 * u), Vector2(40.0, 22.0) * u)
	_rounded(track, 11.0 * u, Color(accent if it.on else _palette.track, a), Color(edge if it.on else _palette.rule, a), 2.0 * u)
	var knob := Vector2(track.end.x - 11.0 * u if it.on else track.position.x + 11.0 * u, track.get_center().y)
	draw_circle(knob, 7.5 * u, Color(Color.WHITE, a))


## A colour to choose: a round blob of it (a rainbow for Rainbow), ringed
## when it's the one it has on.
func _draw_swatch(o: Vector2, it: Item, edge: Color, a: float) -> void:
	var u := _u
	var r := Rect2(o + it.rect.position + _lift(it), it.rect.size)
	var c := r.get_center()
	var rad := r.size.x * 0.5
	if it.on or it == _hover:
		draw_circle(c, rad + 4.5 * u, Color(edge if it.on else _palette.rule, a))
		draw_circle(c, rad + 2.5 * u, Color(_palette.paper, a))
	if it.arg == Slime.RAINBOW:
		for i in 6:
			var hue := Color.from_hsv(i / 6.0, 0.55, 1.0)
			draw_colored_polygon(_wedge(c, rad, TAU * i / 6.0 - PI * 0.5, TAU * (i + 1) / 6.0 - PI * 0.5), Color(hue, a))
	else:
		draw_circle(c, rad, Color(it.color, a))
	draw_arc(c, rad, 0.0, TAU, 28, Color(it.color.darkened(0.45), a), 2.0 * u, true)
	draw_arc(c + Vector2(-2.5, -2.5) * u, rad * 0.55, PI * 1.05, PI * 1.45, 6, Color(1, 1, 1, 0.8 * a), 2.2 * u, true)
	if it == _hover:
		var f := UiFont.weight(UiFont.LABEL)
		var fs := int(11.0 * u)
		var w := f.get_string_size(it.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, Vector2(c.x - w * 0.5, r.end.y + 13.0 * u), it.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(_palette.ink, a * 0.8))


func _wedge(c: Vector2, r: float, from: float, to: float) -> PackedVector2Array:
	var pts := PackedVector2Array([c])
	for i in 7:
		var ang := lerpf(from, to, i / 6.0)
		pts.append(c + Vector2(cos(ang), sin(ang)) * r)
	return pts


## A label on the left, and a row of options to pick one of.
func _draw_segments(o: Vector2, it: Item, accent: Color, a: float) -> void:
	var u := _u
	var p := _palette
	var r := Rect2(o + it.rect.position, it.rect.size)
	var ink := Color(p.ink, a)
	var ic := MenuIcons.texture(it.icon, int(22.0 * u))
	draw_texture(ic, Vector2(r.position.x + 2.0 * u, r.get_center().y - ic.get_size().y * 0.5), Color(1, 1, 1, a))
	var font := UiFont.weight(UiFont.LABEL)
	var fs := int(14.0 * u)
	draw_string(font, Vector2(r.position.x + 30.0 * u, r.get_center().y + font.get_ascent(fs) * 0.36), it.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	var whole := it.parts[0].merge(it.parts[-1])
	_rounded(Rect2(o + whole.position + Vector2(0, 2.0 * u), whole.size), 11.0 * u, Color(p.rule, a))
	_rounded(Rect2(o + whole.position, whole.size), 11.0 * u, Color(Color.WHITE if not p.dark else p.paper.lightened(0.08), a), Color(p.rule, a), 2.0 * u)
	var sf := int(13.0 * u)
	for i in it.parts.size():
		var pr := Rect2(o + it.parts[i].position, it.parts[i].size)
		var chosen := i == int(it.arg)
		var hot := it == _hover and i == _hover_part
		if chosen:
			_rounded(pr.grow(-2.0 * u), 9.0 * u, Color(accent, a))
		elif hot:
			_rounded(pr.grow(-2.0 * u), 9.0 * u, Color(accent, 0.25 * a))
		var col := Color(Color.WHITE, a) if chosen and not p.dark else ink
		if chosen and p.dark:
			col = Color(p.paper, a)
		draw_string(font, Vector2(pr.position.x, pr.get_center().y + font.get_ascent(sf) * 0.36), it.options[i], HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, sf, col)


func _draw_tick(c: Vector2, accent: Color, a: float) -> void:
	var u := _u
	draw_circle(c, 7.0 * u, Color(accent.darkened(0.2), a))
	draw_polyline(PackedVector2Array([c + Vector2(-3.2, 0.2) * u, c + Vector2(-0.8, 2.6) * u, c + Vector2(3.4, -2.4) * u]), Color(Color.WHITE, a), 1.9 * u, true)


func _rounded(r: Rect2, radius: float, fill: Color, line := Color.TRANSPARENT, width := 0.0) -> void:
	_box_style.bg_color = fill
	_box_style.set_corner_radius_all(int(radius))
	_box_style.border_color = line
	_box_style.set_border_width_all(int(round(width)) if line.a > 0.0 else 0)
	_box_style.anti_aliasing = true
	_box_style.draw(get_canvas_item(), r)


# ---------------------------------------------------------------- Its name


## Where its name is, in the stats (local to the body): tap it to rename it.
## On the Slimes page, the name in the picked slime's row (or the one being
## renamed). Empty if there's none showing.
func _name_rect() -> Rect2:
	if _page == Page.SLIMES:
		var id := _naming_id if _naming else _picked
		for it in _items:
			if it.kind == Kind.ROW and it.arg == id:
				var r := it.rect
				return Rect2(r.position.x + 54.0 * _u, r.position.y + 3.0 * _u, r.size.x - 60.0 * _u, 26.0 * _u)
		return Rect2()
	for it in _items:
		if it.kind == Kind.STATS:
			var r := it.rect
			return Rect2(r.position.x + 5.0 * _u, r.position.y + 4.0 * _u, r.size.x - 10.0 * _u - _treasure_w(), 26.0 * _u)
	return Rect2()


## How much of the stats' top line the treasure you've found takes.
func _treasure_w() -> float:
	if _who().treasure <= 0:
		return 0.0
	var w := UiFont.weight(UiFont.LABEL).get_string_size(str(_who().treasure), HORIZONTAL_ALIGNMENT_LEFT, -1, int(13.0 * _u)).x
	return w + 24.0 * _u


## Starts renaming your slime `id` (the one that's out, for "").
func _start_naming(id := "") -> void:
	if _naming or _closing or (_page != Page.MAIN and _page != Page.SLIMES and _page != Page.VISITOR):
		return
	if _page == Page.VISITOR:
		id = guest_id
	elif id == "" or _page == Page.MAIN:
		id = roster.active_id if roster != null else ""
	_naming = true
	_naming_id = id
	var n := _name_input
	n.text = _name_of(id)
	n.position = _box.position + _name_rect().position  # Where a phone keeps it in view.
	# Selected before the field takes the keyboard, so a phone's keyboard
	# (in a browser, a hidden text box given the name and the selection)
	# types over it too.
	n.select_all_on_focus = true
	n.grab_focus()
	n.edit()
	if _keys != null:
		_keys.start(n.text, 0, n.text.length(), n.max_length)


## Stops typing its name: keeping what you typed (if it's a name, and new)
## or putting the old one back.
func _finish_naming(keep: bool) -> void:
	if not _naming:
		return
	_naming = false
	var n := _name_input
	var typed := SlimeNames.clean(n.text)
	n.unedit()
	n.release_focus()
	if _keys != null:
		_keys.stop()
	if keep and typed != "" and typed != _name_of(_naming_id):
		name_chosen.emit(_naming_id, typed)
		if is_open():
			_relayout(false)  # The list shows names.


## The name of your slime `id`.
func _name_of(id: String) -> String:
	if roster != null and not roster.find(id).is_empty() and id != roster.active_id:
		return roster.find(id)["name"]
	return _slime.pet_name


## Its name (and a pencil: tap to rename it), then its mood.
func _draw_name(o: Vector2, it: Item, accent: Color, a: float) -> void:
	var u := _u
	var p := _palette
	var nr := Rect2(o + _name_rect().position, _name_rect().size)
	if it == _hover and _hover_part == 0:
		_rounded(nr, nr.size.y * 0.5, Color(accent, 0.18 * a))
	var ink := Color(p.ink, a)
	var muted := Color(p.ink, a * 0.55)
	var base_y := nr.position.y + 18.5 * u
	var x := nr.position.x + 7.0 * u
	var nf := UiFont.weight(UiFont.TITLE)
	var ns := int(16.0 * u)
	var shown := _who().pet_name
	draw_string(nf, Vector2(x, base_y), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, ns, ink)
	x += nf.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, ns).x + 6.0 * u
	# A little pencil, leaning.
	var c := Vector2(x + 5.0 * u, base_y - 5.5 * u)
	var d := Vector2(1, -1).normalized()
	draw_line(c - d * 3.0 * u, c + d * 5.5 * u, muted, 3.2 * u, true)
	var side := d.orthogonal() * 1.6 * u
	var tip := c - d * 3.0 * u
	draw_colored_polygon(PackedVector2Array([tip + side, tip - side, tip - d * 3.2 * u]), muted)
	x += 18.0 * u
	# Its mood, as much as fits.
	var mf := UiFont.weight(UiFont.LABEL)
	var ms := int(13.5 * u)
	var room := nr.end.x - 6.0 * u - x
	var mood := _fit(mf, _who().mood(), ms, room)
	if mood != "":
		draw_string(mf, Vector2(x, base_y - 0.5 * u), mood, HORIZONTAL_ALIGNMENT_LEFT, -1, ms, muted)


## The name field while you type: the text (what's selected highlighted), a
## blinking caret, and a tick to save it.
func _draw_name_field(o: Vector2, accent: Color, a: float) -> void:
	var u := _u
	var p := _palette
	var nr := Rect2(o + _name_rect().position, _name_rect().size)
	var line := accent if not p.dark else accent.lightened(0.1)
	_rounded(nr, nr.size.y * 0.5, Color(Color.WHITE if not p.dark else p.paper.lightened(0.08), a), Color(line, a), 2.5 * u)
	var n := _name_input
	var font := UiFont.weight(UiFont.TITLE)
	var fs := int(16.0 * u)
	var base := Vector2(nr.position.x + 12.0 * u, nr.get_center().y + font.get_ascent(fs) * 0.36)
	var text := n.text
	if text == "":
		draw_string(UiFont.weight(UiFont.LABEL), base, "Type a name…", HORIZONTAL_ALIGNMENT_LEFT, -1, int(14.5 * u), Color(p.ink, a * 0.45))
	if n.has_selection():
		var x0 := base.x + font.get_string_size(text.left(n.get_selection_from_column()), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x1 := base.x + font.get_string_size(text.left(n.get_selection_to_column()), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_rounded(Rect2(x0 - 1.0 * u, nr.get_center().y - 9.5 * u, x1 - x0 + 2.0 * u, 19.0 * u), 4.0 * u, Color(accent, 0.3 * a))
	draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(p.ink, a))
	if fmod(_time, 1.0) < 0.6:
		var cx := base.x + font.get_string_size(text.left(n.caret_column), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 1.0 * u
		draw_line(Vector2(cx, nr.get_center().y - 8.5 * u), Vector2(cx, nr.get_center().y + 8.5 * u), Color(p.ink, a), 2.0 * u)
	# The tick (tap it, press Enter or tap anywhere else to keep the name).
	var tc := o + _name_ok_rect().get_center()
	draw_circle(tc, 9.5 * u, Color(line, a))
	var tk := PackedVector2Array([tc + Vector2(-4.2, 0.2) * u, tc + Vector2(-1.2, 3.2) * u, tc + Vector2(4.4, -3.2) * u])
	draw_polyline(tk, Color(1, 1, 1, a), 2.4 * u, true)


## The name field's tick, local to the body.
func _name_ok_rect() -> Rect2:
	var nr := _name_rect()
	return Rect2(nr.end.x - nr.size.y, nr.position.y, nr.size.y, nr.size.y)


## `text` cut short (with "…") to fit `width` pixels.
static func _fit(font: Font, text: String, size: int, width: float) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width:
		return text
	for n in range(text.length() - 1, 0, -1):
		var short := text.left(n).strip_edges() + "…"
		if font.get_string_size(short, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width:
			return short
	return ""


# ---------------------------------------------------------------- The Play page


## A key pressed on the Play page: typing searches, Backspace and Escape
## undo it, Enter plays the highlighted game, the arrows move the highlight
## (or scroll the list). Returns whether it used the key.
func _type(key: InputEventKey) -> bool:
	var searching := _query != ""
	match key.keycode:
		KEY_BACKSPACE:
			if not searching:
				return false  # Back to the first page.
			_query = _query.left(-1)
			_after_type()
			return true
		KEY_ESCAPE:
			if not searching:
				return false  # Closes it.
			_clear_search()
			_relayout(false)
			return true
		KEY_ENTER, KEY_KP_ENTER:
			if searching:
				_play_highlighted()
			return true
		KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT:
			var step := {KEY_UP: -3, KEY_DOWN: 3, KEY_LEFT: -1, KEY_RIGHT: 1}[key.keycode] as int
			if searching:
				_sel = clampi(_sel + step, 0, maxi(0, _rows().size() - 1))
				_show_sel()
			elif absi(step) == 3:
				_scroll_by(signi(step))
			return true
	if key.unicode < 32 or key.ctrl_pressed or key.meta_pressed or key.alt_pressed:
		return false
	var ch := String.chr(key.unicode)
	if _query.length() >= SEARCH_MAX or (ch == " " and not searching):
		return true
	_query += ch
	_after_type()
	return true


## Plays the game highlighted in the search's results.
func _play_highlighted() -> void:
	var rows := _rows()
	if not rows.is_empty() and _pending == null:
		var it := rows[clampi(_sel, 0, rows.size() - 1)]
		_bounce = it
		_bounce_t = 0.0
		_pending = it
		_pending_part = -1
		_pending_t = CLICK_TIME


func _after_type() -> void:
	_sel = 0
	_scroll_to = 0
	_scroll = 0.0
	_relayout(false)


func _clear_search() -> void:
	_query = ""
	_sel = 0
	_scroll = 0.0
	_scroll_to = 0


## Dragging the scroll bar: the thumb's middle follows `y` (window pixels).
func _drag_to_bar(y: float) -> void:
	var th := _thumb_h()
	var t := (y - _box.position.y - _bar.position.y - th * 0.5) / maxf(_bar.size.y - th, 1.0)
	_scroll = clampf(t, 0.0, 1.0) * _max_scroll()
	_scroll_to = roundi(_scroll)


## How tall the scroll bar's thumb is (pixels).
func _thumb_h() -> float:
	return maxf(_bar.size.y * float(_shown_rows()) / maxf(_list_rows, 1.0), 14.0 * _u)


func _scroll_by(rows: int) -> void:
	_scroll_to = clampi(_scroll_to + rows, 0, _max_scroll())


## Rows of the list that fit in its window.
func _shown_rows() -> int:
	var step := _row_step()
	return maxi(1, floori((_list_view.size.y + ROW_GAP * _u) / step + 0.01))


## Whether this page has a list that scrolls (Play, Slimes).
func _has_list() -> bool:
	return _page == Page.PLAY or _page == Page.SLIMES


## How far apart the list's rows are (pixels).
func _row_step() -> float:
	return ((SLIME_ROW_H if _page == Page.SLIMES else ROW_H) + ROW_GAP) * _u


func _max_scroll() -> int:
	return maxi(0, _list_rows - _shown_rows())


## Scrolls so the highlighted match is in view.
func _show_sel() -> void:
	var r := _sel / 3
	if r < _scroll_to:
		_scroll_to = r
	elif r >= _scroll_to + _shown_rows():
		_scroll_to = r - _shown_rows() + 1


## The rows of the list (the games, or what matches your search), in order.
func _rows() -> Array[Item]:
	var out: Array[Item] = []
	for it in _items:
		if it.kind == Kind.ROW:
			out.append(it)
	return out


## Its favorite games: the ones it's fondest of (favourites.gd), then the
## ones it's best at, then the Play list's order.
func _favorites() -> Array[String]:
	var keys: Array = SlimeActivityCatalog.GAMES.keys()
	var fond: Dictionary = _slime.favourites.fondness
	var order := keys.duplicate()
	order.sort_custom(func(x: String, y: String) -> bool:
		var fx := float(fond.get(x, 0.0))
		var fy := float(fond.get(y, 0.0))
		if fx != fy:
			return fx > fy
		var sx := _slime.skills.stars(x)
		var sy := _slime.skills.stars(y)
		if sx != sy:
			return sx > sy
		return keys.find(x) < keys.find(y))
	var out: Array[String] = []
	for g: String in order.slice(0, FAVORITES):
		out.append(g)
	return out


## Every game A-Z; or, for a search, the ones whose names have `query` in
## them, those starting with it first.
func _games(query: String) -> Array[String]:
	var names: Dictionary = SlimeActivityCatalog.GAMES
	var q := query.strip_edges().to_lower()
	var found: Array = []
	for g: String in names:
		var t := String(names[g]).to_lower()
		if q == "":
			found.append([0, t, g])
		elif t.begins_with(q):
			found.append([0, t, g])
		elif (" " + t).contains(" " + q):
			found.append([1, t, g])
		elif t.contains(q):
			found.append([2, t, g])
	found.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0] or (x[0] == y[0] and x[1] < y[1]))
	var out: Array[String] = []
	for f: Array in found:
		out.append(f[2])
	return out


## Lays out the Play page from (`x`, `y`): the search box, its favorites,
## and the list's window (the same size whatever you've typed, so the bubble
## doesn't jump about). Returns the width inside.
func _measure_play(x: float, y: float) -> float:
	var u := _u
	var font := UiFont.weight(UiFont.LABEL)
	var fs := int(13.5 * u)
	var col := 150.0 * u
	for g: String in SlimeActivityCatalog.GAMES:
		var w := 32.0 * u + font.get_string_size(SlimeActivityCatalog.GAMES[g], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 14.0 * u
		if _slime.skills.stars(g) > 0:
			w += SlimeSkills.STARS * 8.0 * u + 8.0 * u
		col = maxf(col, w)
	var inner := 3.0 * col + 2.0 * 6.0 * u
	var tile_h := 82.0 * u
	var list_h := LIST_ROWS * (ROW_H + ROW_GAP) * u - ROW_GAP * u
	var full := 18.0 * u + tile_h + 14.0 * u + 18.0 * u + list_h  # Below the search box.
	for it in _items:
		if it.kind == Kind.SEARCH:
			it.rect = Rect2(x, y, inner, 36.0 * u)
	y += 36.0 * u + 12.0 * u
	if _query == "":
		y += 18.0 * u  # "Its favorites"
		var favs: Array[Item] = []
		for it in _items:
			if it.kind == Kind.FAV:
				favs.append(it)
		var tw := (inner - (favs.size() - 1) * 8.0 * u) / favs.size()
		for i in favs.size():
			favs[i].rect = Rect2(x + i * (tw + 8.0 * u), y, tw, tile_h)
		y += tile_h + 14.0 * u + 18.0 * u  # "All games, A-Z"
		_list_view = Rect2(x, y, inner, list_h)
	else:
		y += 18.0 * u  # "3 found"
		_list_view = Rect2(x, y, inner, full - 18.0 * u)
	var rows := _rows()
	for i in rows.size():
		var it := rows[i]
		it.row = i / 3
		it.home = Rect2(x + (i % 3) * (col + 6.0 * u), _list_view.position.y + it.row * (ROW_H + ROW_GAP) * u, col, ROW_H * u)
	_list_rows = ceili(rows.size() / 3.0)
	_bar = Rect2(_list_view.end.x + 5.0 * u, _list_view.position.y, 4.0 * u, _list_view.size.y) if _list_rows > _shown_rows() else Rect2()
	_scroll_to = clampi(_scroll_to, 0, _max_scroll())
	_scroll = clampf(_scroll, 0.0, float(_max_scroll()))
	return inner


## Moves the list's rows to where it has scrolled.
func _place_rows() -> void:
	var step := _row_step()
	for it in _items:
		if it.kind == Kind.ROW:
			it.rect = Rect2(it.home.position - Vector2(0, _scroll * step), it.home.size)


## How much of row `it` shows in the list's window (it fades out at the edges).
func _row_alpha(it: Item) -> float:
	var top := maxf(it.rect.position.y, _list_view.position.y)
	var bottom := minf(it.rect.end.y, _list_view.end.y)
	return smoothstep(0.55, 1.0, clampf((bottom - top) / it.rect.size.y, 0.0, 1.0))


## The search box's clear button.
func _clear_rect(it: Item) -> Rect2:
	return Rect2(it.rect.end.x - 34.0 * _u, it.rect.position.y, 34.0 * _u, it.rect.size.y)


func _draw_search(o: Vector2, it: Item, accent: Color, a: float) -> void:
	var u := _u
	var p := _palette
	var r := Rect2(o + it.rect.position, it.rect.size)
	var typed := _query != ""
	var line := (accent if not p.dark else accent.lightened(0.1)) if typed or _keys_search else p.rule
	_rounded(r, r.size.y * 0.5, Color(Color.WHITE if not p.dark else p.paper.lightened(0.08), a), Color(line, a), 2.5 * u)
	var muted := Color(p.ink, a * 0.5)
	var c := Vector2(r.position.x + 19.0 * u, r.get_center().y - 1.5 * u)
	draw_arc(c, 5.5 * u, 0.0, TAU, 20, muted, 2.2 * u, true)
	draw_line(c + Vector2(4.0, 4.0) * u, c + Vector2(8.5, 8.5) * u, muted, 2.6 * u, true)
	var font := UiFont.weight(UiFont.LABEL)
	var fs := int(14.5 * u)
	var base := Vector2(r.position.x + 36.0 * u, r.get_center().y + font.get_ascent(fs) * 0.36)
	if not typed:
		draw_string(font, base, "Find a game…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, muted)
		if _keys_search and fmod(_time, 1.0) < 0.6:  # Typing with a phone's keyboard.
			draw_line(Vector2(base.x - 2.0 * u, r.get_center().y - 8.0 * u), Vector2(base.x - 2.0 * u, r.get_center().y + 8.0 * u), Color(p.ink, a), 2.0 * u)
		return
	draw_string(font, base, _query, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(p.ink, a))
	if fmod(_time, 1.0) < 0.6:
		var cx := base.x + font.get_string_size(_query, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 2.0 * u
		draw_line(Vector2(cx, r.get_center().y - 8.0 * u), Vector2(cx, r.get_center().y + 8.0 * u), Color(p.ink, a), 2.0 * u)
	var x := _clear_rect(it)
	var xc := o + x.get_center()
	var hot := it == _hover and _hover_part == 0
	var xk := Color(p.ink, a * (0.85 if hot else 0.45))
	if hot:
		draw_circle(xc, 11.0 * u, Color(accent, 0.25 * a))
	draw_line(xc + Vector2(-4.5, -4.5) * u, xc + Vector2(4.5, 4.5) * u, xk, 2.4 * u, true)
	draw_line(xc + Vector2(4.5, -4.5) * u, xc + Vector2(-4.5, 4.5) * u, xk, 2.4 * u, true)


## A big button for a favorite game (or Surprise me!): its picture, its
## name, and its stars as dots.
func _draw_fav(o: Vector2, it: Item, accent: Color, a: float) -> void:
	var u := _u
	var p := _palette
	_draw_chip(o, it, accent, a)
	var r := Rect2(o + it.rect.position + _lift(it), it.rect.size)
	if it.act == &"surprise" and it != _hover:
		_rounded(r.grow(-2.5 * u), 11.0 * u, Color(accent, 0.12 * a))
	var ic := MenuIcons.texture(it.icon, int(38.0 * u))
	draw_texture(ic, Vector2(r.get_center().x - ic.get_size().x * 0.5, r.position.y + 9.0 * u), Color(1, 1, 1, a))
	var font := UiFont.weight(UiFont.LABEL)
	draw_string(font, Vector2(r.position.x, r.position.y + 62.0 * u), it.label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(12.5 * u), Color(p.ink, a))
	if it.act == &"play":
		var n := SlimeSkills.STARS
		for i in n:
			var dc := Vector2(r.get_center().x + (i - (n - 1) * 0.5) * 7.0 * u, r.end.y - 9.0 * u)
			var gold := Color(1.0, 0.76, 0.2, a) if i < it.stars else Color(p.track, p.track.a * a * 1.5)
			draw_circle(dc, 2.4 * u, gold)


## A game in the list: its picture, name and stars; lit when you point at
## it or it's the match Enter plays.
func _draw_row(o: Vector2, it: Item, accent: Color, a: float) -> void:
	var fade := a * _row_alpha(it)
	if fade <= 0.01:
		return
	if it.act == &"slime":
		_draw_slime_row(o, it, accent, fade)
		return
	var u := _u
	var p := _palette
	var r := Rect2(o + it.rect.position, it.rect.size)
	var rows := _rows()
	var chosen := _query != "" and rows.find(it) == _sel
	if it == _hover or chosen:
		_rounded(r, 9.0 * u, Color(accent, (0.3 if it == _hover else 0.2) * fade))
	var ic := MenuIcons.texture(it.icon, int(21.0 * u))
	draw_texture(ic, Vector2(r.position.x + 6.0 * u, r.get_center().y - ic.get_size().y * 0.5), Color(1, 1, 1, fade))
	var font := UiFont.weight(UiFont.LABEL)
	var fs := int(13.5 * u)
	draw_string(font, Vector2(r.position.x + 32.0 * u, r.get_center().y + font.get_ascent(fs) * 0.36), it.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(p.ink, fade))
	if it.stars > 0:
		for i in SlimeSkills.STARS:
			var sc := Vector2(r.end.x - (SlimeSkills.STARS - 1 - i) * 8.0 * u - 8.0 * u, r.get_center().y)
			var gold := Color(1.0, 0.76, 0.2, fade) if i < it.stars else Color(p.track, p.track.a * fade * 1.5)
			draw_colored_polygon(Shapes.star(sc, 4.3 * u, 1.9 * u, 5), gold)


## The Play page's headings, its scroll bar, and a word when nothing matches.
func _draw_play_extras(o: Vector2, accent: Color, a: float) -> void:
	var u := _u
	var p := _palette
	var font := UiFont.weight(UiFont.LABEL)
	var fs := int(11.0 * u)
	var muted := Color(p.ink, a * 0.55)
	var heads: Array = []
	if _query == "":
		for it in _items:
			if it.kind == Kind.FAV:
				heads.append(["ITS FAVORITES", it.rect.position.y])
				break
		heads.append(["ALL GAMES, A–Z", _list_view.position.y])
	else:
		var n := _rows().size()
		heads.append(["%d FOUND" % n if n != 1 else "1 FOUND", _list_view.position.y])
	for h: Array in heads:
		var at := o + Vector2(_list_view.position.x + 4.0 * u, float(h[1]) - 7.0 * u)
		draw_string(font, at, h[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, muted)
		var w := font.get_string_size(h[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_line(at + Vector2(w + 8.0 * u, -4.0 * u), Vector2(o.x + _list_view.end.x, at.y - 4.0 * u), Color(p.rule, a * 0.6), 2.0 * u)
	if _query != "" and _rows().is_empty():
		draw_string(font, o + Vector2(_list_view.position.x, _list_view.position.y + 24.0 * u), "No game called that… yet!", HORIZONTAL_ALIGNMENT_CENTER, _list_view.size.x, int(14.0 * u), muted)
	_draw_bar(o, accent, a)


## The list's scroll bar, if it needs one.
func _draw_bar(o: Vector2, accent: Color, a: float) -> void:
	var p := _palette
	if _bar.has_area():
		var b := Rect2(o + _bar.position, _bar.size)
		_rounded(b, b.size.x * 0.5, Color(p.track, p.track.a * a))
		var th := _thumb_h()
		var ty := b.position.y + (b.size.y - th) * (_scroll / maxf(1.0, _max_scroll()))
		_rounded(Rect2(b.position.x, ty, b.size.x, th), b.size.x * 0.5, Color(accent.darkened(0.15), 0.8 * a))


# ---------------------------------------------------------------- The Slimes page


## Lays out the Slimes page from (`x`, `y`): Adopt, the list of your slimes
## (SLIME_ROWS at a time; it scrolls), then the picked one's buttons (or the
## goodbye question). Returns [the width inside, where it ends].
func _measure_slimes(x: float, y: float) -> Vector2:
	var u := _u
	var chips: Array[Item] = []
	var adopt: Item = null
	for it in _items:
		if it.kind == Kind.CHIP:
			if it.act == &"adopt":
				adopt = it
			else:
				chips.append(it)
	var inner := 330.0 * u
	var cols := 2 if chips.size() == 4 else chips.size()
	var need := 0.0
	for it in chips:
		need = maxf(need, _chip_width(it))
	inner = maxf(inner, need * cols + (cols - 1) * 8.0 * u)
	if adopt != null:
		inner = maxf(inner, _chip_width(adopt))
		adopt.rect = Rect2(x, y, inner, 46.0 * u)
	y += 46.0 * u + 14.0 * u + 18.0 * u  # "Your N slimes"
	var rows := _rows()
	var step := _row_step()
	_list_view = Rect2(x, y, inner, clampi(rows.size(), 1, SLIME_ROWS) * step - ROW_GAP * u)
	for i in rows.size():
		rows[i].row = i
		rows[i].home = Rect2(x, y + i * step, inner, SLIME_ROW_H * u)
	_list_rows = rows.size()
	_bar = Rect2(_list_view.end.x + 5.0 * u, _list_view.position.y, 4.0 * u, _list_view.size.y) if _list_rows > _shown_rows() else Rect2()
	_scroll_to = clampi(_scroll_to, 0, _max_scroll())
	_scroll = clampf(_scroll, 0.0, float(_max_scroll()))
	y = _list_view.end.y + 12.0 * u
	if _asking():
		y += 24.0 * u  # The question.
	if not chips.is_empty():
		# One row of them, or two rows of two.
		var cw := (inner - (cols - 1) * 8.0 * u) / cols
		for i in chips.size():
			chips[i].rect = Rect2(x + (i % cols) * (cw + 8.0 * u), y + (i / cols) * 48.0 * u, cw, 40.0 * u)
		y += ceili(chips.size() / float(cols)) * 48.0 * u - 8.0 * u
	return Vector2(inner, y)


## The snapshot of your slime `rec`: its record's, or (the one that's out)
## as it is right now.
func _pet_of(rec: Dictionary) -> Dictionary:
	if rec["id"] == roster.active_id:
		return _slime.snapshot()
	if rec["id"] == guest_id and guest != null:
		return guest.snapshot()
	return rec["pet"]


static func _preview_color(i: int) -> Color:
	return Color(0.82, 0.74, 1.0) if i == Slime.RAINBOW else Slime.COLORS[clampi(i, 0, Slime.COLORS.size() - 1)]


## Where row `it`'s picture goes, local to the list's window.
func _preview_spot(it: Item) -> Rect2:
	return Rect2(it.rect.position - _list_view.position + Vector2(3.0, 2.0) * _u, Vector2(46.0 * _u, it.rect.size.y - 4.0 * _u))


## Pictures of the slimes in view (and the next one): drawn afresh when
## which ones, or how they look, changes; otherwise just moved as it scrolls.
## Whether the Slimes page is asking a yes-or-no question.
func _asking() -> bool:
	return _confirm_bye or (_confirm_adopt and roster != null and not roster.is_full())


## The goodbye button stays off for BYE_WAIT seconds after the question
## comes up, counting down on its label, so a slime can't be let go by a
## double click.
func _wait_label(it: Item) -> void:
	var left := ceili(BYE_WAIT - _confirm_t)
	it.off = left > 0
	it.label = "Goodbye (%d)" % left if left > 0 else "Goodbye"


func _count_down(delta: float) -> void:
	_confirm_t += delta
	for it in _items:
		if it.act == &"bye_yes":
			_wait_label(it)


func _show_slimes() -> void:
	if roster == null:
		return
	var rows := _rows()
	var from := clampi(floori(_scroll), 0, maxi(0, rows.size() - 1))
	var to := mini(rows.size(), from + _shown_rows() + 1)
	var key := "%d|" % from
	var pets: Array[Dictionary] = []
	var spots: Array[Rect2] = []
	for i in range(from, to):
		var pet := _pet_of(roster.find(rows[i].arg))
		pets.append(pet)
		key += "%s,%s,%s;" % [rows[i].arg, pet.get("hat", ""), pet.get("color", 0)]
		spots.append(_preview_spot(rows[i]))
	if key == _preview_key:
		_showcase.move_to(spots)
		return
	_preview_key = key
	_preview_from = from
	var designs: Array[HatDesign] = []
	var colors: Array[Color] = []
	for pet in pets:
		designs.append(HatCatalog.make(str(pet.get("hat", ""))))
		colors.append(_preview_color(int(pet.get("color", 0))))
	_showcase.show_slimes(designs, spots, Vector2i(_list_view.size.ceil()), colors, clampf(1.2 * _u, 1.0, 3.0))
	_showcase.render_target_update_mode = SubViewport.UPDATE_ALWAYS


## A slime in the list: its name (and OUT NOW for the one that's out), and
## its stats as three small bars. Its picture is drawn over the list after.
func _draw_slime_row(o: Vector2, it: Item, accent: Color, fade: float) -> void:
	var u := _u
	var p := _palette
	var r := Rect2(o + it.rect.position, it.rect.size)
	if it.arg == _picked:
		_rounded(r, 12.0 * u, Color(accent, 0.2 * fade), Color(accent, 0.75 * fade), 2.0 * u)
	elif it == _hover:
		_rounded(r, 12.0 * u, Color(accent, 0.12 * fade))
	var x := r.position.x + 58.0 * u
	if _naming and it.arg == _naming_id:
		_draw_name_field(o, accent, fade)
	else:
		var nf := UiFont.weight(UiFont.TITLE)
		var ns := int(15.0 * u)
		var shown := _fit(nf, it.label, ns, r.end.x - x - 80.0 * u)
		draw_string(nf, Vector2(x, r.position.y + 21.0 * u), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, ns, Color(p.ink, fade))
		var badge := "OUT NOW" if it.on else ("VISITING" if it.arg == guest_id else "")
		if badge != "":
			var bf := UiFont.weight(UiFont.SMALL)
			var bs := int(9.5 * u)
			var bx := x + nf.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, ns).x + 8.0 * u
			var bw := bf.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, bs).x + 12.0 * u
			var bc := accent if it.on else _preview_color(int(_pet_of(roster.find(it.arg)).get("color", 0))).darkened(0.25)
			_rounded(Rect2(bx, r.position.y + 9.0 * u, bw, 15.0 * u), 7.5 * u, Color(bc, 0.9 * fade))
			draw_string(bf, Vector2(bx + 6.0 * u, r.position.y + 20.0 * u), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, bs, Color(1, 1, 1, fade))
	var pet := _pet_of(roster.find(it.arg))
	var values := [float(pet.get("happiness", 0.0)), float(pet.get("fullness", 0.0)), float(pet.get("energy", 0.0))]
	var cols := [Color(1.0, 0.45, 0.62), Color(1.0, 0.62, 0.3), Color(0.45, 0.7, 1.0)]
	var w3 := (r.end.x - 12.0 * u - x - 2.0 * 10.0 * u) / 3.0
	var cy := r.end.y - 12.0 * u
	for i in 3:
		var bx := x + i * (w3 + 10.0 * u)
		draw_circle(Vector2(bx + 3.5 * u, cy), 3.5 * u, Color(cols[i], fade))
		var bar := Rect2(bx + 10.0 * u, cy - 3.0 * u, w3 - 10.0 * u, 6.0 * u)
		_rounded(bar, 3.0 * u, Color(Color.WHITE if not p.dark else p.paper.lightened(0.1), fade))
		var fill := bar
		fill.size.x = maxf(bar.size.y, bar.size.x * clampf(values[i] / 100.0, 0.0, 1.0))
		_rounded(fill, 3.0 * u, Color(cols[i], fade))


## The Slimes page's heading, the slimes' pictures and faces, the scroll
## bar, and the goodbye question.
func _draw_slimes_extras(o: Vector2, accent: Color, a: float) -> void:
	if roster == null:
		return
	var u := _u
	var p := _palette
	var font := UiFont.weight(UiFont.LABEL)
	var fs := int(11.0 * u)
	var muted := Color(p.ink, a * 0.55)
	var head := "YOUR %d SLIMES" % roster.size() if roster.size() != 1 else "YOUR SLIME"
	var at := o + Vector2(_list_view.position.x + 4.0 * u, _list_view.position.y - 7.0 * u)
	draw_string(font, at, head, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, muted)
	var hw := font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_line(at + Vector2(hw + 8.0 * u, -4.0 * u), Vector2(o.x + _list_view.end.x, at.y - 4.0 * u), Color(p.rule, a * 0.6), 2.0 * u)
	# Their pictures, then their faces on them.
	var view := Rect2(o + _list_view.position, _list_view.size)
	var tex := _showcase.get_texture()
	var src := Rect2(Vector2.ZERO, _list_view.size).intersection(Rect2(Vector2.ZERO, tex.get_size()))
	draw_texture_rect_region(tex, Rect2(view.position, src.size), src, Color(1, 1, 1, a))
	var rows := _rows()
	for k in range(_preview_from, mini(rows.size(), _preview_from + _shown_rows() + 1)):
		if k < 0 or k - _preview_from >= _showcase._designs.size():
			continue
		var fade := a * _row_alpha(rows[k])
		if fade <= 0.05:
			continue
		var f := _showcase.face(k - _preview_from)
		var ink := Color(0.16, 0.12, 0.2, fade)
		var er: float = f[3]
		for e: Vector2 in [f[0], f[1]]:
			var c := view.position + e
			if not view.has_point(c):
				continue
			draw_colored_polygon(Shapes.ellipse(c, er * 0.8, er * 1.15, 0.0, 14), ink)
			draw_circle(c + Vector2(-0.3, -0.45) * er, er * 0.32, Color(1, 1, 1, fade))
		var m := view.position + (f[2] as Vector2)
		if view.has_point(m):
			draw_arc(m + Vector2(0, -er * 0.9), er * 0.9, 0.5, PI - 0.5, 8, ink, maxf(1.0, er * 0.35), true)
	_draw_bar(o, accent, a)
	var ask := ""
	if _confirm_adopt and not roster.is_full():
		ask = "Adopt a new slime? It comes out at once."
	elif _confirm_bye:
		var who: String = roster.find(_picked)["name"] if not roster.find(_picked).is_empty() else ""
		ask = "Say goodbye to %s for good?" % who
	if ask != "":
		draw_string(UiFont.weight(UiFont.LABEL), o + Vector2(_list_view.position.x, _list_view.end.y + 30.0 * u), ask, HORIZONTAL_ALIGNMENT_CENTER, _list_view.size.x, int(14.0 * u), Color(p.ink, a))


# ---------------------------------------------------------------- A phone's keyboard (web)


## Tells the page where a tap brings a phone's keyboard up: the name (in the
## stats, or the one being typed, but not its tick), Rename on the Slimes
## page, and the search box (but not its clear button).
func _aim_keys() -> void:
	if _keys == null:
		return
	var spots: Array[Rect2] = []
	var kinds := PackedStringArray()
	if visible and not _closing:
		var o := _box.position
		var nr := _name_rect()
		if _naming:
			nr.size.x -= nr.size.y
		if nr.has_area() and (_page != Page.SLIMES or _naming):
			spots.append(Rect2(o + nr.position, nr.size))
			kinds.append("name")
		for it in _items:
			if it.act == &"rename_row" and not _naming:
				spots.append(Rect2(o + it.rect.position, it.rect.size))
				kinds.append("name")
			elif it.kind == Kind.SEARCH:
				var r := it.rect
				if _query != "":
					r.size.x -= _clear_rect(it).size.x
				spots.append(Rect2(o + r.position, r.size))
				kinds.append("search")
	_keys.aim(spots, kinds)


func _keys_changed(text: String, from: int, to: int) -> void:
	if _naming:
		var n := _name_input
		n.text = text.left(n.max_length)
		n.caret_column = mini(to, n.text.length())
		if from != to:
			n.select(from, to)
		else:
			n.deselect()
	elif _keys_search:
		var q := text.strip_edges(true, false).left(SEARCH_MAX)
		if q != _query:
			_query = q
			_after_type()


func _keys_submitted() -> void:
	if _naming:
		_finish_naming(true)
	elif _keys_search:
		_stop_search_keys()
		if _query != "":
			_play_highlighted()


func _keys_cancelled() -> void:
	if _naming:
		_finish_naming(false)
	elif _keys_search:
		_stop_search_keys()
		_clear_search()
		_relayout(false)


## The keyboard went away (you tapped somewhere else, or its Done).
func _keys_closed() -> void:
	if _naming:
		_finish_naming(true)
	_keys_search = false


func _stop_search_keys() -> void:
	if _keys_search:
		_keys_search = false
		_keys.stop()
