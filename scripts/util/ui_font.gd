class_name UiFont
extends RefCounted
## The UI's font: Nunito, round and chunky (assets/fonts, under the SIL Open
## Font License). One file holds every weight, from light to black; weight()
## gives one. install() makes it the font for everything that doesn't pick
## one itself (the speech bubbles, the stats card). Anything Nunito has no
## letter for comes from the engine's own font.

const FILE := "res://assets/fonts/Nunito.woff2"
const TEXT := 750  # Speech bubbles, the stats card.
const LABEL := 800  # Menu buttons.
const TITLE := 900  # Menu headings.
const SMALL := 700  # Hints under menu buttons.

static var _base: FontFile
static var _weights := {}


## Makes Nunito the font for everything that doesn't choose its own.
static func install() -> void:
	ThemeDB.fallback_font = weight(TEXT)


## Nunito at weight `w` (100-1000; 400 is regular, 700 bold).
static func weight(w: int) -> Font:
	if _weights.has(w):
		return _weights[w]
	if _base == null:
		var engine_font := ThemeDB.fallback_font
		_base = load(FILE)
		_base.fallbacks = [engine_font]
	var v := FontVariation.new()
	v.base_font = _base
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
	_weights[w] = v
	return v
