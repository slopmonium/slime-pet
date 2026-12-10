class_name RoyalCrown
extends HatDesign
## A shiny gold crown with five points, pearls on their tips, gems round
## the band and red velvet inside.

const GOLD := Color(1.0, 0.79, 0.28)
const VELVET := Color(0.72, 0.13, 0.22)
const PEARL := Color(0.98, 0.95, 0.9)
const GEMS: Array[Color] = [Color(0.92, 0.16, 0.26), Color(0.26, 0.5, 0.98), Color(0.25, 0.8, 0.45)]
const R := 25.5
const BAND := 9.0
const POINTS := 5


func _init() -> void:
	id = "crown"
	title = "Royal Crown"
	cheer = "Bow before me! ...please?"
	seat = 0.91
	lean = Vector3(0.16, 0.0, 0.08)
	height = BAND + 15.0
	hold = Vector3(0.0, BAND + 5.0, 0.0)  # Inside, on the velvet, among the points.
	width = R + 2.0


func build(_rig: HatRig, mesh: HatMesh) -> void:
	mesh.bind(HatMesh.rigid())
	mesh.paint(VELVET, 0.1)
	var dome := PackedVector2Array()
	for i in 7:
		var a := PI * 0.5 * i / 6.0
		dome.append(Vector2((R - 1.5) * cos(a), BAND - 3.0 + 8.0 * sin(a)))
	dome[6] = Vector2(0.0, dome[6].y)
	mesh.lathe(dome, 32)
	mesh.paint(GOLD, 1.0)
	# The band: out, up, over the lip and down inside.
	mesh.lathe(PackedVector2Array([
		Vector2(R - 0.5, -2.0), Vector2(R + 1.2, -1.0), Vector2(R + 1.4, 0.5), Vector2(R + 1.4, 0.5),
		Vector2(R + 0.6, 1.5), Vector2(R + 0.6, BAND - 1.0), Vector2(R + 0.6, BAND - 1.0),
		Vector2(R + 1.3, BAND), Vector2(R + 0.6, BAND + 0.8), Vector2(R - 1.2, BAND + 0.6),
		Vector2(R - 1.2, BAND + 0.6), Vector2(R - 1.2, 0.0),
	]), 40)
	for i in POINTS:
		var a := PI * 0.5 + TAU * i / POINTS
		var out := Vector3(cos(a), 0.0, sin(a))
		var b := Basis(Vector3.UP, PI * 0.5 - a) * Basis.from_scale(Vector3(1.0, 1.0, 0.45))
		mesh.paint(GOLD, 1.0)
		mesh.lathe(PackedVector2Array([Vector2(5.5, 0.0), Vector2(3.2, 6.0), Vector2(0.0, 12.0)]), 4, Transform3D(b * Basis(Vector3.UP, PI * 0.25), out * (R - 0.2) + Vector3(0.0, BAND - 1.0, 0.0)))
		mesh.paint(PEARL, 0.9)
		mesh.ball(out * (R - 0.2) + Vector3(0.0, BAND + 13.6, 0.0), 2.3, Vector3.ONE, 10)
		mesh.paint(GEMS[i % GEMS.size()], 1.0)
		var g := a + TAU / POINTS * 0.5
		mesh.ball(Vector3(cos(g), 0.0, sin(g)) * (R + 0.9) + Vector3(0.0, BAND * 0.5, 0.0), 2.2, Vector3(1.0, 1.0, 1.0), 10)
	mesh.paint(GEMS[0], 1.0)
	mesh.ball(Vector3(0.0, BAND * 0.5, R + 1.2), 2.8, Vector3(1.0, 1.25, 0.7), 12)
