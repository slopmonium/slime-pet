class_name PropellerCap
extends HatDesign
## A four-colour cap with a peak in front and a propeller on top that
## spins slowly on its own, and fast when the slime zooms about.

const PANELS: Array[Color] = [Color(0.95, 0.33, 0.33), Color(1.0, 0.82, 0.3), Color(0.32, 0.56, 0.95), Color(0.66, 0.45, 0.92)]
const BLADE := Color(0.98, 0.84, 0.35)
const HUB := Color(0.92, 0.3, 0.32)
const R := 33.5
const TOP := 16.0
const PEAK := 45.0


func _init() -> void:
	id = "propeller"
	title = "Propeller Cap"
	cheer = "Whee! Wanna fly?"
	seat = 0.84
	lean = Vector3(0.1, 0.0, 0.0)
	height = TOP + 10.0
	width = 30.0


func build(rig: HatRig, mesh: HatMesh) -> void:
	mesh.bind(HatMesh.rigid())
	var dome := PackedVector2Array([Vector2(R - 1.0, -3.0)])
	for i in 11:
		var t := float(i) / 10.0
		dome.append(Vector2(R * sqrt(1.0 - t * t), TOP * t))
	dome[11] = Vector2(0.0, TOP)
	for k in 4:
		mesh.paint(PANELS[k], 0.25)
		mesh.lathe(dome, 12, Transform3D.IDENTITY, Callable(), Vector2(TAU * k / 4.0 + PI * 0.25, TAU * (k + 1) / 4.0 + PI * 0.25))
	# The peak, sticking out in front.
	mesh.paint(PANELS[2], 0.2)
	mesh.lathe(HatDesign.brim_profile(R - 4.0, PEAK, 1.8, 6.0), 24, Transform3D.IDENTITY, HatDesign.lifted(_peak), Vector2(PI * 0.5 - 0.75, PI * 0.5 + 0.75), true)
	mesh.paint(HUB, 0.4)
	mesh.lathe(PackedVector2Array([Vector2(1.4, TOP - 1.0), Vector2(1.4, TOP + 6.0), Vector2(1.4, TOP + 6.0), Vector2(0.0, TOP + 6.2)]), 8)
	# The propeller spins about its hub.
	var hub := Vector3(0.0, TOP + 7.0, 0.0)
	var prop := rig.add(HatPart.new())
	prop.spins = true
	prop.spin_pivot = hub
	var c := prop.add(hub, -1, 1.0, 3.0)
	prop.add(hub + Vector3(21.0, 0.0, 0.0), -1, 1.0, 3.0)
	prop.add(hub - Vector3(21.0, 0.0, 0.0), -1, 1.0, 3.0)
	rig.spin_base = 3.0
	rig.spin_per_speed = 0.05
	mesh.bind(HatMesh.on(prop.first + c))
	mesh.paint(HUB, 0.6)
	mesh.ball(hub, 3.0, Vector3(1.0, 0.8, 1.0), 10)
	mesh.paint(BLADE, 0.5)
	for side in [-1.0, 1.0]:
		var b := Basis(Vector3.RIGHT, 0.4 * side) * Basis(Vector3.BACK, -PI * 0.5 * side)
		mesh.ball(hub + Vector3(11.5 * side, 0.0, 0.0), 1.0, Vector3(1.0, 1.0, 1.0), 12, _blade.bind(b))


## The peak tips down a little as it goes out.
func _peak(p: Vector3) -> float:
	return -0.2 * maxf(Vector2(p.x, p.z).length() - R + 4.0, 0.0)


## A blade: the unit ball stretched long, wide and thin, then turned by `b`.
func _blade(p: Vector3, b: Basis) -> Vector3:
	return b * Vector3(p.x * 0.8, p.y * 9.5, p.z * 4.2)
