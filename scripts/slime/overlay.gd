class_name SlimeOverlay
extends Node2D
## The 2D things drawn over the slime: its speech and thought bubbles and
## the "!" when it spots a snack. (Its stats are in its menu.)
## It's a child of the slime, so local coordinates are relative to its feet.
## Everything is kept on screen, and `ui_rects` tells the click-through region
## where the bubbles are.

var ui_rects: Array[Rect2] = []

var ui: float:
	get:
		return _s.ui
var world: Rect2:
	get:
		return _s.world
var px: float:
	get:
		return _s.body.px
var pal: UiPalette:
	get:
		return _s.palette

var _s: Slime
var _speech_box := Rect2()
var _thought_c := Vector2.ZERO
var _notice_c := Vector2.ZERO
var _style := StyleBoxFlat.new()


func _init(slime: Slime) -> void:
	_s = slime
	z_index = 10


## Top of the slime (its hat, if it's wearing one), in local coordinates.
func _top() -> Vector2:
	return _s.top() - _s.position


## Works out where the bubbles go (in local coordinates), kept on screen.
## Call it after the body has moved this frame.
func layout() -> void:
	ui_rects.clear()
	var top := _top()
	var hw := SlimeShape.HALF_W * px
	_speech_box = Rect2()
	if _s.speech.say_time > 0.0 and _s.show_bubbles:
		var font := ThemeDB.fallback_font
		var fs := int(14.0 * ui)
		var text_size := font.get_multiline_string_size(_s.speech.text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
		var size := text_size + Vector2(24.0, 16.0) * ui
		_speech_box = _fit(Rect2(top + Vector2(-size.x * 0.5, -16.0 * ui - size.y), size))
		ui_rects.append(Rect2(_speech_box.position, _speech_box.size + Vector2(0, 12.0 * ui)).grow(4.0 * ui))
	elif _s.speech.thought_time > 0.0 and _s.show_bubbles:
		_thought_c = top + Vector2(hw * 0.75, -30.0 * ui)
		var r := 17.0 * ui
		var box := _fit(Rect2(_thought_c - Vector2(r, r), Vector2(r, r) * 2.0))
		_thought_c = box.get_center()
		ui_rects.append(box.merge(Rect2(top + Vector2(0.0, -12.0 * ui), Vector2(hw * 0.6, 12.0 * ui))).grow(4.0 * ui))
	if _s.feelings.notice > 0.0:
		_notice_c = top + Vector2(0.0, -16.0 * ui)
		ui_rects.append(Rect2(_notice_c - Vector2(10.0, 26.0) * ui, Vector2(20.0, 30.0) * ui))
	var d := world.end.y - _s.position.y
	if d < 260.0 * px:
		var w := maxf(_s.body.rect.size.x * 0.55, hw) * 1.1
		ui_rects.append(Rect2(Vector2(-w, d - 6.0 * px), Vector2(w * 2.0, 7.0 * px)))


func _fit(r: Rect2) -> Rect2:
	var g := r
	g.position += _s.position
	var lo := world.position + Vector2.ONE * 6.0
	var hi := world.end - g.size - Vector2.ONE * 6.0
	g.position = g.position.clamp(lo, hi.max(lo))
	g.position -= _s.position
	return g


func _draw() -> void:
	var ci := self
	var col := _s.body_color()
	var font := ThemeDB.fallback_font
	var edge := pal.edge(col)
	if _s.feelings.notice > 0.0:
		var pop := 1.0 + sin(clampf((0.6 - _s.feelings.notice) / 0.2, 0.0, 1.0) * PI) * 0.4
		var fs := int(22.0 * ui * pop)
		var p := _notice_c + Vector2(-0.25 * fs, 0.0)
		ci.draw_string_outline(font, p, "!", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(6.0 * ui), pal.mark)
		ci.draw_string(font, p, "!", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.45, 0.3))

	if _speech_box.has_area():
		_draw_speech(ci, edge, minf(1.0, _s.speech.say_time * 3.0))
	elif _s.speech.thought_time > 0.0 and _s.show_bubbles:
		_draw_thought(ci, edge, minf(1.0, _s.speech.thought_time * 3.0))


