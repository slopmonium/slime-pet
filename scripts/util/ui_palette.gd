class_name UiPalette
extends RefCounted
## The colours of the UI around the slime (speech and thought bubbles, stats
## card, right-click menu), in a light and a dark version.

var dark := false
var paper := Color(1.0, 0.99, 0.97)  # Bubble, card and menu background.
var ink := Color(0.3, 0.24, 0.38)  # Text.
var ink_strong := Color(0.17, 0.12, 0.24)  # Text under the menu highlight.
var rule := Color(0.82, 0.77, 0.88)  # Menu border and separators.
var track := Color(0.3, 0.2, 0.4, 0.12)  # The empty part of the stat bars.
var shadow := Color(0, 0, 0, 0.15)
var mark := Color.WHITE  # Outline around the "!" when it spots a snack.


static func light() -> UiPalette:
	return UiPalette.new()


static func night() -> UiPalette:
	var p := UiPalette.new()
	p.dark = true
	p.paper = Color(0.16, 0.15, 0.2)
	p.ink = Color(0.9, 0.88, 0.95)
	p.ink_strong = Color(1.0, 1.0, 1.0)
	p.rule = Color(0.33, 0.3, 0.4)
	p.track = Color(1.0, 1.0, 1.0, 0.12)
	p.shadow = Color(0, 0, 0, 0.4)
	p.mark = Color(0.16, 0.15, 0.2)
	return p


static func for_dark(is_dark: bool) -> UiPalette:
	return night() if is_dark else light()


## The outline of bubbles, from the slime's colour.
func edge(slime_color: Color) -> Color:
	return slime_color.lightened(0.1) if dark else slime_color.darkened(0.45)
