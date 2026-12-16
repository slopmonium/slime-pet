class_name Scarf
extends HatDesign
## A knitted scarf, worn round the body just under its mouth (with any hat):
## a ribbed band with a stripe, knotted at the front, its two ends hanging
## down and swinging as it moves. Each one the slime knits (knitting.gd in
## activities/) has its own colours, made from a number (`pattern`), so a
## scarf is saved as just that.

const YARNS: Array[Color] = [Color(0.92, 0.33, 0.33), Color(0.98, 0.62, 0.25), Color(0.99, 0.84, 0.35), Color(0.45, 0.78, 0.42),
		Color(0.3, 0.72, 0.78), Color(0.36, 0.55, 0.95), Color(0.62, 0.45, 0.88), Color(0.98, 0.55, 0.75), Color(0.97, 0.94, 0.86), Color(0.35, 0.33, 0.42)]
const YARN_NAMES: PackedStringArray = ["Red", "Orange", "Yellow", "Green", "Teal", "Blue", "Purple", "Pink", "Cream", "Charcoal"]
const SEAT := 0.235  # Just under its mouth.
const HALF := 4.8  # The band's half height.
const KNOT := 0.95  # Where the knot is round the band (radians from +x toward you).
const TAIL_JOINTS := 4
const TAIL_WIDTH := 4.2  # Half.
const TAIL_STIFF: PackedFloat32Array = [0.6, 0.45, 0.35, 0.3]

## The number its colours come from.
var pattern := 0
var main_color := Color.WHITE
var stripe_color := Color.WHITE


## The scarf made from `pattern_` (any number: the same number, the same
## scarf).
func _init(pattern_ := 0) -> void:
	pattern = absi(pattern_)
	var a := pattern % YARNS.size()
	var b := (a + 1 + (pattern / YARNS.size()) % (YARNS.size() - 1)) % YARNS.size()
	main_color = YARNS[a]
	stripe_color = YARNS[b]
	id = "scarf_%d" % pattern
	title = "%s & %s" % [YARN_NAMES[a], YARN_NAMES[b].to_lower()]
	cheer = ["So cozy!", "Snug!", "I made this!"][pattern % 3]
	seat = SEAT
	lean = Vector3.ZERO
	round_body = true
	rim = _r()
	height = (1.0 - SEAT) * SlimeShape.HEIGHT  # The rest of the slime, in pictures of it.
	width = _r() + 6.0
	hold = Vector3.INF


## The band's radius: just outside the body where it's worn.
static func _r() -> float:
	return SlimeShape.radius_at(SEAT * SlimeShape.HEIGHT) + 2.0


func build(rig: HatRig, mesh: HatMesh) -> void:
	var r := _r()
	var ribs := _ribs.bind(0.4, 44)
	mesh.bind(HatMesh.rigid())
	# The band: main colour, a stripe round the middle, main colour.
	mesh.paint(main_color, 0.05)
	mesh.lathe(PackedVector2Array([Vector2(r - 3.0, -HALF), Vector2(r + 0.5, -HALF + 0.3), Vector2(r + 2.4, -HALF + 1.6), Vector2(r + 3.0, -1.8)]), 72, Transform3D.IDENTITY, ribs)
	mesh.paint(stripe_color, 0.05)
	mesh.lathe(PackedVector2Array([Vector2(r + 3.0, -1.8), Vector2(r + 3.2, 0.0), Vector2(r + 3.0, 1.8)]), 72, Transform3D.IDENTITY, ribs)
	mesh.paint(main_color, 0.05)
	mesh.lathe(PackedVector2Array([Vector2(r + 3.0, 1.8), Vector2(r + 2.4, HALF - 1.6), Vector2(r + 0.5, HALF - 0.3), Vector2(r - 3.0, HALF)]), 72, Transform3D.IDENTITY, ribs)
	# The knot.
	var out := Vector3(cos(KNOT), 0.0, sin(KNOT))
	var knot := out * (r + 4.0) + Vector3(0.0, -0.5, 0.0)
	mesh.paint(main_color.darkened(0.06), 0.05)
	mesh.ball(knot, 4.6, Vector3(1.0, 0.9, 0.8), 12)
	# The two ends, hanging from the knot.
	var ends := rig.add(HatPart.new())
	ends.drag = 1.4
	var tie := ends.add(knot, -1, 1.0, 4.0)
	var round := Vector3(-out.z, 0.0, out.x)  # Along the band, at the knot.
	for side: float in [-1.0, 1.0]:
		var long := 20.0 if side < 0.0 else 16.5
		var along := (Vector3.DOWN + round * side * 0.28 + out * 0.18).normalized()
		var start := knot + along * 2.5 + out * 1.0
		var nodes := PackedInt32Array([ends.first + tie])
		var spots := PackedVector3Array([knot])
		var from := tie
		for k in TAIL_JOINTS:
			var spot := start + along * long * (k + 1.0) / TAIL_JOINTS
			from = ends.add(spot, from, TAIL_STIFF[k], TAIL_WIDTH)
			nodes.append(ends.first + from)
			spots.append(spot)
		mesh.bind(HatMesh.along(nodes, spots))
		var across := round.slide(along).normalized()
		var frame := Basis(across, along, across.cross(along))
		# In stripes across it, and a fringe at the end.
		var cuts := PackedFloat32Array([0.0, 0.45, 0.62, 0.86, 1.0])
		var colors: Array[Color] = [main_color, stripe_color, main_color, stripe_color.lightened(0.15)]
		for k in colors.size():
			mesh.paint(colors[k], 0.05)
			mesh.lathe(_strip(long * cuts[k], long * cuts[k + 1], k == 0, k == colors.size() - 1), 10, Transform3D(frame, start), _flat)


## A stretch of a scarf's end from `y0` to `y1` along it: a flat strip (the
## lathe's round section, flattened by _flat()), closed off at the first and
## last.
func _strip(y0: float, y1: float, first: bool, last: bool) -> PackedVector2Array:
	var p := PackedVector2Array()
	if first:
		p.append(Vector2(0.0, y0))
	p.append(Vector2(TAIL_WIDTH * (0.85 if first else 1.0), y0))
	p.append(Vector2(TAIL_WIDTH * (0.92 if last else 1.0), y1))
	if last:
		p.append(Vector2(0.0, y1))
	return p


## Flattens a strip: thin through (z), with a soft rib down it.
func _flat(p: Vector3) -> Vector3:
	return Vector3(p.x, p.y, p.z * 0.3 + 0.4 * cos(p.x / TAIL_WIDTH * PI * 0.5))


## Knitted ribs: the radius rippled `count` times round, `depth` deep.
func _ribs(p: Vector3, depth: float, count: int) -> Vector3:
	var r := Vector2(p.x, p.z).length()
	if r < 1.0e-4:
		return p
	var k := 1.0 + depth * sin(atan2(p.z, p.x) * count) / r
	return Vector3(p.x * k, p.y, p.z * k)
