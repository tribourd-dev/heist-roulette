class_name NavSync
extends RefCounted
## Unit tests: navigation maps and regions sync in full on each physics frame
## (#542). The game builds them on background threads
## (navigation/world/map_use_async_iterations and region_use_async_iterations),
## so a map can go on answering with a level that is already gone: the last
## iteration built before the free, or one already in flight, is what queries
## see until the next one lands. A unit test that frees a level and builds the
## next one in the same frame (GUT's script changes, layout rebuilds) then got
## the old floor or walls (test_guard_return, test_grand_bank_room_roles), and
## a new level's regions took ~15 frames more to answer at all. Synchronous,
## the map is exactly the regions in the tree one physics frame after a build.
## The navmeshes are the same; only when they arrive changes. Called by the GUT
## pre-run hook (tests/timing_hook.gd), so tools/test.sh and .gutconfig.json
## runs get it before the first test.


static func apply(root: Window) -> void:
	# New maps (a test's own World3D or NavSettle.own_map) and new regions read these.
	ProjectSettings.set_setting("navigation/world/map_use_async_iterations", false)
	ProjectSettings.set_setting("navigation/world/region_use_async_iterations", false)
	NavigationServer3D.map_set_use_async_iterations(root.world_3d.navigation_map, false)


## Whether apply() ran in this process (tests that need it say so when it didn't).
static func applied(root: Window) -> bool:
	return not NavigationServer3D.map_get_use_async_iterations(root.world_3d.navigation_map) \
		and not bool(ProjectSettings.get_setting("navigation/world/region_use_async_iterations", true))
