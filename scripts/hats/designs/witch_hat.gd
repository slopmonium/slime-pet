class_name WitchHat
extends HatDesign
## A big floppy witch's hat: a wide, soft brim that flaps up and down as
## the slime moves, and a tall crooked crown that holds its shape, only its
## tip swaying.

const FELT := Color(0.25, 0.28, 0.5)
const BAND := Color(0.66, 0.6, 0.82)
const R := 33.0  # Crown radius at the bottom.
const TALL := 62.0
const BRIM := 72.0
const SPOKES := 16
const RINGS: PackedFloat32Array = [31.0, 42.0, 52.0, 62.0, 72.0]
const SPINE := 7  # Nodes up the crown.
## How stiff each crown node is, bottom to top: firm up to the crook, then
## a little give at the tip.
const CROWN_STIFF: PackedFloat32Array = [1.0, 1.0, 1.0, 1.0, 1.0, 0.85, 0.7]


func _init() -> void:
	id = "witch"
	title = "Witch Hat"
	cheer = "Spooky and stylish!"
	seat = 0.84
	lean = Vector3(0.12, 0.0, -0.05)
	height = TALL
	# Out on the brim, front left (its crooked tip is no place to sit).
	hold = Vector3(-44.0, 0.0, 12.0)
	hold.y = _lift(hold) + 1.0
	width = BRIM


func build(rig: HatRig, mesh: HatMesh) -> void:
	# The crown bends along a spine of nodes, the bottom two held.
	var crown := rig.add(HatPart.new())
	crown.drag = 2.0
	var nodes := PackedInt32Array()
	var at := PackedVector3Array()
	for i in SPINE:
		var y := TALL * i / (SPINE - 1.0)
		var p := Vector3(0.0, y, 0.0) + _crook(y)
		var n := crown.add(p, -1 if i < 2 else i - 1, CROWN_STIFF[i], 10.0 * (1.0 - float(i) / SPINE) + 3.0)
		nodes.append(crown.first + n)
		at.append(p)
	mesh.bind(HatMesh.along(nodes, at))
	mesh.paint(FELT, 0.08)
	var prof := PackedVector2Array()
	for i in 17:
		var t := float(i) / 16.0
		prof.append(Vector2(R * pow(1.0 - t, 1.35) * (1.0 - 0.06 * sin(t * PI)), -3.0 + (TALL + 3.0) * t))
	mesh.lathe(prof, 32, Transform3D.IDENTITY, _bend)
	mesh.paint(BAND, 0.25)
	mesh.lathe(PackedVector2Array([Vector2(R - 0.6, 0.6), Vector2(R + 0.5, 0.8), Vector2(R + 0.5, 0.8), Vector2(R - 0.6, 6.5), Vector2(R - 0.6, 6.5), Vector2(R - 1.6, 6.8)]), 32, Transform3D.IDENTITY, _bend)

	var brim := HatDesign.soft_brim(rig, SPOKES, RINGS, _lift, PackedFloat32Array([1.0, 0.6, 0.5, 0.42, 0.36]), 0.45)
	brim.flap = 0.65
	brim.drag = 2.5
	mesh.bind(HatDesign.brim_binder(brim, SPOKES, RINGS))
	mesh.paint(FELT, 0.06)
	mesh.lathe(HatDesign.brim_profile(R - 3.0, BRIM, 1.8, 3.5), 64, Transform3D.IDENTITY, HatDesign.lifted(_lift))


## How far the crown's middle is pushed at height `y`: back and to the side,
## more toward the tip.
func _crook(y: float) -> Vector3:
	var t := clampf(y / TALL, 0.0, 1.0)
	return Vector3(10.0 * t * t * t, 0.0, -12.0 * t * t)


func _bend(p: Vector3) -> Vector3:
	# A few soft wrinkles, then the crook.
	var t := clampf(p.y / TALL, 0.0, 1.0)
	var w := 1.0 + 0.04 * sin(atan2(p.z, p.x) * 3.0 + t * 7.0) * sin(t * PI)
	return Vector3(p.x * w, p.y, p.z * w) + _crook(p.y)


## A gentle wave round the brim.
func _lift(p: Vector3) -> float:
	var out := clampf((Vector2(p.x, p.z).length() - R) / (BRIM - R), 0.0, 1.0)
	var a := atan2(p.z, p.x)
	return out * out * (-3.0 + 2.5 * sin(a * 3.0 + 0.6))
