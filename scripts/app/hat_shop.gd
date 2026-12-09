class_name HatShop
extends Window
## The hat shop: a little window with a card for every hat, and one for no
## hat, each showing it on a little slime head (hats/hat_showcase.gd). Click
## a card to put that hat on. It only reports the choice (hat_chosen);
## main.gd puts it on the slime.
##
## On the desktop it's a window of its own (with the OS's title bar); in a
## browser it floats inside the page, and a tap outside it closes it
## (main.gd sees those). It's
## drawn at the monitor's UI scale, in the light or dark palette.
##
## It fits the screen it's on: as many cards to a row as fit (2 to 5, cards
## a little smaller if that fits one more), and if they're still taller
## than the screen, it scrolls (drag it, or the mouse wheel). A card is
## picked when it's let go of without dragging, so a scroll doesn't pick
## one.

signal hat_chosen(id: String)

const CARD := Vector2(150.0, 150.0)  # At UI scale 1.
const MIN_CARD := 0.85  # Smallest the cards shrink to (share of CARD) to fit one more to a row.
const GAP := 12.0
const PAD := 16.0
const HEADER := 46.0
const LABEL := 30.0  # The strip at the bottom of a card with the hat's name.
const MARGIN := 10.0  # Kept clear round it, inside the page or screen.
const TITLE := 30.0  # Its title bar in a browser (the theme's), above its content.
const DRAG := 10.0  # How far a press moves before it's a scroll, not a pick.

var _designs: Array[HatDesign] = []
var _columns := 3
var _current := ""
var _hover := -1
var _palette := UiPalette.light()
var _accent := Color(0.37, 0.84, 0.63)
var _u := 1.0
var _card_size := CARD  # At UI scale 1.
var _content := Vector2i.ZERO  # All the cards and the header, pixels.
var _scroll := 0.0  # How far it's scrolled down, pixels.
var _press := Vector2.INF  # Where a press started, in the window (INF: none).
var _pressed_card := -1
var _dragged := false
var _board := Control.new()
var _showcase := HatShowcase.new()


func _init() -> void:
	title = "Hat Shop"
	unresizable = true
	transient = true
	wrap_controls = false
	visible = false
	_designs.append(null)  # No hat.
	_designs.append_array(HatCatalog.all())
	add_child(_showcase)
	add_child(_board)
	_board.mouse_filter = Control.MOUSE_FILTER_STOP
	_board.draw.connect(_draw_board)
	_board.gui_input.connect(_on_input)
	_board.mouse_exited.connect(func() -> void: _set_hover(-1))
	close_requested.connect(hide)


## Opens it (or brings it up to date if it's open), styled with `palette`
## at UI scale `u`, with the slime's `color` and the hat it has on.
func open(palette: UiPalette, u: float, color: Color, wearing: String) -> void:
	_palette = palette
	_u = u
	_accent = color
	_current = wearing
	var room := _room()
	_layout(room.size.x / u)
	var rows := ceili(_designs.size() / float(_columns))
	var logical := Vector2(PAD * 2.0 + _columns * _card_size.x + (_columns - 1) * GAP, HEADER + rows * _card_size.y + (rows - 1) * GAP + PAD)
	_content = Vector2i((logical * u).ceil())
	var px := Vector2i(_content.x, mini(_content.y, int(room.size.y)))
	_scroll = clampf(_scroll, 0.0, _content.y - px.y)
	theme = _make_theme(palette, u)
	_board.size = _content
	_board.position.y = -_scroll
	var spots: Array[Rect2] = []
	for i in _designs.size():
		var r := _card(i)
		spots.append(Rect2(r.position - _grid().position, Vector2(r.size.x, r.size.y - LABEL * u)))
	_showcase.show_hats(_designs, spots, Vector2i(_grid().size.ceil()), color, clampf(1.5 * u, 1.2, 4.0))
	_board.queue_redraw()
	var at := room.position + (room.size - px) / 2
	if visible:
		size = px
		if _embedded():
			position = at
		return
	if _embedded():
		popup(Rect2i(at, px))
	else:
		popup_centered(px)


## Updates which hat it shows as worn.
func set_wearing(id: String) -> void:
	_current = id
	_board.queue_redraw()


