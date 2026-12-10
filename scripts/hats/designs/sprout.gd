class_name Sprout
extends HatDesign
## A little seedling growing out of the top of the head: a short, stout stem
## and two long leaves splayed out almost level, broad and flat with
## pointed tips, that droop under their own weight and flap about as the
## slime moves.

const GREEN := Color(0.26, 0.65, 0.53)
const TALL := 12.0  # The top of the stem, above the band.
const LEAF_LONG := 45.0
const LEAF_HALF := 15.5  # Half its breadth.
const RISE := 0.14  # How far each leaf points up from level (radians), before it droops.
const TIP := 0.4  # How far each leaf's top is turned toward you, so you see it.
const LEAF_JOINTS := 3  # Nodes along each leaf, past the stem.
## How stiff each leaf is along its length, base to tip: firmest where it
## leaves the stem, so the pair keeps its shape, and floppy further out.
const LEAF_STIFF: Array[float] = [0.4, 0.14, 0.08]


func _init() -> void:
	id = "sprout"
	title = "Sprout"
	cheer = "I'm growing!"
	seat = 0.97
	lean = Vector3.ZERO
	rim = 6.0
	height = TALL + 12.0
	hold = Vector3(0.0, TALL + 1.5, 0.0)  # On top of the stem, between the leaves.
	width = LEAF_LONG


func build(rig: HatRig, mesh: HatMesh) -> void:
	var plant := rig.add(HatPart.new())
	plant.drag = 1.0  # Not much, so the leaves keep swinging a while.
	# The stem is held firm and the leaves hang off its top. (A stem this
	# short that could bend would swing the long leaves round much further
	# than it moved itself, and they'd tug it back: the sprout would shake.)
	var base := plant.add(Vector3.ZERO, -1, 1.0, 8.0)
	var tip := Vector3(0.0, TALL, 0.0)
	var top := plant.add(tip, -1, 1.0, 6.0)
	mesh.bind(HatMesh.on(plant.first + base))
	mesh.paint(GREEN, 0.15)
	# Stout, flaring out where it meets the head.
	mesh.lathe(PackedVector2Array([
		Vector2(10.0, -4.0), Vector2(9.2, 0.0), Vector2(7.6, 2.5), Vector2(6.4, 5.5), Vector2(5.8, TALL - 1.5),
		Vector2(5.0, TALL), Vector2(2.8, TALL + 0.8), Vector2(0.0, TALL + 1.0),
	]), 16)
	for side in [-1.0, 1.0]:
		# The leaf's frame: along it, across it (front to back) and its top.
		var along := Vector3(side * cos(RISE), sin(RISE), 0.0)
		var across := Vector3(0.0, 0.0, side)
		var frame := Basis(along, TIP * side) * Basis(across, along, across.cross(along))
		# A chain of nodes along the leaf, hanging off the top of the stem.
		var nodes := PackedInt32Array([plant.first + top])
		var spots := PackedVector3Array([tip])
		var from := top
		for k in LEAF_JOINTS:
			var spot := tip + along * LEAF_LONG * (k + 1.0) / LEAF_JOINTS
			from = plant.add(spot, from, LEAF_STIFF[k], LEAF_HALF * 0.7)
			nodes.append(plant.first + from)
			spots.append(spot)
		mesh.bind(HatMesh.along(nodes, spots))
		mesh.paint(GREEN, 0.3)
		# Its outline seen from above: pointed at both ends, broadest a
		# little before the middle.
		var prof := PackedVector2Array([Vector2(0.0, 0.0)])
		for k in range(1, 20):
			var t := float(k) / 20.0
			prof.append(Vector2(LEAF_HALF * pow(sin(PI * pow(t, 0.85)), 0.8), LEAF_LONG * t))
		prof.append(Vector2(0.0, LEAF_LONG))
		mesh.lathe(prof, 16, Transform3D(frame, tip), _blade)


## Turns the lathe's round cross-section into a leaf blade: flattened, its
## sides curving down a little and a raised vein down the middle (the
## lathe's x is across the leaf, y along it and z its top).
func _blade(p: Vector3) -> Vector3:
	var t := clampf(p.y / LEAF_LONG, 0.0, 1.0)
	var x := p.x / LEAF_HALF
	var top := p.z * 0.08 - 2.0 * x * x + 0.5 * exp(-x * x * 40.0) * sin(PI * t) + 2.0 * sin(PI * t)
	return Vector3(p.x, p.y, top)
