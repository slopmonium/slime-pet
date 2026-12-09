class_name BlobShadow
extends Node2D
## A soft dark ellipse on the floor, under something.

const SHADER := preload("res://shaders/blob_shadow.gdshader")
const UVS: PackedVector2Array = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]

var _center := Vector2.ZERO
var _radii := Vector2.ZERO
var _alpha := 0.0


func _init() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	material = mat


## Centred on `center`, `radii` across (pixels), `alpha` opaque (0 hides it).
func show_at(center: Vector2, radii: Vector2, alpha: float) -> void:
	_center = center
	_radii = radii
	_alpha = alpha
	queue_redraw()


func _draw() -> void:
	if _alpha <= 0.002:
		return
	var a := _center - _radii
	var b := _center + _radii
	var quad := PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
	draw_primitive(quad, PackedColorArray([Color(0, 0, 0, _alpha)]), UVS)
