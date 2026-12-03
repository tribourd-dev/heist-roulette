class_name Reach
extends RefCounted
## Things the crew needs stay reachable (#413, Part 2 of the physics spec): a
## loot bag, job item or tool that comes to rest out of reach (on top of a
## shelf, wedged in a gap, off a ledge) goes to the nearest walkable point
## instead, so a throw can never soft-lock the heist. Carryable._settled asks.

## Further than this (m) from the navmesh counts as out of reach.
const MAX_GAP := 1.5
## Nearest walkable point further than this (m) away: nothing to snap to (a
## navmesh-less spot, tests); it stays where it lies.
const SEARCH := 12.0


## Pure: does something resting at `rest` (the floor point under it) need moving
## to `nav_point`, the nearest walkable point?
static func needs_move(rest: Vector3, nav_point: Vector3, max_gap := MAX_GAP) -> bool:
	if not rest.is_finite() or not nav_point.is_finite():
		return false
	return rest.distance_to(nav_point) > max_gap


## The nearest walkable point to `rest` on `level`'s navmesh, or `rest` itself
## when there's no navmesh there (yet) or it's further than SEARCH.
static func nearest(level: Node3D, rest: Vector3) -> Vector3:
	if level == null or not level.is_inside_tree() or not rest.is_finite():
		return rest
	var map := level.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0 or NavigationServer3D.map_get_regions(map).is_empty():
		return rest
	if not NavigationServer3D.map_get_closest_point_owner(map, rest).is_valid():
		return rest
	var p := NavigationServer3D.map_get_closest_point(map, rest)
	if not p.is_finite() or p.distance_to(rest) > SEARCH:
		return rest
	return p


## Where something resting at `rest` should go: the nearest walkable point if
## it's out of reach, otherwise `rest`.
static func target(level: Node3D, rest: Vector3, max_gap := MAX_GAP) -> Vector3:
	var p := nearest(level, rest)
	return p if needs_move(rest, p, max_gap) else rest
