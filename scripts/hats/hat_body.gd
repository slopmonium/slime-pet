class_name HatBody
extends RefCounted
## What a hat's soft parts stay out of: the slime's body, as a rounded
## shape, |x|^p + |y|^p + |z|^p <= 1 (p = `power`), mapped onto the body by
## `xf` (stretched, turned and moved, into the stage's world). With p = 2
## it's a sphere, so the body is an ellipsoid; higher p squares it off,
## toward a box with rounded edges and corners.

## How far outside it nodes are kept, as a share of its size: a brim has
## some thickness, so a node right on the surface would leave the brim's
## underside inside.
const PAD := 0.03

var xf := Transform3D.IDENTITY
var power := 2.0

var _inv := Transform3D.IDENTITY


func _init(to_world := Transform3D.IDENTITY, roundness := 2.0) -> void:
	xf = to_world
	power = roundness
	_inv = to_world.affine_inverse()


## Where a node at `p` (world) should be: if it's inside (or within PAD of
## the surface), pushed straight out from the middle to PAD outside; else
## where it is.
func push_out(p: Vector3) -> Vector3:
	var local := _inv * p
	var n := _size(local)
	if n >= 1.0 + PAD or n < 1.0e-6:
		return p
	return xf * (local * ((1.0 + PAD) / n))


## How far `p` (world) must move along `dir` (world, unit length) to be out
## of it: 0 if it's out already.
func clearance(p: Vector3, dir: Vector3) -> float:
	if _size(_inv * p) >= 1.0:
		return 0.0
	var lo := 0.0
	var hi := 2.0 * (xf.basis.x.length() + xf.basis.y.length() + xf.basis.z.length())
	for i in 14:
		var mid := (lo + hi) * 0.5
		if _size(_inv * (p + dir * mid)) < 1.0:
			lo = mid
		else:
			hi = mid
	return hi


## How far out `local` is (in the unit shape's space): 1 on its surface.
func _size(local: Vector3) -> float:
	if power == 2.0:
		return local.length()
	var a := local.abs()
	return pow(pow(a.x, power) + pow(a.y, power) + pow(a.z, power), 1.0 / power)
