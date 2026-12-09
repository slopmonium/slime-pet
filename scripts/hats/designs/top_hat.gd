class_name TopHat
extends HatDesign
## A tall black top hat with a red band and a brim curled up at the sides.
## Stiff all over: it just bounces and rocks on the head.

const CROWN := Color(0.17, 0.16, 0.22)
const BAND := Color(0.78, 0.2, 0.25)
const R := 25.0  # Crown radius at the bottom.
const TOP := 35.0
const BRIM := 37.0


func _init() -> void:
	id = "top_hat"
	title = "Top Hat"
	cheer = "How dapper!"
	seat = 0.9
	lean = Vector3(0.12, 0.0, -0.1)
	height = TOP
	width = BRIM


func build(_rig: HatRig, mesh: HatMesh) -> void:
	mesh.bind(HatMesh.rigid())
	mesh.paint(CROWN, 0.55)
	var crown := PackedVector2Array([Vector2(R - 1.0, -3.0), Vector2(R, 0.0), Vector2(R + 0.7, 12.0), Vector2(R + 1.6, 24.0), Vector2(R + 2.4, TOP), Vector2(R + 2.4, TOP)])
	for i in range(1, 6):
		var a := PI * 0.5 * i / 6.0
		crown.append(Vector2((R + 2.4) * cos(a) * 0.98, TOP + sin(a) * 0.6))
	crown.append(Vector2(0.0, TOP + 0.6))
	mesh.lathe(crown, 40)
	mesh.paint(BAND, 0.3)
	mesh.lathe(PackedVector2Array([Vector2(R - 0.3, 1.0), Vector2(R + 0.6, 1.2), Vector2(R + 0.6, 1.2), Vector2(R + 1.1, 7.0), Vector2(R + 1.1, 7.0), Vector2(R + 0.3, 7.3)]), 40)
	mesh.paint(CROWN, 0.4)
	mesh.lathe(HatDesign.brim_profile(R - 2.0, BRIM, 1.8, 6.0), 48, Transform3D.IDENTITY, HatDesign.lifted(_lift))


## The brim curls up at the sides.
func _lift(p: Vector3) -> float:
	var s := clampf((absf(p.x) - R) / (BRIM - R), 0.0, 1.0)
	return 4.0 * s * s
