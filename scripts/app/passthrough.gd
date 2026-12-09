class_name Passthrough
extends RefCounted
## Builds the one polygon we give to Window.mouse_passthrough_polygon.
##
## The OS only takes a single polygon, but we have several things on screen
## (the slime, snacks, bubbles, particles). So we:
##   1. union overlapping shapes into "islands" (overlaps would otherwise cancel
##      out under the even-odd fill rule the OSes use), then
##   2. stitch the islands together with zero-width "bridges": walk from the
##      first island to each other island and back along the same line. A
##      line walked out and back encloses no area, so only the islands count.
##
## On Windows this polygon also clips what gets drawn, so everything visible
## must be inside it. On Linux (X11) and macOS it only affects the mouse.


static func combine(regions: Array[PackedVector2Array]) -> PackedVector2Array:
	var out := bridge(union(regions))
	for i in out.size():
		out[i] = out[i].round()
	return out


static func union(regions: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var islands: Array[PackedVector2Array] = []
	for region in regions:
		if region.size() < 3:
			continue
		var current := region
		var i := 0
		while i < islands.size():
			if Geometry2D.intersect_polygons(islands[i], current).is_empty():
				i += 1
				continue
			current = _largest(Geometry2D.merge_polygons(islands[i], current))
			islands.remove_at(i)
			i = 0  # The bigger shape may now touch islands we already checked.
		islands.append(current)
	return islands


static func bridge(islands: Array[PackedVector2Array]) -> PackedVector2Array:
	if islands.is_empty():
		return PackedVector2Array()
	if islands.size() == 1:
		return islands[0]
	var out := islands[0].duplicate()
	var anchor := islands[0][0]
	out.append(anchor)  # Close the first island's loop.
	for k in range(1, islands.size()):
		var island := islands[k]
		out.append_array(island)  # Bridge out to this island and walk around it...
		out.append(island[0])
		out.append(anchor)  # ...then walk back along the same bridge.
	return out


static func _largest(polys: Array[PackedVector2Array]) -> PackedVector2Array:
	# A union can return an outline plus holes; the outline is the biggest one.
	var best := PackedVector2Array()
	var best_area := -1.0
	for p in polys:
		var area := absf(_area(p))
		if area > best_area:
			best_area = area
			best = p
	return best


static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		var j := (i + 1) % p.size()
		a += p[i].x * p[j].y - p[j].x * p[i].y
	return a * 0.5
