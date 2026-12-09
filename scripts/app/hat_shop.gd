class_name HatShop
extends Window
## The hat shop: a little window with a card for every hat, and one for no
## hat, each showing it on a little slime head (hats/hat_showcase.gd). Click
## a card to put that hat on. It only reports the choice (hat_chosen);
## main.gd puts it on the slime.
##
## On the desktop it's a window of its own (with the OS's title bar); in a
## browser it floats inside the page. It's drawn at the monitor's UI scale,
## in the light or dark palette.

signal hat_chosen(id: String)

const CARD := Vector2(150.0, 150.0)  # At UI scale 1.
const GAP := 12.0
const PAD := 16.0
const HEADER := 46.0
const LABEL := 30.0  # The strip at the bottom of a card with the hat's name.

var _designs: Array[HatDesign] = []
var _columns := 3
var _current := ""
var _hover := -1
var _palette := UiPalette.light()
var _accent := Color(0.37, 0.84, 0.63)
var _u := 1.0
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
	_columns = columns_for(_designs.size())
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
	var rows := ceili(_designs.size() / float(_columns))
	var logical := Vector2(PAD * 2.0 + _columns * CARD.x + (_columns - 1) * GAP, HEADER + rows * CARD.y + (rows - 1) * GAP + PAD)
	var px := Vector2i((logical * u).ceil())
	theme = _make_theme(palette, u)
	_board.size = px
	var spots: Array[Rect2] = []
	for i in _designs.size():
		var r := _card(i)
		spots.append(Rect2(r.position - _grid().position, Vector2(r.size.x, r.size.y - LABEL * u)))
	_showcase.show_hats(_designs, spots, Vector2i(_grid().size.ceil()), color, clampf(1.5 * u, 1.2, 4.0))
	_board.queue_redraw()
	if visible:
		size = px
		return
	popup_centered(px)


## Updates which hat it shows as worn.
func set_wearing(id: String) -> void:
	_current = id
	_board.queue_redraw()


## How many cards to a row, for `n` cards: 3 to 5, whichever leaves the
## fewest gaps in the last row (the fewest columns, if that's a tie).
static func columns_for(n: int) -> int:
	var best := 3
	for c in range(4, 6):
		if (c - n % c) % c < (best - n % best) % best:
			best = c
	return best


## Card `i`'s rectangle, window pixels.
func _card(i: int) -> Rect2:
	var col := i % _columns
	var row := i / _columns
	var at := Vector2(PAD + col * (CARD.x + GAP), HEADER + row * (CARD.y + GAP))
	return Rect2(at * _u, CARD * _u)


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
	if event is InputEventMouseMotion:
		_set_hover(_card_at(event.position))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var i := _card_at(event.position)
		if i >= 0:
			_current = _id(i)
			_board.queue_redraw()
			hat_chosen.emit(_current)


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