func _bubble_style(a: float, edge: Color) -> StyleBoxFlat:
	_style.bg_color = Color(pal.paper, 0.95 * a)
	_style.border_color = Color(edge, 0.7 * a)
	_style.set_border_width_all(maxi(1, int(2.0 * ui)))
	_style.set_corner_radius_all(int(12.0 * ui))
	_style.shadow_color = Color(pal.shadow, pal.shadow.a * a)
	_style.shadow_size = int(4.0 * ui)
	_style.shadow_offset = Vector2(0, 2.0 * ui)
	_style.anti_aliasing = true
	return _style


func _draw_speech(ci: CanvasItem, edge: Color, a: float) -> void:
	var r := _speech_box
	var tail_x := clampf(_top().x, r.position.x + 14.0 * ui, r.end.x - 14.0 * ui)
	var tail := PackedVector2Array([Vector2(tail_x - 7.0 * ui, r.end.y - 2.0), Vector2(tail_x + 7.0 * ui, r.end.y - 2.0), Vector2(tail_x, r.end.y + 10.0 * ui)])
	ci.draw_colored_polygon(tail, Color(edge, 0.7 * a))
	_bubble_style(a, edge).draw(ci.get_canvas_item(), r)
	var inner := PackedVector2Array([tail[0] + Vector2(2.0 * ui, -2.0), tail[1] + Vector2(-2.0 * ui, -2.0), tail[2] + Vector2(0, -3.0 * ui)])
	ci.draw_colored_polygon(inner, Color(pal.paper, 0.95 * a))
	var font := ThemeDB.fallback_font
	var fs := int(14.0 * ui)
	var y := r.position.y + 8.0 * ui + font.get_ascent(fs)
	ci.draw_multiline_string(font, Vector2(r.position.x, y), _s.speech.text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, -1, Color(pal.ink, a))


func _draw_thought(ci: CanvasItem, edge: Color, a: float) -> void:
	var c := _thought_c
	var r := 17.0 * ui
	var fill := Color(pal.paper, 0.95 * a)
	var line := Color(edge, 0.6 * a)
	var top := _top()
	for i in 2:
		var p := top.lerp(c, 0.3 + i * 0.25) + Vector2(0, -4.0 * ui)
		var pr := (2.5 + i * 1.5) * ui
		ci.draw_circle(p, pr + 1.5 * ui, line)
		ci.draw_circle(p, pr, fill)
	ci.draw_circle(c, r + 1.5 * ui, line)
	ci.draw_circle(c, r, fill)
	match _s.speech.thought:
		"food", "full":
			# The snack it's waiting for, if one is hanging there.
			var waiting := _s.appetite.nearest(true, false) if _s.speech.thought == "food" else null
			var kind := waiting.kind if waiting != null else Food.Kind.APPLE
			Food.draw_food(ci, kind, c + Vector2(0, 1.5 * ui), 8.0 * ui, 0.0, Color(1, 1, 1, a))
			if _s.speech.thought == "full":
				var no := Color(0.88, 0.2, 0.25, a)
				ci.draw_arc(c, 12.0 * ui, 0.0, TAU, 24, no, 2.5 * ui, true)
				ci.draw_line(c + Vector2(-8.5, -8.5) * ui, c + Vector2(8.5, 8.5) * ui, no, 2.5 * ui, true)
		"sleep":
			ci.draw_circle(c + Vector2(-2.0, 1.0) * ui, 8.0 * ui, Color(1.0, 0.85, 0.35, a))
			ci.draw_circle(c + Vector2(2.0, -2.0) * ui, 7.0 * ui, fill)
			ci.draw_string(ThemeDB.fallback_font, c + Vector2(3.0, -1.0) * ui, "z", HORIZONTAL_ALIGNMENT_LEFT, -1, int(11.0 * ui), Color(0.55, 0.5, 0.85, a))
		"love":
			ci.draw_colored_polygon(Shapes.heart(c + Vector2(0, -1.0 * ui), 9.0 * ui), Color(1.0, 0.4, 0.6, a))
