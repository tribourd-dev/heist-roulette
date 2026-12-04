class_name NavReady
extends RefCounted
## Is a navigation map answering with the level that's in the tree now (#550)?
## Maps and regions sync on background threads, so after Play again or a
## job-board switch the map's iteration id stays above 0 while, for a few
## frames (~15 for the Grand Bank), queries answer with the freed level's floor
## and walls, or with nothing while the new regions build. "Iteration > 0" and
## "the region list isn't empty" both pass in that window (the region list
## updates at once). Ready means: the floor nearest `probe` belongs to a region
## that is on the map now. Once true it holds until the map's iteration moves or
## a level leaves the tree (Level._exit_tree forgets its map), so callers can ask
## every frame. One probe stands for the whole map: a level's regions (the Grand
## Bank's 56 zones) were seen to arrive in one iteration; if some ever came an
## iteration later, paths across them would be missing for that iteration.

## map RID -> the iteration id it was last found ready on.
static var _ready_on: Dictionary = {}
## map RID -> the iteration id when a level left it: that iteration (built with
## the level) is never ready, even though the freed regions are still listed
## on the map until the server catches up.
static var _left_on: Dictionary = {}


## Whether `map` answers with live regions (checked at the floor nearest `probe`).
static func ready(map: RID, probe: Vector3) -> bool:
	if not map.is_valid():
		return false
	var it := NavigationServer3D.map_get_iteration_id(map)
	if it == 0:
		return false
	if int(_ready_on.get(map, -1)) == it:
		return true
	if int(_left_on.get(map, -1)) == it:
		return false  # still the iteration of a level that has gone
	var owner := NavigationServer3D.map_get_closest_point_owner(map, probe)
	if not owner.is_valid() or not NavigationServer3D.map_get_regions(map).has(owner):
		return false  # a freed level's iteration, or the new regions not built yet
	_ready_on[map] = it
	return true


## `node`'s world map is ready (see ready()); false outside the tree.
static func ready_at(node: Node3D, probe: Vector3) -> bool:
	return node != null and node.is_inside_tree() and ready(node.get_world_3d().navigation_map, probe)


## A level left `map`: its answers may outlive it until the next sync.
static func forget(map: RID) -> void:
	_ready_on.erase(map)
	if map.is_valid():
		_left_on[map] = NavigationServer3D.map_get_iteration_id(map)
