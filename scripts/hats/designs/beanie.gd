class_name Beanie
extends HatDesign
## A cosy knitted beanie pulled down over the head, with a ribbed cuff and a
## bouncy pom-pom.

const KNIT := Color(0.9, 0.38, 0.36)
const CUFF := Color(0.82, 0.3, 0.3)
const POM := Color(0.99, 0.95, 0.88)
const R := 43.5
const CUFF_TOP := 9.0
const TOP := 34.0


func _init() -> void:
	id = "beanie"
	title = "Beanie"
	cheer = "Toasty!"
	seat = 0.68
	lean = Vector3.ZERO
	height = TOP + 12.0
	width = R + 2.0


func build(rig: HatRig, mesh: HatMesh) -> void:
	mesh.bind(HatMesh.rigid())
	mesh.paint(KNIT, 0.05)
	var dome := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		dome.append(Vector2((R - 0.8) * pow(1.0 - pow(t, 2.5), 1.0 / 2.5), CUFF_TOP - 1.0 + (TOP - CUFF_TOP + 1.0) * t))
	dome[12] = Vector2(0.0, TOP)
	mesh.lathe(dome, 48, Transform3D.IDENTITY, _ribs.bind(0.35, 24))
	mesh.paint(CUFF, 0.05)
	mesh.lathe(PackedVector2Array([
		Vector2(R - 2.0, -2.0), Vector2(R, -1.4), Vector2(R + 0.8, 0.5), Vector2(R + 1.0, 4.0),
		Vector2(R + 0.8, CUFF_TOP - 0.5), Vector2(R, CUFF_TOP + 0.6), Vector2(R - 2.0, CUFF_TOP + 1.2),
	]), 64, Transform3D.IDENTITY, _ribs.bind(0.45, 32))
	HatDesign.pom_pom(rig, mesh, Vector3(0.0, TOP - 1.5, 0.0), 7.0, POM, 0.4)


## Knitted ribs: the radius rippled `count` times round, `depth` deep.
func _ribs(p: Vector3, depth: float, count: int) -> Vector3:
	var r := Vector2(p.x, p.z).length()
	if r < 1.0e-4:
		return p
	var k := 1.0 + depth * sin(atan2(p.z, p.x) * count) / r
	return Vector3(p.x * k, p.y, p.z * k)
