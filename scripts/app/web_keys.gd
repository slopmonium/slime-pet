class_name WebKeys
extends RefCounted
## A phone's keyboard, in the web version.
##
## A phone's browser brings its keyboard up only for a text box that's given
## the focus during the tap itself; the game hears of a tap a frame later,
## too late. So the page (slimeKeys, in web/shell.html) keeps a real, unseen
## text box ready. The menu tells it where the places to type are (aim()),
## and a tap on one gives the box the focus there and then, so the keyboard
## comes up; the menu then starts typing into it (start()). What's typed comes
## back through `changed`; the keyboard's Enter, Escape, or the keyboard going
## away (a tap somewhere else, or its Done) through the other signals.
##
## Only on a touch screen's browser: make() is null anywhere else, and the
## menu types the usual way.

signal changed(text: String, from: int, to: int)  # The text, and what's selected (the caret where from == to).
signal submitted  # Enter.
signal cancelled  # Escape.
signal closed  # The keyboard went away.

var _page: JavaScriptObject  # window.slimeKeys
var _heard: JavaScriptObject  # Kept: the page calls it.
var _aimed := "-"


## The page's text box, or null if there's none (not in a browser, or no
## touch screen).
static func make() -> WebKeys:
	if not OS.has_feature("web") or not JavaScriptBridge.eval("'slimeKeys' in window", true):
		return null
	var page := JavaScriptBridge.get_interface("slimeKeys")
	var keys := WebKeys.new()
	keys._page = page
	keys._heard = JavaScriptBridge.create_callback(keys._hear)
	page.listen(keys._heard)
	return keys


## Where a tap brings the keyboard up: rectangles in window pixels, and what
## each is for ("name" or "search"; it picks the keyboard's Enter key and
## capitals).
func aim(spots: Array[Rect2], kinds: PackedStringArray) -> void:
	var nums := PackedStringArray()
	for r in spots:
		for v in [r.position.x, r.position.y, r.size.x, r.size.y]:
			nums.append(str(roundi(v)))
	var aimed := ",".join(nums) + "|" + ",".join(kinds)
	if aimed == _aimed:
		return
	_aimed = aimed
	_page.aim(",".join(nums), ",".join(kinds))


## Starts typing into the box: `text`, with `from`..`to` selected, at most
## `longest` letters.
func start(text: String, from: int, to: int, longest: int) -> void:
	_page.begin(text, from, to, longest)


## Stops typing (the keyboard goes away).
func stop() -> void:
	_page.end()


func _hear(args: Array) -> void:
	var what := str(args[0])
	match what:
		"changed":
			changed.emit(str(args[1]), int(args[2]), int(args[3]))
		"enter":
			submitted.emit()
		"escape":
			cancelled.emit()
		"closed":
			closed.emit()
