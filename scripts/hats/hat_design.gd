class_name HatDesign
extends RefCounted
## A kind of hat: its name, where it sits on the head, its moving parts and
## its mesh. One design can make any number of hats (the slime's, and the
## menu's previews), so it keeps no state: build() fills a fresh rig and
## mesh each time.
##
## Hat units are the slime's rest units: the slime is 100 wide and 68 tall.
## In hat space y is up, +z points toward you and the origin is the middle
## of the band, where the hat sits on the head. The head's radius at
## height y above the feet is SlimeShape.radius_at(y): a crown should be
## about that wide at its seat, so the head doesn't poke out of it.

var id := ""
var title := ""
var cheer := ""  # What the slime says when it puts it on.
## Where its band sits on the head, as a share of the slime's height above
## its feet (1 = the very top).
var seat := 0.88
## How it's worn (radians about x, y and z): tipped toward you a little by
## default, so you see the brim from a bit above, as in a cartoon.
var lean := Vector3(0.22, 0.0, 0.0)
## The radius of the band it rests on, hat units: it tips on the band's
## edge, not its middle, so it never sinks into the head. 0: as wide as the
## head where it sits.
var rim := 0.0
var height := 40.0  # From the band to the top of the hat, hat units.
## Where things the slime carries on its head sit on this hat (a butterfly,
## the paper plane, a snowball, a block, a bird), hat space: somewhere that
## suits its shape, like a flat top, a pom-pom or a brim. INF: the very top
## (0, height, 0). It rides along with whatever's there (SlimeHat.hold_point()).
var hold := Vector3.INF
var width := 40.0  # Half its width, hat units (for the menu's previews).
## Worn round the body (a scarf), not on the head: it sits at `seat` with
## the body, however the head stretches, and isn't pushed up out of it.
var round_body := false


## Gives `rig` this hat's moving parts (and a propeller's spin) and `mesh`
## its pieces. Add each part to the rig before giving it nodes: a part's
## nodes are numbered after the parts before it.
func build(_rig: HatRig, _mesh: HatMesh) -> void:
	pass


## A brim that moves: rings of nodes round y at `radii` (the first ring
## pinned where the brim leaves the crown), each `spokes` nodes round,
## hanging outward one ring from the next and linked round each ring like
## cloth. `lift` gives its height at a point (a Callable taking a Vector3 in
## hat space and returning a float); `stiff` is each ring's stiffness.
static func soft_brim(rig: HatRig, spokes: int, radii: PackedFloat32Array, lift: Callable, stiff: PackedFloat32Array, link_stiff := 0.5) -> HatPart:
	var part := rig.add(HatPart.new())
	for i in radii.size():
		var reach := (radii[i] - radii[i - 1]) * 0.6 if i > 0 else 2.0
		for j in spokes:
			var a := TAU * j / spokes
			var at := Vector3(cos(a) * radii[i], 0.0, sin(a) * radii[i])
			at.y = lift.call(at)
			part.add(at, -1 if i == 0 else (i - 1) * spokes + j, stiff[i], reach)
	for i in range(1, radii.size()):
		for j in spokes:
			part.link(i * spokes + j, i * spokes + (j + 1) % spokes, link_stiff)
	return part


## Ties a mesh to a soft_brim().
static func brim_binder(part: HatPart, spokes: int, radii: PackedFloat32Array) -> Callable:
	return HatMesh.grid(spokes, radii, func(ring: int, spoke: int) -> int: return part.first + ring * spokes + spoke)


## A brim's cross-section for HatMesh.lathe(): flat underneath from `inner`
## out to `outer`, a rounded rim, and flat on top, `thick` through, with
## rings every `step` or so (a soft brim needs them to bend smoothly).
static func brim_profile(inner: float, outer: float, thick: float, step := 4.0) -> PackedVector2Array:
	var h := thick * 0.5
	var edge := outer - h
	var n := maxi(1, ceili((edge - inner) / step))
	var p := PackedVector2Array()
	for i in n + 1:
		p.append(Vector2(lerpf(inner, edge, float(i) / n), -h))
	p.append(p[p.size() - 1])  # Crease.
	for i in range(1, 6):
		var a := -PI * 0.5 + PI * i / 6.0
		p.append(Vector2(edge + cos(a) * h, sin(a) * h))
	p.append(Vector2(edge, h))
	p.append(Vector2(edge, h))  # Crease.
	for i in range(1, n + 1):
		p.append(Vector2(lerpf(edge, inner, float(i) / n), h))
	return p


## A warp for HatMesh.lathe() that raises each point by `lift` (as above).
static func lifted(lift: Callable) -> Callable:
	return func(p: Vector3) -> Vector3:
		return Vector3(p.x, p.y + float(lift.call(p)), p.z)


## A pom-pom on a short springy stalk from `at` (hat space), `r` across,
## bobbing about. Uses `mesh`'s binding for nothing else after.
static func pom_pom(rig: HatRig, mesh: HatMesh, at: Vector3, r: float, color: Color, stiff := 0.35) -> HatPart:
	var part := rig.add(HatPart.new())
	part.drag = 1.0
	part.add(at, -1, 1.0, 1.0)
	var ball := part.add(at + Vector3(0.0, r * 0.8, 0.0), 0, stiff, r + 1.0)
	mesh.bind(HatMesh.on(part.first + ball))
	mesh.paint(color, 0.05)
	mesh.ball(at + Vector3(0.0, r * 0.8, 0.0), r, Vector3.ONE, 14, fluffy)
	return part


## A warp for HatMesh.ball() that roughens it into fluff.
static func fluffy(p: Vector3) -> Vector3:
	var r := p.length()
	if r < 1.0e-4:
		return p
	var n := p / r
	return p * (1.0 + 0.12 * sin(n.x * 9.0 + n.y * 4.0) * sin(n.y * 8.0 - n.z * 5.0) + 0.06 * sin(n.z * 13.0 + n.x * 7.0))
