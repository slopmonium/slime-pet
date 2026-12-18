class_name SlimeAppetite
extends RefCounted
## Snacks: which ones it wants, which is nearest, and eating the one at its
## mouth. The snacks come from the slime's `pantry`.

var _s: Slime


func _init(slime: Slime) -> void:
	_s = slime


func wants(f: Food) -> bool:
	if not is_instance_valid(f) or f.eaten:
		return false
	return _s.needs.has_room_for(f.kind)


## Whether it can go and get `f`. A snack still hanging where it appeared is
## waiting for you to hand it over (it only eats one if it bumps into it).
func can_reach(f: Food) -> bool:
	return is_instance_valid(f) and not f.frozen


## The snack nearest to it across the screen, or null: only ones it wants,
## if `only_wanted`, and only ones it can go and get, if `only_reachable`.
func nearest(only_wanted := false, only_reachable := true) -> Food:
	if _s.pantry == null:
		return null
	var best: Food = null
	var best_d := INF
	for node in _s.pantry.snacks():
		if not is_instance_valid(node):
			continue
		var f := node as Food
		if f == null or f.eaten or (only_wanted and not wants(f)) or (only_reachable and not can_reach(f)):
			continue
		var d := absf(f.position.x - _s.body.feet.x)
		if d < best_d:
			best_d = d
			best = f
	return best


## Eats a snack it wants if one is at its mouth.
func try_eat() -> void:
	if _s.pantry == null or _s.brain.state == SlimeBrain.State.SLEEP or _s.feelings.chew > 0.4:
		return
	var hw := _s.body.rect.size.x * 0.5
	var h := _s.body.rect.size.y
	var mouth := _s.body.mouth()
	for node in _s.pantry.snacks():
		if not is_instance_valid(node):
			continue
		var f := node as Food
		if f == null or not wants(f):
			continue
		var d := f.position - mouth
		if absf(d.x) < hw * 0.85 + f.radius * 0.6 and absf(d.y) < h * 0.6 + f.radius * 0.6:
			eat(f)
			return


func eat(f: Food) -> void:
	var s := _s
	var kind: int = f.kind
	var from := s.body.to_rest(f.position)
	from = from.clamp(Vector2(-46.0, -24.0), Vector2(46.0, 38.0))
	s.belly.add(kind, from, f.ang)
	f.consume()
	if s.brain.target_food == f:
		s.brain.target_food = null
	if s.brain.state == SlimeBrain.State.ACT and s.body.grounded:
		s.brain.end_activity()
	s.body.soft.squeeze(5.0)
	s.body.soft.wobble(4.0)
	s.feelings.notice = 0.0
	s.needs.eat(kind)
	s.feelings.start_chewing(2 if s.needs.happiness > 60.0 else 1)
	s.speech.forget("food")
	if kind == Food.Kind.CANDY:
		s.feelings.hyper = 25.0
	if kind == Food.Kind.SUGAR_CUBE:
		s.form.become_cube()
	if kind == Food.Kind.KITTY_FRUIT:
		s.form.become_cat()
	s.ate.emit(kind)
	if kind == Food.Kind.BERRY:
		var choices := range(Slime.COLORS.size()).filter(func(i: int) -> bool: return i != s.color_index)
		s.set_color(choices.pick_random())
