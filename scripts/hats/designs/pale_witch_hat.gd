class_name PaleWitchHat
extends HatDesign
## A pale, weathered witch's hat: a rumpled crown, flared where it meets
## the brim, rising into a cone whose top flops over in a soft bend, so the
## tip hangs; a wide brim, well past the slime's sides, that sags at the
## sides, with a wavy edge and a dark lining; and a band of twisting silver
## vines. The brim is soft and flaps up and down; the crown holds its
## shape, only its hanging tip bobbing.
##
## The crown is a tube swept along a curved spine, so its tip can bend past
## level and point down (a lathe warped by height alone can't).

const FELT := Color(0.84, 0.87, 0.91)
const LINING := Color(0.22, 0.28, 0.4)
const SILVER := Color(0.56, 0.61, 0.7)
const R := 36.0  # Crown radius at the band.
const CORE := 19.0  # Its radius above the flare (tapering to the tip).
const TAPER := 0.9  # How that narrows to the tip (lower keeps the bend fuller).
const FLARE := 14.0  # How quickly the flare narrows going up.
const BRIM := 72.0  # Out to the brim's edge (the slime is 50 to its side).
const SPOKES := 16
## The brim's rings of nodes (close together near the band, where it rests
## on the head, so it doesn't cut through it between them), and how stiff
## each is: stiffest by the band, so it holds itself up.
const RINGS: PackedFloat32Array = [34.0, 40.0, 47.0, 55.0, 63.0, 72.0]
const RING_STIFF: PackedFloat32Array = [1.0, 0.85, 0.72, 0.64, 0.57, 0.52]
## The crown's spine, LENGTH long, bending toward BEND_DIR (back and to the
## right, BEND_TURN round from the right): it leans LEAN radians over its
## length, and its top flops over a further TURN radians, the bend easing in
## from BEND_FROM (a share of the length) and easing out at the tip, like
## cloth sagging under its own weight.
const LENGTH := 82.0
const LEAN := 0.22
const TURN := 2.5
const BEND_FROM := 0.3
const BEND_TURN := deg_to_rad(53.5)
const BEND_DIR := Vector3(cos(BEND_TURN), 0.0, -sin(BEND_TURN))
const SPINE: PackedFloat32Array = [0.0, 8.0, 18.0, 30.0, 42.0, 52.0, 62.0, 72.0, 82.0]  # Where its nodes are, along it.
## How stiff each of them is: firm up into the bend, then the hanging tip
## bobs a little.
const SPINE_STIFF: PackedFloat32Array = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.85, 0.75, 0.7]
const PATH_STEP := 0.5
const BAND_Y := 3.0  # The middle of the vines.

var _h := BEND_DIR.normalized()
var _axis := Vector3.UP.cross(BEND_DIR.normalized())
var _path := PackedVector3Array()  # The spine, every PATH_STEP along it.


func _init() -> void:
	id = "pale_witch"
	title = "Pale Witch Hat"
	cheer = "Ooh, so mysterious!"
	seat = 0.82
	lean = Vector3(0.05, 0.0, -0.04)
	height = 56.0
	width = BRIM
	# Out on the brim, front left, away from the flopped tip and where the
	# brim sags less than at the very side.
	hold = Vector3(-37.0, 0.0, 37.0)
	hold.y = _lift(hold) + 1.0
	var p := Vector3.ZERO
	_path.append(p)
	for i in ceili(LENGTH / PATH_STEP) + 1:
		var a := _turn((i + 0.5) * PATH_STEP)
		p += (Vector3.UP * cos(a) + _h * sin(a)) * PATH_STEP
		_path.append(p)


func build(rig: HatRig, mesh: HatMesh) -> void:
	# The crown bends along a chain of nodes up its spine, the bottom two held.
	var crown := rig.add(HatPart.new())
	crown.drag = 3.5
	var nodes := PackedInt32Array()
	var at := PackedVector3Array()
	for i in SPINE.size():
		var p := _spine(SPINE[i])
		var n := crown.add(p, -1 if i < 2 else i - 1, SPINE_STIFF[i], _radius(SPINE[i]) + 3.0)
		nodes.append(crown.first + n)
		at.append(p)
	mesh.bind(HatMesh.along(nodes, at))
	mesh.paint(FELT, 0.05)
	var prof := PackedVector2Array()
	for i in 29:
		var s := -3.0 + (LENGTH + 3.0) * float(i) / 28.0
		prof.append(Vector2(_radius(s), s))
	mesh.lathe(prof, 36, Transform3D.IDENTITY, _sweep)
	_vines(mesh)

	var brim := HatDesign.soft_brim(rig, SPOKES, RINGS, _lift, RING_STIFF, 0.55)
	brim.drag = 2.5
	brim.flap = 0.65
	mesh.bind(HatDesign.brim_binder(brim, SPOKES, RINGS))
	var cut := HatDesign.brim_profile(R - 3.0, BRIM, 2.0, 3.5)
	var under := _first_crease(cut)
	mesh.paint(LINING, 0.02)
	mesh.lathe(cut.slice(0, under), 72, Transform3D.IDENTITY, HatDesign.lifted(_lift))
	mesh.paint(FELT, 0.05)
	mesh.lathe(cut.slice(under), 72, Transform3D.IDENTITY, HatDesign.lifted(_lift))


## The crown's radius `s` along its spine: flared at the band (wide enough
## all round the top of the head), then tapering to the tip.
func _radius(s: float) -> float:
	var t := clampf(s / LENGTH, 0.0, 1.0)
	return CORE * pow(1.0 - t, TAPER) + (R - CORE) * exp(-maxf(s, 0.0) / FLARE)


