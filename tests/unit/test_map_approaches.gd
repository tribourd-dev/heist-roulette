extends GutTest
## Big maps (#259): every target that declares ways in (Level.approaches())
## has at least 3, covering quiet, social and loud, with distinct entries; every
## gate exists; and each approach's whole path is walkable by a player capsule
## (crouched in vents) once its gates are open (ApproachCheck), on layout
## seeds 0, 1 (mirrored) and 2. Plus the building blocks themselves.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const PlayerScript := preload("res://scripts/gameplay/player.gd")
## Targets converted to big maps so far: each must declare its ways in.
const BIG_MAPS: Array[String] = ["bank", "jewelry", "casino", "depot", "chemical", "museum", "mansion", "marina"]


func _build(id: String, layout_seed: int) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level(id)
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h.level


func test_big_maps_declare_varied_ways_in() -> void:
	for id in Levels.ALL:
		var lvl: Level = Levels.create(id)
		var aps := lvl.approaches()
		lvl.free()
		if not id in BIG_MAPS:
			continue
		assert_gte(aps.size(), 3, "%s: at least 3 ways in" % id)
		var kinds := {}
		var entries := {}
		for a in aps:
			kinds[a.kind] = true
			assert_true(a.kind in ["quiet", "social", "loud"], "%s %s kind" % [id, a.id])
			assert_gte(a.path.size(), 2, "%s %s path" % [id, a.id])
			# Where it leaves the shared street: the second point onwards differs.
			entries[str(ApproachCheck.point_of(a.path[2 if a.path.size() > 2 else 1]))] = true
		for k in ["quiet", "social", "loud"]:
			assert_true(kinds.has(k), "%s has a %s way in" % [id, k])
		assert_eq(entries.size(), aps.size(), "%s: every way in goes in somewhere different" % id)


func _check(id: String, layout_seed: int) -> void:
	var lvl := _build(id, layout_seed)
	await wait_physics_frames(2)
	for a in lvl.approaches():
		var missing := ApproachCheck.open_gates(lvl, a, true)
		assert_eq(missing, [] as Array[String], "%s seed %d %s: its gates exist" % [id, layout_seed, a.id])
		await wait_physics_frames(1)
		var leg := ApproachCheck.blocked_leg(lvl, a)
		var at := "" if leg < 0 else " (blocked from %s to %s)" % [ApproachCheck.point_of(a.path[leg - 1]), ApproachCheck.point_of(a.path[leg])]
		assert_eq(leg, -1, "%s seed %d: %s is walkable%s" % [id, layout_seed, a.id, at])
		ApproachCheck.open_gates(lvl, a, false)
		await wait_physics_frames(1)
	# Gone before the next layout is built in the same place.
	lvl.heist.get_parent().remove_child(lvl.heist)
	lvl.heist.free()
	await wait_physics_frames(2)


func test_every_way_in_is_walkable() -> void:
	for id in BIG_MAPS:
		for s in [0, 1, 2]:
			await _check(id, s)


func test_gates_really_block() -> void:
	# The check isn't vacuous: with its gates shut, every gated way in is blocked.
	var lvl := _build("bank", 0)
	await wait_physics_frames(2)
	for a in lvl.approaches():
		if not a.gates.is_empty():
			assert_gt(ApproachCheck.blocked_leg(lvl, a), 0, "%s: shut, its gates block it" % a.id)


func test_it_needs_floor_too() -> void:
	# A leg through open air (the stairs gone) isn't walkable.
	var lvl := _build("bank", 0)
	await wait_physics_frames(2)
	var space := lvl.get_world_3d().direct_space_state
	assert_true(ApproachCheck.leg_floored(space, Vector3(0, 0, 3), Vector3(5, 0, 3)), "the street")
	assert_false(ApproachCheck.leg_floored(space, Vector3(19.5, 0, 6), Vector3(19.5, 3.7, -2)), "no stairs there: air")
	var stairs := lvl.find_child("AlleyStairs", true, false)
	stairs.get_parent().remove_child(stairs)
	stairs.free()
	await wait_physics_frames(2)
	for a in lvl.approaches():
		if a.id == "roof":
			ApproachCheck.open_gates(lvl, a, true)
			await wait_physics_frames(1)
			assert_gt(ApproachCheck.blocked_leg(lvl, a), 0, "no stairs, no roof route")


# --- The building blocks ---------------------------------------------------------

func test_cut_rects() -> void:
	var parts := Level.cut_rects(Rect2(0, 0, 10, 10), [Rect2(4, 4, 2, 2)] as Array[Rect2])
	var area := 0.0
	for p in parts:
		area += p.get_area()
		assert_false(p.intersects(Rect2(4.01, 4.01, 1.98, 1.98)), "no part covers the hole")
	assert_almost_eq(area, 96.0, 0.001, "the rest is all there")
	assert_eq(Level.cut_rects(Rect2(0, 0, 2, 2), [Rect2(5, 5, 1, 1)] as Array[Rect2]).size(), 1, "a hole elsewhere cuts nothing")


