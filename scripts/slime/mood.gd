class_name SlimeMood
extends RefCounted
## How the slime is feeling, as others see it: the line on its stats card and
## the expression on its face. Both are worked out from what it's doing
## (brain), its needs and its feelings.


static func describe(s: Slime) -> String:
	var needs := s.needs
	if s.brain.state == SlimeBrain.State.SLEEP:
		return "Sleeping..."
	if needs.fullness < 25.0:
		return "Hungry"
	if needs.energy < 22.0:
		return "Sleepy"
	if needs.happiness < 30.0:
		return "Lonely"
	if s.feelings.hyper > 0.0:
		return "Sugar rush!"
	match s.brain.activity_name():
		"dance":
			return "Dancing!"
		"bubbles":
			return "Blowing bubbles"
		"melt":
			return "Melting... ahh"
	if s.brain.activity_name() != "" and s.brain.activity_name() == s.favourites.favourite():
		return "Its favourite game!"
	if needs.happiness > 80.0 and needs.fullness > 50.0:
		return "Very happy!"
	return "Content"


## The face to draw: "normal", "happy", "sad", "sleep", "surprised", ...
## (skin_painter.gd knows how each looks).
static func expression(s: Slime) -> String:
	var f := s.feelings
	var state := s.brain.state
	if f.dizzy > 0.0:
		return "dizzy"
	if state == SlimeBrain.State.SLEEP:
		return "sleep"
	if f.surprise > 0.0 or f.notice > 0.0:
		return "surprised"
	if state == SlimeBrain.State.HELD:
		return "wheee"
	if f.chew > 0.0:
		return "chew"
	if f.yawn > 0.0:
		return "yawn"
	if s.is_shaking_head():
		return "content"  # Eyes shut, a little smile: "no, no".
	match s.menu_mood:
		&"snack":
			return "yum"
		&"game", &"clean", &"color", &"hat":
			return "happy"
	if s.brain.face_hint != "":
		return s.brain.face_hint
	if f.happy > 0.0:
		return "happy"
	if s.needs.fullness < 20.0 or s.needs.happiness < 25.0:
		return "sad"
	if s.needs.energy < 22.0:
		return "tired"
	return "normal"
