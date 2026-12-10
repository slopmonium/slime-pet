class_name CowboyHat
extends HatDesign
## A brown cowboy hat: a creased crown with a dark band, and a wide brim
## curled up at the sides. Stiff felt: it's solid and doesn't wobble, though
## the brim gives way where the slime's head pushes into it.

const FELT := Color(0.66, 0.45, 0.27)
const BAND := Color(0.36, 0.23, 0.14)
const R := 31.0  # Crown radius at the bottom.
const TOP := 22.0
const BRIM := 53.0
const SPOKES := 16
const RINGS: PackedFloat32Array = [30.0, 38.0, 46.0, 53.0]


func _init() -> void:
	id = "cowboy"
	title = "Cowboy Hat"
	cheer = "Yee-haw!"
	seat = 0.86
	lean = Vector3(0.14, 0.0, 0.06)
	height = TOP
	hold = Vector3(0.0, TOP - 3.5, 0.0)  # In the dent of its crown.
	width = BRIM


func build(rig: HatRig, mesh: HatMesh) -> void:
	mesh.bind(HatMesh.rigid())
	mesh.paint(FELT, 0.12)
	# Up the side, then over a ridge round the top and down into the dent.
	mesh.lathe(PackedVector2Array([
		Vector2(R - 1.0, -3.0), Vector2(R, 0.0), Vector2(R - 0.8, 8.0), Vector2(R - 2.5, 16.0),
		Vector2(R - 4.5, TOP - 1.0), Vector2(R - 6.0, TOP), Vector2(R - 9.0, TOP + 0.2),
		Vector2(R - 15.0, TOP - 1.2), Vector2(R - 22.0, TOP - 3.2), Vector2(0.0, TOP - 4.0),
	]), 40, Transform3D.IDENTITY, _pinch)
	mesh.paint(BAND, 0.2)
	mesh.lathe(PackedVector2Array([Vector2(R - 0.4, 0.6), Vector2(R + 0.6, 0.8), Vector2(R + 0.6, 0.8), Vector2(R + 0.4, 5.8), Vector2(R + 0.4, 5.8), Vector2(R - 0.5, 6.0)]), 40)
	var brim := HatDesign.soft_brim(rig, SPOKES, RINGS, _lift, PackedFloat32Array([1.0, 1.0, 1.0, 1.0]), 0.7)
	mesh.bind(HatDesign.brim_binder(brim, SPOKES, RINGS))
	mesh.paint(FELT, 0.1)
	mesh.lathe(HatDesign.brim_profile(R - 3.0, BRIM, 2.0, 4.0), 56, Transform3D.IDENTITY, HatDesign.lifted(_lift))


## The crown's front is pinched in toward the top.
func _pinch(p: Vector3) -> Vector3:
	var up := smoothstep(6.0, TOP, p.y)
	var front := clampf(p.z / R, 0.0, 1.0)
	return Vector3(p.x * (1.0 - 0.22 * up * front), p.y, p.z * (1.0 - 0.06 * up))


## Sides curled well up; front and back dipping a little.
func _lift(p: Vector3) -> float:
	var s := clampf((absf(p.x) - R + 3.0) / (BRIM - R + 3.0), 0.0, 1.0)
	var out := clampf((Vector2(p.x, p.z).length() - R) / (BRIM - R), 0.0, 1.0)
	return 12.0 * s * s * s - 2.5 * out * out * (1.0 - s)