func test_stairs_are_walkable() -> void:
	assert_lt(Level.stairs_deg(Vector3(19.5, 0, -1), Vector3(19.5, Level.ROOF_Y, -9)), Level.MAX_STAIRS_DEG)
	assert_gt(Level.stairs_deg(Vector3(0, 0, 0), Vector3(0, 4, 2)), Level.MAX_STAIRS_DEG, "a 63° ramp is too steep")


func test_a_vent_fits_a_crouched_player_only() -> void:
	assert_lt(PlayerScript.CROUCH_HEIGHT, Level.VENT_H, "crouched, you fit")
	assert_gt(PlayerScript.STAND_HEIGHT, Level.VENT_H, "standing, you don't")
	assert_gt(1.75, Level.VENT_H, "a guard's navmesh agent doesn't either")
	assert_true(PlayerScript.stays_crouched(false, false), "no headroom: you stay down")
	assert_false(PlayerScript.stays_crouched(false, true))


func test_the_roof_replaces_the_ceiling_under_it() -> void:
	var lvl := _build("bank", 0)
	for c in lvl.find_children("Ceiling", "MeshInstance3D", true, false):
		var p: Vector3 = c.global_position
		assert_false(p.z < -10.5 and p.x > -15 and p.x < 15, "no ceiling under the bank's roof (at %s)" % p)
	assert_gt(lvl.find_children("Roof*", "StaticBody3D", true, false).size(), 0)


func test_the_brief_lists_the_ways_in() -> void:
	var lvl: Level = Levels.create("bank")
	var lines := lvl.ways_in()
	lvl.free()
	assert_eq(lines.size(), 1)
	assert_string_contains(lines[0], "Roof skylight")
	assert_string_contains(lines[0], "Loading dock")
	assert_string_contains(lines[0], "Mezzanine")


func test_guards_can_follow_through_the_new_doors() -> void:
	# The navmesh reaches the closet, the cafe and (once open) the antechamber
	# from the alley: new doors are 1.7 m, wide enough for a guard's agent.
	var lvl := _build("bank", 0)
	var map: RID = lvl.get_world_3d().navigation_map
	# The navmesh syncs asynchronously, slower on CI: wait (up to 3 s) until a
	# real path across the street resolves, not just for a couple of syncs.
	var it0 := NavigationServer3D.map_get_iteration_id(map)
	for i in 180:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > it0 + 1 				and NavigationServer3D.map_get_path(map, Vector3(-5, 0, 3), Vector3(5, 0, 3), true).size() > 1:
			break
	for pair in [[Vector3(0, 0, 3), Vector3(-13.8, 0, -8.8), "the janitor's closet"],
			[Vector3(0, 0, 3), Vector3(-21, 0, -5), "the cafe"],
			[Vector3(17.5, 0, -12), Vector3(12, 0, -12), "the antechamber from the dock"]]:
		var from := NavigationServer3D.map_get_closest_point(map, pair[0])
		var path := NavigationServer3D.map_get_path(map, from, pair[1], true)
		assert_false(path.is_empty(), pair[2])
		if not path.is_empty():
			var end: Vector3 = path[path.size() - 1]
			assert_lt(Vector2(end.x - pair[1].x, end.z - pair[1].z).length(), 1.0, "a guard can walk to %s" % pair[2])
	# The drill wall is shut on the navmesh: from the cafe stockroom nobody
	# paths straight into the office.
	var into := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, Vector3(-17, 0, -20)), Vector3(-13, 0, -20), true)
	var walked := 0.0
	for i in range(1, into.size()):
		walked += into[i - 1].distance_to(into[i])
	assert_gt(walked, 10.0, "round by the street, not through the drill wall")


func test_the_phone_stays_at_the_target() -> void:
	for s in [0, 1, 2, 3, 4, 5]:
		var lvl := _build("bank", s)
		for c in lvl.neighbours:
			assert_false(c.has_phone, "seed %d: %s next door has no mobile" % [s, c.name])
		lvl.heist.get_parent().remove_child(lvl.heist)
		lvl.heist.free()


func test_the_tracker_counts_the_new_ways_in() -> void:
	const T := preload("res://scripts/gameplay/objective_tracker.gd")
	for e in ["vent_opened", "skylight_cut"]:
		assert_true(e in T.QUIET_EVENTS, e + " is quiet")
	for e in ["skylight_smashed", "wall_drilled"]:
		assert_true(e in T.LOUD_EVENTS, e + " is loud")
	assert_eq(T.TOOL_EVENTS.skylight_cut, "glass_cutter")
	assert_eq(T.TOOL_EVENTS.wall_drilled, "drill")