## How many cards to a row, for `n` cards, with room for `most`: 3 to
## `most` (2 if that's all there's room for), whichever leaves the fewest
## gaps in the last row (the most columns, so the fewest rows, if that's a
## tie).
static func columns_for(n: int, most := 5) -> int:
	if most < 3:
		return 2
	var best := 3
	for c in range(4, most + 1):
		if (c - n % c) % c <= (best - n % best) % best:
			best = c
	return best


## Picks the columns and card size for `width` (UI units) of room.
func _layout(width: float) -> void:
	var most := 5
	while most > 2 and _row_width(most, MIN_CARD) > width:
		most -= 1
	_columns = columns_for(_designs.size(), most)
	var fit := (width - PAD * 2.0 - (_columns - 1) * GAP) / (_columns * CARD.x)
	_card_size = CARD * clampf(fit, MIN_CARD, 1.0)


static func _row_width(columns: int, card: float) -> float:
	return PAD * 2.0 + columns * CARD.x * card + (columns - 1) * GAP


## Whether it floats inside the game's window (in a browser), so that a tap
## or click outside it reaches the game, which then closes it.
func is_floating() -> bool:
	return _embedded()


func _embedded() -> bool:
	return get_tree() != null and get_tree().root.gui_embed_subwindows


## Where its content can go, pixels: inside the page, or on the screen it's
## on, below its title bar.
func _room() -> Rect2i:
	var m := int(MARGIN * _u)
	if _embedded():
		var page := Rect2i(Vector2i.ZERO, get_tree().root.size)
		var top := int((TITLE + MARGIN) * _u)
		return Rect2i(page.position + Vector2i(m, top), page.size - Vector2i(2 * m, top + m))
	var screen := DisplayServer.screen_get_usable_rect(current_screen if visible else DisplayServer.window_get_current_screen())
	return screen.grow_individual(-m, -int((TITLE + MARGIN) * _u), -m, -m)  # Room for the OS's title bar.


## Card `i`'s rectangle, window pixels.
func _card(i: int) -> Rect2:
	var col := i % _columns
	var row := i / _columns
	var at := Vector2(PAD + col * (_card_size.x + GAP), HEADER + row * (_card_size.y + GAP))
	return Rect2(at * _u, _card_size * _u)


## Round all the cards, window pixels (where the pictures are drawn).
func _grid() -> Rect2:
	var r := _card(0)
	for i in _designs.size():
		r = r.merge(_card(i))
	return r


func _card_at(p: Vector2) -> int:
	for i in _designs.size():
		if _card(i).has_point(p):
			return i
	return -1


func _id(i: int) -> String:
	return _designs[i].id if _designs[i] != null else ""


func _on_input(event: InputEvent) -> void:
	var touch := event.device == InputEvent.DEVICE_ID_EMULATION  # A finger, not a mouse.
	var motion := event as InputEventMouseMotion
	if motion:
		if _press != Vector2.INF:
			# Drags scroll it (only once they've gone far enough not to be a
			# shaky tap).
			_dragged = _dragged or motion.global_position.distance_to(_press) > DRAG * _u
			if _dragged:
				_scroll_by(-motion.relative.y)
		if not touch:
			_set_hover(_card_at(motion.position))
		return
	var button := event as InputEventMouseButton
	if button == null or not button.pressed and button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_scroll_by((-1.0 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0) * 60.0 * _u * maxf(button.factor, 1.0))
		_set_hover(-1)
	elif button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_press = button.global_position
			_pressed_card = _card_at(button.position)
			_dragged = false
			return
		var i := _card_at(button.position)
		if _press != Vector2.INF and not _dragged and i >= 0 and i == _pressed_card:
			_current = _id(i)
			_board.queue_redraw()
			hat_chosen.emit(_current)
		_press = Vector2.INF
		if touch:
			_set_hover(-1)


## Scrolls by `dy` pixels (down), as far as there's more to see.
func _scroll_by(dy: float) -> void:
	var most := maxf(_content.y - size.y, 0.0)
	var to := clampf(_scroll + dy, 0.0, most)
	if to != _scroll:
		_scroll = to
		_board.position.y = -_scroll
		_board.queue_redraw()


func _set_hover(i: int) -> void:
	if i != _hover:
		_hover = i
		_board.queue_redraw()


