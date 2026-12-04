extends GutTest
## NavReady (#550): after a level swap on the same world, the map's iteration
## id stays above 0 while it answers with the freed level (or nothing). Game
## code that plans on the navmesh waits for NavReady instead, which is only
## true once the map answers with regions that are in the tree now. The world
## here is the game's: its own World3D with async map and region iterations.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var vp: SubViewport
var heist: Node
var map: RID


func before_each() -> void:
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.world_3d = World3D.new()
	add_child_autofree(vp)
	map = vp.find_world_3d().navigation_map  # own_world_3d: the viewport's own copy, not world_3d
	NavigationServer3D.map_set_use_async_iterations(map, true)  # as in the game (the unit tests' maps are sync)
	heist = HeistScript.new()
	vp.add_child(heist)
	heist.players_root = Node3D.new()
	vp.add_child(heist.players_root)


func _swap(id: String) -> void:
	heist._swap_level(id)
	for g in heist.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	for r in heist.level.find_children("*", "NavigationRegion3D", true, false):
		NavigationServer3D.region_set_use_async_iterations((r as NavigationRegion3D).get_rid(), true)


func _mine() -> Array[RID]:
	var out: Array[RID] = []
	for r in heist.level.find_children("*", "NavigationRegion3D", true, false):
		out.append((r as NavigationRegion3D).get_rid())
	return out


func _wait_ready(p: Vector3) -> bool:
	for i in 240:
		await get_tree().physics_frame
		if NavReady.ready(map, p):
			return true
	return false


func test_not_ready_before_any_navmesh() -> void:
	assert_false(NavReady.ready(map, Vector3.ZERO), "a new map has nothing to answer with")
	assert_false(NavReady.ready(RID(), Vector3.ZERO))


func test_a_swapped_level_is_never_answered_for_by_the_freed_one() -> void:
	var p := Vector3(0, 0, 3)
	_swap("bank")
	assert_true(await _wait_ready(p), "the bank's navmesh arrives")
	var old := _mine()
	assert_true(old.has(NavigationServer3D.map_get_closest_point_owner(map, p)))
	# Play again on another target: the bank is freed, the jewelry store built,
	# in the same frame.
	_swap("jewelry")
	var mine := _mine()
	var stale_frames := 0
	var ready := false
	for i in 240:
		var owner := NavigationServer3D.map_get_closest_point_owner(map, p)
		var it := NavigationServer3D.map_get_iteration_id(map)
		if it > 0 and not mine.has(owner):
			stale_frames += 1  # what "iteration > 0" would have taken as ready
		if NavReady.ready(map, p):
			assert_true(mine.has(owner), "frame %d: ready only with the new level's floor" % i)
			ready = true
			break
		await get_tree().physics_frame
	assert_true(ready, "the jewelry store's navmesh arrives")
	assert_gt(stale_frames, 0, "the window #550 is about (iteration > 0, old or no answers) was there")
	gut.p("frames with iteration > 0 but not the new level: %d" % stale_frames)


func test_guards_dont_snap_to_a_freed_floor() -> void:
	_swap("bank")
	assert_true(await _wait_ready(Vector3(0, 0, 3)))
	_swap("jewelry")
	var g: Node3D = heist.get_guards()[0]
	var far := Vector3(0, 0, 3) + Vector3(0.3, 0, 0.3)
	var mine := _mine()
	var snapped: Vector3 = g._snap(far)
	if snapped != far:  # it snapped: then the floor must be this level's
		assert_true(mine.has(NavigationServer3D.map_get_closest_point_owner(map, snapped)))
	else:
		pass_test("not ready yet: the point is kept as it is")


func test_reach_waits_for_the_new_level() -> void:
	_swap("bank")
	assert_true(await _wait_ready(Vector3(0, 0, 3)))
	_swap("jewelry")
	var rest := Vector3(0.2, 0.5, 3.1)
	var p := Reach.nearest(heist.level, rest)
	assert_eq(p, rest, "the frame of the swap: no answer from the freed bank")
