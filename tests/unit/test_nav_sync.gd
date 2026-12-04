extends GutTest
## The unit tests' navigation maps are synchronous (#542, tests/nav_sync.gd):
## a physics step after a level is rebuilt, the shared world map answers
## with the new level only, never the one just freed.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func _build(id: String) -> Node:
	var h: Node = HeistScript.new()
	add_child(h)
	h.players_root = Node3D.new()
	h.add_child(h.players_root)
	h._swap_level(id)
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h


func _regions(h: Node) -> Array[RID]:
	var out: Array[RID] = []
	for r in h.level.find_children("*", "NavigationRegion3D", true, false):
		out.append((r as NavigationRegion3D).get_rid())
	return out


func test_the_pre_run_hook_made_navigation_synchronous() -> void:
	assert_true(NavSync.applied(get_tree().root), "run with -gpre_run_script=res://tests/timing_hook.gd (tools/test.sh does)")


func test_a_rebuilt_level_answers_one_frame_later_without_the_old_one() -> void:
	if not NavSync.applied(get_tree().root):
		pending("needs the pre-run hook (tools/test.sh)")
		return
	var map: RID = get_viewport().world_3d.navigation_map
	var first := _build("bank")
	await wait_physics_frames(2)  # physics_frame fires before the step; the map syncs in it
	var p := Vector3(0, 0, 3)  # the bank's hall floor
	assert_true(_regions(first).has(NavigationServer3D.map_get_closest_point_owner(map, p)), "the bank answers")
	# Free it and build another target in the same frame, as a layout change does.
	remove_child(first)
	first.free()
	var second := _build("jewelry")
	await wait_physics_frames(2)  # physics_frame fires before the step; the map syncs in it
	var mine := _regions(second)
	var regs := NavigationServer3D.map_get_regions(map)
	assert_eq(regs.size(), mine.size(), "only the new level's regions")
	for q in [p, Vector3(0, 0, -10), Vector3(5, 0, 5), Vector3(-8, 3, 0)]:
		var owner := NavigationServer3D.map_get_closest_point_owner(map, q)
		assert_true(mine.has(owner), "%s: answered by the new level, not the freed one" % q)
	remove_child(second)
	second.free()
	await wait_physics_frames(2)  # physics_frame fires before the step; the map syncs in it
	assert_false(NavigationServer3D.map_get_closest_point_owner(map, p).is_valid(), "nothing left to answer")
