class_name ToyPhysics
extends RefCounted
## The toys' shared physics: what happens when they run into each other.
## Each toy still moves itself (its own gravity, and bounces off the floor,
## the walls and the slime: see toy.gd), and once a frame, before they move,
## the toybox has this sort out where they meet:
##
## - Round toys (Toy.solids(): circles, each with a mass and a bounce) bump
##   into each other: equal and opposite pushes, shared out by mass, with a
##   little friction, and they're moved apart so they don't overlap.
## - They also bump into the blocks of any block tower, inside the blocks'
##   own rigid-body solver (BlockTower.hit_circle()): a block can be knocked
##   spinning off the top, so a thrown ball brings a tower down, while a paper
##   plane, which weighs next to nothing, just nudges it.
##
## Masses are in the blocks' units (a block weighs about 1 at ui 1) and grow
## with the square of `ui`, as the blocks do. INF: nothing can push it (it's
## in your hand), though it still pushes everything else.
##
## The toys tell each other about rain the same way (rain_cloud.gd): drops
## stop on whatever catches_rain() and call its rained_on().

const FRICTION := 0.3
## Hits slower than this (pixels/second at ui 1) don't bounce, so things
## resting on each other stay put instead of jittering.
const REST_SPEED := 60.0


## A round part of a toy.
class Solid:
	var toy: Toy
	var p := Vector2.ZERO  # Middle (window pixels).
	var r := 1.0
	var v := Vector2.ZERO  # Pixels/second.
	var mass := 1.0
	var bounce := 0.5  # Share of the speed kept in a hit (the bouncier of two wins).

	func _init(p_: Vector2, r_: float, v_: Vector2, mass_: float, bounce_: float) -> void:
		p = p_
		r = r_
		v = v_
		mass = mass_
		bounce = bounce_

	func inv_mass() -> float:
		return 0.0 if is_inf(mass) else 1.0 / mass


## Resolves this frame's meetings between `toys`.
static func step(toys: Array[Toy], ui: float) -> void:
	var solids: Array[Solid] = []
	var towers: Array[BlockTower] = []
	for t in toys:
		if t is BlockTower:
			towers.append(t)
		for s in t.solids():
			s.toy = t
			solids.append(s)
	for i in solids.size():
		for j in range(i + 1, solids.size()):
			if solids[i].toy != solids[j].toy:
				_pair(solids[i], solids[j], ui)
	for s in solids:
		for tower in towers:
			if s.toy.is_queued_for_deletion():
				break
			var hit := tower.hit_circle(s)
			if not hit.is_empty():
				s.v += hit[0]
				s.p += hit[1]
				s.toy.bumped(s, hit[0], hit[1], hit[2])


## Two round things meeting.
static func _pair(a: Solid, b: Solid, ui: float) -> void:
	var d := b.p - a.p
	var dist := d.length()
	var reach := a.r + b.r
	if dist >= reach:
		return
	var ia := a.inv_mass()
	var ib := b.inv_mass()
	if ia + ib <= 0.0 or a.toy.is_queued_for_deletion() or b.toy.is_queued_for_deletion():
		return
	var n := d / dist if dist > 1.0e-4 else Vector2.UP
	var pen := reach - dist
	var push_a := -n * pen * ia / (ia + ib)
	var push_b := n * pen * ib / (ia + ib)
	var dva := Vector2.ZERO
	var dvb := Vector2.ZERO
	var rel := b.v - a.v
	var vn := rel.dot(n)
	if vn < 0.0 and (a.toy.meets(b.toy, -vn) or b.toy.meets(a.toy, -vn)):
		return  # Taken over (two slimelings merging).
	if vn < 0.0:
		var e := maxf(a.bounce, b.bounce) if -vn > REST_SPEED * ui else 0.0
		var j := -(1.0 + e) * vn / (ia + ib)
		var t := Vector2(-n.y, n.x)
		var jt := clampf(-rel.dot(t) / (ia + ib), -FRICTION * j, FRICTION * j)
		var impulse := n * j + t * jt  # On b; a gets the opposite.
		dva = -impulse * ia
		dvb = impulse * ib
	a.v += dva
	a.p += push_a
	b.v += dvb
	b.p += push_b
	a.toy.bumped(a, dva, push_a, maxf(-vn, 0.0))
	b.toy.bumped(b, dvb, push_b, maxf(-vn, 0.0))
