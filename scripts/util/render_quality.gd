class_name RenderQuality
extends RefCounted
## How hard the graphics card works: a preset of the settings that cost the
## most. High looks smoothest; Low uses the least power (laptops on battery,
## older computers, phones). The frame rate saves the most: between frames
## the graphics card has nothing to do.

enum { HIGH, MEDIUM, LOW }
const NAMES: PackedStringArray = ["High", "Medium", "Low"]
const DEFAULT := MEDIUM

## Multisampling of the slime: how smooth its edges are.
var msaa := Viewport.MSAA_2X
## Subdivisions of the slime's mesh: 4 is 2562 points, 3 is 642.
var mesh_detail := 4
## Frames per second while anything's going on.
var fps := 60
## Frames per second once everything has been calm for a moment (app/frame_pacer.gd).
var resting_fps := 30


static func preset(i: int) -> RenderQuality:
	var q := RenderQuality.new()
	match clampi(i, 0, NAMES.size() - 1):
		HIGH:
			q.msaa = Viewport.MSAA_4X
			q.resting_fps = 60
		LOW:
			# Keeps 2x multisampling: the slime's stage is small, so it costs
			# little, and without it the outline looks jagged.
			q.mesh_detail = 3
			q.fps = 30
			q.resting_fps = 20
	return q
