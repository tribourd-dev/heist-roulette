extends GutTest
## K11 (Phase 6): a guard pulled off his route (here the bank's office guard,
## out in the hall after following a noise) walks back to his patrol through
## the doorway instead of pressing into the wall.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const GuardScript := preload("res://scripts/gameplay/guard.gd")

var heist: Node


func before_each() -> void:
	# A world of its own: the shared world's navigation map can still answer
	# with an earlier test's level (another layout of the bank, its office door
	# elsewhere), and the guard walked into that wall. Its own World3D has only
	# this level on its map.
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.world_3d = World3D.new()
	add_child_autofree(vp)
	heist = HeistScript.new()
	vp.add_child(heist)
	heist.players_root = Node3D.new()
	vp.add_child(heist.players_root)
	heist.reset_state()
	heist.start_heist()
	for g in heist.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	# The navmesh is ready once the street is on the map.
	var map: RID = heist.level.get_world_3d().navigation_map
	for i in 120:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0 \
				and NavigationServer3D.map_get_closest_point(map, Vector3(0, 0, 3)).distance_to(Vector3(0, 0, 3)) < 1.0:
			break
	await NavSettle.settle(heist.level)  # "> 0" can still be an older map (#437)


func _office_guard() -> Node3D:
	for g in heist.get_guards():
		if g.name == "GuardOffice":
			return g
	return null


func test_office_guard_walks_back_into_the_office_from_the_hall() -> void:
	var g := _office_guard()
	assert_not_null(g)
	heist.office_door_open = true  # as in the Phase 3 run: picked open, then he followed a noise out
	g.global_position = Vector3(-11.5, 0, -9.3)  # where the Phase 3 bot saw him stuck (clear of the #259 closet)
	var target_i := 0
	for i in g.waypoints.size():
		if g.waypoints[i].z < -11.0:
			target_i = i
			break
	g._wp = target_i
	g.process_mode = Node.PROCESS_MODE_INHERIT  # his own physics loop: patrol, no players in the level
	for i in 600:  # 10 s at 60 Hz
		await get_tree().physics_frame
	assert_lt(g.global_position.z, -10.5, "back inside the office (at %s)" % g.global_position)


func test_steer_point_skips_the_point_we_stand_on() -> void:
	var path := PackedVector3Array([Vector3(1, 0.5, 1), Vector3(1, 0.5, 4), Vector3(5, 0.5, 4)])
	var me := Vector3(1.02, 0, 1.0)
	assert_eq(GuardScript.steer_point(me, path[0], path, 0), path[1], "standing on point 0: steer for point 1")
	assert_eq(GuardScript.steer_point(Vector3(0, 0, 0), path[0], path, 0), path[0], "away from it: keep it")
	assert_eq(GuardScript.steer_point(Vector3(5, 0, 4), path[2], path, 2), path[2], "the last point: nothing after it")
	assert_eq(Civilian.steer_point(me, path[0], path, 0), path[1], "civilians steer the same way")


func test_a_blocked_guard_moves_on_to_the_next_waypoint() -> void:
	var g := _office_guard()
	g.process_mode = Node.PROCESS_MODE_INHERIT
	# Pin him in place: a crate he can't get past, right on his heels.
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.5, 3, 2.5)
	shape.shape = box
	wall.add_child(shape)
	add_child_autofree(wall)
	var wp0: Vector3 = g.waypoints[g._wp]
	var dir: Vector3 = (wp0 - g.global_position) * Vector3(1, 0, 1)
	if dir.length() < 0.5:
		dir = Vector3(1, 0, 0)
	wall.global_position = g.global_position + dir.normalized() * 1.8 + Vector3(0, 1.5, 0)
	var start_wp: int = g._wp
	for i in int((GuardScript.STUCK_TIME + 1.0) * 60):
		await get_tree().physics_frame
	assert_ne(g._wp, start_wp, "gave up on the blocked waypoint")


func test_a_repath_doesnt_reuse_a_stale_skip() -> void:
	var path := PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(2, 0, 0)])
	assert_eq(GuardScript.resume_index(path, 1, Vector3(1, 0, 0)), 1, "same path: carry on from where we skipped to")
	var repath := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.5, 0, 0), Vector3(1, 0, 0), Vector3(2, 0, 0)])
	assert_eq(GuardScript.resume_index(repath, 1, Vector3(1, 0, 0)), -1, "renumbered: forget it (the doorway jitter)")
	assert_eq(GuardScript.resume_index(path, 5, Vector3(1, 0, 0)), -1, "past the end: forget it")
	assert_eq(Civilian.resume_index(repath, 2, Vector3(1, 0, 0)), 2, "civilians steer the same way")