## How far the spine has turned from straight up, `s` along it. The flop
## turns at a rate that rises and falls smoothly (a raised cosine), so the
## bend has no corners.
func _turn(s: float) -> float:
	var t := clampf(s / LENGTH, 0.0, 1.0)
	var v := clampf((t - BEND_FROM) / (1.0 - BEND_FROM), 0.0, 1.0)
	return LEAN * t + TURN * (v - sin(TAU * v) / TAU)


## How fast it's turning there (radians per unit).
func _curl(s: float) -> float:
	var t := clampf(s / LENGTH, 0.0, 1.0)
	var v := clampf((t - BEND_FROM) / (1.0 - BEND_FROM), 0.0, 1.0)
	return (LEAN + TURN * (1.0 - cos(TAU * v)) / (1.0 - BEND_FROM)) / LENGTH


## The spine's point `s` along it (below the band it carries straight on down).
func _spine(s: float) -> Vector3:
	if s <= 0.0:
		return Vector3(0.0, s, 0.0)
	var f := s / PATH_STEP
	var i := mini(int(f), _path.size() - 2)
	return _path[i].lerp(_path[i + 1], f - i)


## Bends the crown's straight lathe (height = distance along the spine)
## round the spine, rumpled. The inside of the bend is squeezed so it folds
## rather than passing through itself.
func _sweep(p: Vector3) -> Vector3:
	var s := p.y
	var t := clampf(s / LENGTH, 0.0, 1.0)
	var a := atan2(p.z, p.x)
	var rumple := 0.2 * smoothstep(0.1, 0.3, t) * (1.0 - 0.6 * t)
	var w := 1.0 + rumple * (0.55 * sin(a * 3.0 + t * 6.0) + 0.35 * sin(a * 5.0 - t * 11.0 + 1.0) + 0.25 * sin(a * 8.0 + t * 17.0))
	var q := Vector3(p.x * w, 0.0, p.z * w)
	var c := q.dot(_h)
	if c > 0.0:
		# Short of the bend's centre (1 / curl), smoothly, and only near it.
		var k := _curl(s) * c
		q += _h * (c / pow(1.0 + k * k * k * k, 0.25) - c)
	return _spine(s) + Basis(_axis, _turn(s)) * q


## The band: two silver vines twisting round the crown, with curls along them.
func _vines(mesh: HatMesh) -> void:
	mesh.paint(SILVER, 0.85)
	for v in 2:
		var tube := PackedVector2Array()
		for i in 9:
			var b := -PI * 0.5 + TAU * i / 8.0
			tube.append(Vector2(R + 0.95 * cos(b), BAND_Y + 0.95 * sin(b)))
		var phase := 1.7 * v
		mesh.lathe(tube, 96, Transform3D.IDENTITY, func(p: Vector3) -> Vector3:
			var a := atan2(p.z, p.x)
			var off := Vector2(Vector2(p.x, p.z).length() - R, p.y - BAND_Y)
			var y := BAND_Y + _vine_wave(a, phase)
			var r := _radius(y) + 0.5 + off.x
			return Vector3(cos(a) * r, y + off.y, sin(a) * r))
	# Curls: little silver loops facing out, along the first vine.
	for k in 9:
		var a := TAU * k / 9.0 + 0.3
		var big := 3.2 if k % 3 == 0 else 2.2
		var y := BAND_Y + _vine_wave(a, 0.0) + (1.2 if k % 2 == 0 else -1.0)
		var out := Vector3(cos(a), 0.0, sin(a))
		var along := Vector3(-sin(a), 0.0, cos(a))
		var ring := PackedVector2Array()
		for i in 9:
			var b := -PI * 0.5 + TAU * i / 8.0
			ring.append(Vector2(big + 0.65 * cos(b), 0.65 * sin(b)))
		var tilt := Basis(along, 0.35 if k % 2 == 0 else -0.3)
		var xf := Transform3D(tilt * Basis(along, out, along.cross(out)), out * (_radius(y) + 0.9) + Vector3(0.0, y, 0.0))
		mesh.lathe(ring, 14, xf)
		if k % 3 == 0:
			mesh.ball(out * (_radius(y) + 1.0) + Vector3(0.0, y, 0.0), 1.2, Vector3.ONE, 8)


## How far a vine rises and falls round the crown (`phase` sets it apart
## from the other).
func _vine_wave(a: float, phase: float) -> float:
	return 1.3 * sin(a * 6.0 + phase) + 0.5 * sin(a * 11.0 + 1.0 + phase * 2.0)


## The brim's droop: a gentle slope down from the band, sagging much
## further at the sides (the hat's outline), with a wavy edge. Least in
## front, so it doesn't hide the slime's eyes.
func _lift(p: Vector3) -> float:
	var out := clampf((Vector2(p.x, p.z).length() - R) / (BRIM - R), 0.0, 1.0)
	var a := atan2(p.z, p.x)
	var side := cos(a) * cos(a)
	var sag := -(4.0 + 20.0 * side) * pow(out, 1.3) - 2.0 * out
	return sag + out * out * (2.8 * sin(a * 5.0 + 0.7) + 1.2 * sin(a * 9.0 + 2.0))


## Where a profile's first crease is (the first point repeated): for a
## brim_profile(), where its underside ends.
static func _first_crease(profile: PackedVector2Array) -> int:
	for i in range(1, profile.size()):
		if profile[i].is_equal_approx(profile[i - 1]):
			return i
	return profile.size()
