class_name NavSettle
extends RefCounted
## Tests: wait until a level's navmesh is really in the navigation map (#437).
## The map syncs on a background thread (navigation/world/map_use_async_iterations),
## so a fixed number of frames, or "the iteration id moved", can still query the
## map as it was before the level was built (another test's levels) when the
## machine is busy, as it is with the unit-test shards. This switches the map
## to syncing in full on each physics frame, then waits for a few. The navmesh is
## the same; it only arrives sooner. The map stays synchronous for the rest of
## the run, which only makes later tests' waits shorter. Since #542 the GUT
## pre-run hook makes every map and region synchronous from the start
## (tests/nav_sync.gd), so this is a few physics frames' wait.


static func settle(node: Node3D, frames := 3) -> void:
	var map: RID = node.get_world_3d().navigation_map
	NavigationServer3D.map_set_use_async_iterations(map, false)
	var tree := node.get_tree()
	for i in frames:
		await tree.physics_frame


## A navigation map of the level's own: a new map with the world map's settings,
## and every region and link under `node` moved onto it. A test that asks the
## map where the floor is (map_get_closest_point, map_get_path) then sees only
## this level. (Before #542 the shared world map could answer with an earlier
## test's freed level: its last iteration, built on a thread before the free,
## outlived the regions. tests/nav_sync.gd now keeps it current.) Free it with NavigationServer3D.free_rid
## once the level is gone.
static func own_map(node: Node3D, frames := 3) -> RID:
	var world: RID = node.get_world_3d().navigation_map
	var map := NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(map, NavigationServer3D.map_get_cell_size(world))
	NavigationServer3D.map_set_cell_height(map, NavigationServer3D.map_get_cell_height(world))
	NavigationServer3D.map_set_up(map, NavigationServer3D.map_get_up(world))
	NavigationServer3D.map_set_edge_connection_margin(map, NavigationServer3D.map_get_edge_connection_margin(world))
	NavigationServer3D.map_set_link_connection_radius(map, NavigationServer3D.map_get_link_connection_radius(world))
	NavigationServer3D.map_set_use_edge_connections(map, NavigationServer3D.map_get_use_edge_connections(world))
	NavigationServer3D.map_set_merge_rasterizer_cell_scale(map, NavigationServer3D.map_get_merge_rasterizer_cell_scale(world))
	NavigationServer3D.map_set_use_async_iterations(map, false)
	NavigationServer3D.map_set_active(map, true)
	for r in node.find_children("*", "NavigationRegion3D", true, false):
		(r as NavigationRegion3D).set_navigation_map(map)
	for l in node.find_children("*", "NavigationLink3D", true, false):
		(l as NavigationLink3D).set_navigation_map(map)
	var tree := node.get_tree()
	for i in frames:
		await tree.physics_frame
	return map
