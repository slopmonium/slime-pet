class_name PartyHat
extends HatDesign
## A striped party cone worn at a jaunty angle, with a springy pom-pom.

const STRIPES: Array[Color] = [Color(0.98, 0.48, 0.64), Color(1.0, 0.84, 0.36), Color(0.45, 0.72, 0.98)]
const POM := Color(1.0, 0.97, 0.9)
const R := 24.0
const TALL := 44.0


func _init() -> void:
	id = "party"
	title = "Party Hat"
	cheer = "Party time!"
	seat = 0.93
	lean = Vector3(0.12, 0.0, -0.22)
	height = TALL + 10.0
	width = R + 4.0


func build(rig: HatRig, mesh: HatMesh) -> void:
	mesh.bind(HatMesh.rigid())
	var bands := 6
	for i in bands:
		mesh.paint(STRIPES[i % STRIPES.size()], 0.3)
		var prof := PackedVector2Array()
		if i == 0:
			prof.append(Vector2(R - 1.0, -3.0))
		for k in 3:
			var t := (i + k / 2.0) / bands
			prof.append(Vector2(R * (1.0 - t), TALL * t))
		mesh.lathe(prof, 36)
	HatDesign.pom_pom(rig, mesh, Vector3(0.0, TALL - 1.0, 0.0), 6.0, POM, 0.35)
