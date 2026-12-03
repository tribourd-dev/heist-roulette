class_name NavSettle
extends RefCounted
## Tests: wait until a level's navmesh is really in the navigation map (#437).
## The map syncs on a background thread (navigation/world/map_use_async_iterations),
## so a fixed number of frames, or "the iteration id moved", can still query the
## map as it was before the level was built (another test's levels) when the
## machine is busy, as it is with the unit-test shards. This switches the map
## to syncing in full on each physics frame, then waits for a few. The navmesh is
## the same; it only arrives sooner. The map stays synchronous for the rest of
## the run, which only makes later tests' waits shorter.


static func settle(node: Node3D, frames := 3) -> void:
	var map: RID = node.get_world_3d().navigation_map
	NavigationServer3D.map_set_use_async_iterations(map, false)
	var tree := node.get_tree()
	for i in frames:
		await tree.physics_frame