func _draw_board() -> void:
	var u := _u
	var p := _palette
	var font := ThemeDB.fallback_font
	_board.draw_rect(Rect2(Vector2.ZERO, _board.size), p.paper)
	_board.draw_string(font, Vector2(PAD * u, 30.0 * u), "Pick a hat for your slime!", HORIZONTAL_ALIGNMENT_LEFT, -1, int(17.0 * u), p.ink)
	var card_bg := p.paper.darkened(0.04) if not p.dark else p.paper.lightened(0.05)
	for i in _designs.size():
		var r := _card(i)
		var worn := _id(i) == _current
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(int(12.0 * u))
		box.bg_color = Color(_accent, 0.28).blend(card_bg) if worn else card_bg
		if worn or i == _hover:
			box.border_color = _accent.darkened(0.25) if not p.dark else _accent
			box.set_border_width_all(maxi(2, roundi(2.0 * u)))
		else:
			box.border_color = p.rule
			box.set_border_width_all(maxi(1, roundi(u)))
		box.draw(_board.get_canvas_item(), r)
	_board.draw_texture(_showcase.get_texture(), _grid().position)
	for i in _designs.size():
		var r := _card(i)
		var name := _designs[i].title if _designs[i] != null else "No Hat"
		var size := int(14.0 * u)
		var base := r.end.y - (LABEL * 0.5 - 5.0) * u
		_board.draw_string(font, Vector2(r.position.x, base), name, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, size, p.ink)
		if _id(i) == _current:
			_board.draw_string(font, Vector2(r.position.x + 10.0 * u, r.position.y + 20.0 * u), "Wearing", HORIZONTAL_ALIGNMENT_LEFT, -1, int(11.0 * u), p.ink)
	# A scroll bar, when there's more than fits.
	var shown := float(size.y)
	if _content.y > shown + 0.5:
		var bar := shown * shown / _content.y
		var y := _scroll + _scroll / (_content.y - shown) * (shown - bar)
		var w := 4.0 * u
		var thumb := Rect2(_board.size.x - w - 3.0 * u, y + 3.0 * u, w, bar - 6.0 * u)
		var knob := StyleBoxFlat.new()
		knob.bg_color = Color(p.ink, 0.35)
		knob.set_corner_radius_all(int(w * 0.5))
		knob.draw(_board.get_canvas_item(), thumb)


func _process(_delta: float) -> void:
	if visible:
		_board.queue_redraw()  # The pictures move.


## The frame drawn round it in a browser (on the desktop the OS draws it).
static func _make_theme(p: UiPalette, u: float) -> Theme:
	var th := Theme.new()
	var frame := StyleBoxFlat.new()
	frame.bg_color = p.paper.darkened(0.06) if not p.dark else p.paper.lightened(0.06)
	frame.border_color = p.rule
	frame.set_border_width_all(maxi(1, roundi(u)))
	frame.set_corner_radius_all(int(10.0 * u))
	frame.expand_margin_top = 30.0 * u
	frame.expand_margin_left = 4.0 * u
	frame.expand_margin_right = 4.0 * u
	frame.expand_margin_bottom = 4.0 * u
	frame.shadow_color = p.shadow
	frame.shadow_size = int(10.0 * u)
	th.set_stylebox("embedded_border", "Window", frame)
	th.set_stylebox("embedded_unfocused_border", "Window", frame)
	th.set_color("title_color", "Window", p.ink)
	th.set_font_size("title_font_size", "Window", int(15.0 * u))
	th.set_constant("title_height", "Window", int(30.0 * u))
	th.set_constant("close_h_offset", "Window", int(22.0 * u))
	th.set_constant("close_v_offset", "Window", int(20.0 * u))
	th.set_icon("close", "Window", _close_icon(p.ink, u, 0.7))
	th.set_icon("close_pressed", "Window", _close_icon(p.ink, u, 1.0))
	return th


## An x for the close button in `ink`, sharp at UI scale `u`.
static func _close_icon(ink: Color, u: float, alpha: float) -> ImageTexture:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16"><path d="M4.5 4.5l7 7M11.5 4.5l-7 7" stroke="#%s" stroke-opacity="%s" stroke-width="1.8" stroke-linecap="round"/></svg>' % [ink.to_html(false), alpha]
	var img := Image.new()
	img.load_svg_from_string(svg, u)
	return ImageTexture.create_from_image(img)
