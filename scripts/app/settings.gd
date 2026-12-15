class_name Settings
extends RefCounted
## The user's choices: how big the slime is, whether it stays on top of other
## windows, which screen it lives on, light or dark bubbles and menu, the
## graphics quality (util/render_quality.gd), whether the extras are 3D, and
## whether there's sound.

const SIZE_NAMES: PackedStringArray = ["Small", "Normal", "Big"]
const SIZE_MULTS: PackedFloat32Array = [0.75, 1.0, 1.35]

enum Look { SYSTEM, LIGHT, DARK }
const LOOK_NAMES: PackedStringArray = ["Match system", "Light", "Dark"]

var size_choice := 1
var on_top := true
var screen_index := -1  # -1 = the screen the window opened on.
## Top left corner of that screen on the desktop, which finds the same monitor
## again even if plugging monitors in or out changed the indices.
var screen_origin: Variant = null  # Vector2i, or null.
var look := Look.SYSTEM
var quality := RenderQuality.DEFAULT
## 3D extras: the slimelings are little 3D jellies like the slime itself
## (world/slimeling.gd) and the paper plane is folded paper in 3D, not flat
## drawings.
var extras_3d := true
## Sound on (the xylophone is the only thing that makes any).
var sound := true


func size_mult() -> float:
	return SIZE_MULTS[size_choice]


func set_size(i: int) -> void:
	size_choice = clampi(i, 0, SIZE_MULTS.size() - 1)


func set_look(i: int) -> void:
	look = clampi(i, 0, LOOK_NAMES.size() - 1) as Look


func set_quality(i: int) -> void:
	quality = clampi(i, 0, RenderQuality.NAMES.size() - 1)
