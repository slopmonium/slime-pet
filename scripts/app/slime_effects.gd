class_name SlimeEffects
extends RefCounted
## Turns what happens to the slime (its signals) into particles (fx.gd), so
## the slime itself doesn't need to know how anything is shown (Observer).

var _slime: Slime
var _fx: Fx


func _init(slime: Slime, fx: Fx) -> void:
	_slime = slime
	_fx = fx
	slime.felt_love.connect(_fx.hearts)
	slime.recolored.connect(_on_recolored)
	slime.landed.connect(_on_landed)
	slime.splatted.connect(_on_splatted)
	slime.snored.connect(_fx.zzz)
	slime.ate.connect(_on_ate)
	slime.hummed.connect(_fx.note)
	slime.blew_bubble.connect(_fx.bubble)
	slime.twirled.connect(_on_twirled)
	slime.shook.connect(_on_shook)
	slime.transformed.connect(_on_transformed)
	slime.hat_changed.connect(_on_hat_changed)
	slime.dug.connect(func(at: Vector2) -> void: _fx.crumbs(at, Color(0.5, 0.34, 0.2), 3))
	slime.got_better.connect(func(at: Vector2) -> void: _fx.sparkles(at, 10, Color(1.0, 0.85, 0.35)))


func _on_recolored() -> void:
	_fx.sparkles(_slime.head(), 8, _slime.body_color().lightened(0.5))


func _on_landed(at: Vector2, impact: float) -> void:
	if impact > 700.0:
		_fx.drops(at, _slime.body_color(), int(clampf(impact / 250.0, 2.0, 9.0)), impact * 0.35)


func _on_splatted(at: Vector2, speed: float) -> void:
	if speed > 600.0:
		_fx.drops(at, _slime.body_color(), 4, speed * 0.3)


func _on_ate(kind: int) -> void:
	match kind:
		Food.Kind.COOKIE:
			_fx.crumbs(_slime.mouth(), Color(0.84, 0.58, 0.32), 7)
		Food.Kind.APPLE:
			_fx.crumbs(_slime.mouth(), Color(1.0, 0.95, 0.8), 4)
		Food.Kind.CANDY:
			_fx.sparkles(_slime.head(), 6, Color(1.0, 0.6, 0.8))
		Food.Kind.KITTY_FRUIT:
			_fx.crumbs(_slime.mouth(), Color(1.0, 0.7, 0.35), 5)


func _on_twirled(at: Vector2) -> void:
	_fx.sparkles(at, 5)


func _on_shook(at: Vector2, half_width: float) -> void:
	for side: float in [-1.0, 1.0]:
		_fx.drops(at + Vector2(side * half_width, 0.0), _slime.body_color(), 1, 380.0 * _fx.ui)


## Poof: a ring of sparkles as it turns into a cube or back.
func _on_transformed(at: Vector2, radius: float) -> void:
	for i in 12:
		_fx.sparkles(at + Vector2.from_angle(i * TAU / 12.0) * radius * 0.85, 1, Color(1.0, 1.0, 1.0))
	_fx.sparkles(at, 6)


## A sprinkle of sparkles round its head as a hat goes on or comes off.
func _on_hat_changed(at: Vector2, radius: float) -> void:
	for i in 8:
		_fx.sparkles(at + Vector2.from_angle(PI + i * PI / 7.0) * radius, 1, Color(1.0, 0.95, 0.7))
