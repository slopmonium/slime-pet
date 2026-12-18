class_name CatEars
extends HatDesign
## What a kitty fruit gives it for a while (SlimeForm.become_cat()): two
## pointed cat ears, pink inside, and a tuft of fur on top between them.
## Not a hat you pick: the slime wears it in its own slot (&"ears"), with
## any hat. The ears and fur are painted pure white, which the hat shader
## turns into the slime's own colour (HatModel.set_tint()), so they're the
## same jelly as the rest of it, whatever colour that is; the insides stay
## pink. Each ear and the tuft hang off a springy node, so they flop and
## twitch as it hops about.

const FUR := Color.WHITE  # The slime's own colour (see above).
const PINK := Color(1.0, 0.66, 0.74)
const EAR_TALL := 21.0
const EAR_HALF := 12.5  # Half its width at the base.
const EAR_FLAT := 0.42  # How thick it is, front to back, for its width.
const EAR_OUT := 0.42  # How far each ear leans out from upright (radians).
const EAR_UP := 8.0  # Where each ear's base sits, above the band.
const SINK := 4.0  # How far its base goes into the head, so no gap shows.
const TUFT_LONG := 16.0


func _init() -> void:
	id = "cat_ears"
	title = "Cat Ears"
	cheer = "Meow!"
	seat = 0.8
	lean = Vector3.ZERO
	height = EAR_UP + EAR_TALL
	width = _ear_x() + EAR_HALF + 6.0


## How far out from the middle each ear's base sits (hat units): on the
## head's surface at EAR_UP above the band.
func _ear_x() -> float:
	return SlimeShape.radius_at(seat * SlimeShape.HEIGHT + EAR_UP) * 0.92


## The radius of the ear's cone `y` up from its base.
static func _ear_r(y: float, half: float, tall: float) -> float:
	var t := clampf(y / tall, 0.0, 1.0)
	return half * pow(1.0 - t, 0.85) * (1.0 + 0.25 * sin(PI * t))


func build(rig: HatRig, mesh: HatMesh) -> void:
	var cat := rig.add(HatPart.new())
	cat.drag = 1.0
	for side: float in [-1.0, 1.0]:
		var axis := Vector3(side * sin(EAR_OUT), cos(EAR_OUT), 0.0)
		var base := Vector3(side * _ear_x(), EAR_UP, 0.0) - axis * SINK
		var tip := base + axis * (EAR_TALL + SINK)
		var b := cat.add(base, -1, 1.0, 8.0)
		var t := cat.add(tip, b, 0.45, 6.0)
		mesh.bind(HatMesh.along(PackedInt32Array([cat.first + b, cat.first + t]), PackedVector3Array([base, tip])))
		var xf := Transform3D(Basis(Vector3(0.0, 0.0, 1.0), -side * EAR_OUT), base)
		var tall := EAR_TALL + SINK
		mesh.paint(FUR, 0.1)
		mesh.lathe(_cone(EAR_HALF, tall), 20, xf, _flatten.bind(0.0))
		# The pink inside, on its front, a little smaller.
		mesh.paint(PINK, 0.05)
		var inner := PackedVector2Array()
		for p in _cone(EAR_HALF * 0.62, tall * 0.84):
			inner.append(p + Vector2(0.0, tall * 0.08))
		mesh.lathe(inner, 16, xf, _inside.bind(tall))
	# The tuft of fur on top: five flicks curling out of a point, like a
	# kitten's cowlick.
	var top := Vector3(0.0, SlimeShape.HEIGHT * (1.0 - seat) - 2.5, 0.0)
	var root := cat.add(top, -1, 1.0, 4.0)
	var end := cat.add(top + Vector3(0.0, TUFT_LONG, 0.0), root, 0.35, 4.0)
	mesh.bind(HatMesh.along(PackedInt32Array([cat.first + root, cat.first + end]), PackedVector3Array([top, top + Vector3(0.0, TUFT_LONG, 0.0)])))
	mesh.paint(FUR, 0.1)
	# Lean (radians, + to the left), length, curl (+ to the right).
	for k: Array in [[0.0, 1.0, 6.0], [0.42, 0.78, -4.0], [-0.42, 0.82, 4.5], [0.85, 0.55, -3.0], [-0.85, 0.55, 3.0]]:
		var lean_by: float = k[0]
		var long: float = TUFT_LONG * float(k[1])
		var curl: float = k[2]
		var prof := PackedVector2Array([Vector2(0.0, -4.0), Vector2(4.2, -4.0)])
		for i in range(1, 9):
			var t := float(i) / 8.0
			prof.append(Vector2(4.2 * pow(1.0 - t, 0.8), long * t))
		prof.append(Vector2(0.0, long))
		var xf := Transform3D(Basis(Vector3(0.0, 0.0, 1.0), lean_by), top)
		mesh.lathe(prof, 10, xf, _curl.bind(long, curl))


## A cone `half` wide at its base and `tall` high, rounded at its foot.
static func _cone(half: float, tall: float) -> PackedVector2Array:
	var p := PackedVector2Array([Vector2(0.0, 0.0), Vector2(half * 0.9, 0.0)])
	for i in 13:
		var y := tall * i / 12.0
		p.append(Vector2(_ear_r(y, half, tall), y))
	p[p.size() - 1] = Vector2(0.0, tall)
	return p


## Flattens a cone front to back into an ear.
static func _flatten(p: Vector3, push: float) -> Vector3:
	return Vector3(p.x, p.y, p.z * EAR_FLAT + push)


## The pink inside: flatter still, and pushed forward to just in front of
## the ear's front face at that height.
static func _inside(p: Vector3, tall: float) -> Vector3:
	var front := _ear_r(p.y, EAR_HALF, tall) * EAR_FLAT
	return Vector3(p.x, p.y, p.z * 0.25 + front * 0.82)


## Curls a flick of fur to one side along its length.
static func _curl(p: Vector3, long: float, by: float) -> Vector3:
	var t := clampf(p.y / long, 0.0, 1.0)
	return Vector3(p.x + by * t * t, p.y, p.z)
