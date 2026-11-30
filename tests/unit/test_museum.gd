extends GutTest
## City Museum, night gala (#259, big maps §6): five levels (basement to roof),
## four ways in on four storeys, the seeded painting gallery and locked
## stairwell, the lasers on L2 only, the badge and the registrar.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func _build(layout_seed: int) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("museum")
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h.level


func _drop(lvl: Level) -> void:
	lvl.heist.get_parent().remove_child(lvl.heist)
	lvl.heist.free()


## A seed whose layout has these picks, or -1.
func _seed_for(painting: int, stairwell: int) -> int:
	for s in range(0, 80):
		var lvl: MuseumLevel = Levels.create("museum")
		lvl.built_seed = s
		var ok := lvl.painting() == painting and lvl.locked_stairwell() == stairwell
		lvl.free()
		if ok:
			return s
	return -1


func test_registered_on_the_job_board() -> void:
	assert_true(Levels.has("museum"))
	assert_eq(Levels.ORDER[4], "museum")
	assert_false("museum" in Demo.LEVELS, "not in the demo")


func test_five_levels_basement_to_roof() -> void:
	var lvl := _build(0)
	assert_almost_eq(lvl.lowest_floor(), Storey.y(-1), 0.01, "a basement")
	var tops := {}
	for r in lvl.roofs:
		tops[Storey.of(r.position.y)] = true
	for k in [-1, 1, 2, 3]:
		assert_true(tops.has(k), "a slab on storey %d" % k)
	var guard_floors := {}
	for g in lvl.guards:
		guard_floors[Storey.of(g.position.y)] = true
	assert_gte(guard_floors.size(), 3, "patrols on several storeys")
	_drop(lvl)


func test_four_ways_in_on_several_storeys() -> void:
	var lvl: Level = Levels.create("museum")
	var aps := lvl.approaches()
	lvl.free()
	assert_gte(aps.size(), 4)
	var storeys := {}
	for a in aps:
		for item in a.path:
			storeys[Storey.of(ApproachCheck.point_of(item).y)] = true
	for k in [-1, 0, 1, 2, 3]:
		assert_true(storeys.has(k), "a way in crosses storey %d" % k)


func test_npcs_within_the_budget() -> void:
	var lvl := _build(0)
	var n: int = lvl.guards.size() + lvl.civilians.size() + (1 if lvl.keyholder != null else 0)
	assert_lte(n, 12, "about 12 rigged bodies on Normal")
	_drop(lvl)


func test_every_variant_combination_is_walkable() -> void:
	# The painting's gallery and the locked stairwell reroute the ways in: prove
	# all four on a layout of each combination.
	for painting in 3:
		for stairwell in 2:
			var s := _seed_for(painting, stairwell)
			assert_gt(s, -1, "some seed picks painting %d, stairwell %d" % [painting, stairwell])
			if s < 0:
				continue
			var lvl := _build(s)
			await wait_physics_frames(2)
			for a in lvl.approaches():
				assert_eq(ApproachCheck.open_gates(lvl, a, true), [] as Array[String], "seed %d %s gates" % [s, a.id])
				await wait_physics_frames(1)
				var leg := ApproachCheck.blocked_leg(lvl, a)
				var at := "" if leg < 0 else " (%s -> %s)" % [ApproachCheck.point_of(a.path[leg - 1]), ApproachCheck.point_of(a.path[leg])]
				assert_eq(leg, -1, "seed %d (painting %d, stairwell %d): %s walkable%s" % [s, painting, stairwell, a.id, at])
				ApproachCheck.open_gates(lvl, a, false)
				await wait_physics_frames(1)
			_drop(lvl)
			await wait_physics_frames(2)


func test_gates_really_block() -> void:
	var lvl := _build(0)
	await wait_physics_frames(2)
	for a in lvl.approaches():
		assert_false(a.gates.is_empty(), "%s has a gate" % a.id)
		assert_gt(ApproachCheck.blocked_leg(lvl, a), 0, "%s: shut, its gates block it" % a.id)
	_drop(lvl)


func test_the_locked_stairwell_costs_the_way_through_it() -> void:
	for stairwell in 2:
		var lvl: MuseumLevel = Levels.create("museum")
		lvl.built_seed = _seed_for(0, stairwell)
		var gates := {}
		for a in lvl.approaches():
			gates[a.id] = a.gates
		lvl.free()
		assert_eq("office_door" in gates.fire_door, stairwell == 0, "loud goes up the west stairwell")
		assert_eq("office_door" in gates.bay, stairwell == 1, "the bay comes up the east one")
		assert_false("office_door" in gates.skylight, "the roof takes the open stairwell down")


func test_lasers_guard_the_sculpture_hall_only() -> void:
	var lvl := _build(0)
	var grid: Node = lvl.find_child("SculptureLasers", true, false)
	assert_not_null(grid)
	var at := Vector3(-19, Storey.y(2) + 0.5, -32)
	assert_true(Storey.in_area(grid.area, at), "the painting case on L2 is inside")
	assert_false(Storey.in_area(grid.area, Vector3(-19, Storey.y(1) + 0.5, -32)), "the gallery below isn't")
	assert_false(Storey.in_area(grid.area, Vector3(-19, Storey.y(2) + 0.5, -12)), "the skylight's drop isn't")
	_drop(lvl)


func test_the_painting_is_the_marked_case() -> void:
	for painting in 3:
		var s := _seed_for(painting, 0)
		var lvl := _build(s)
		var job: Job = lvl.heist.get_job()
		job.setup_index(lvl, 0)
		assert_eq(job.current.id, "painting")
		var case: Node = lvl.obstacles[job.current.case]
		assert_true(case.marked, "seed %d" % s)
		assert_eq(case.get_node("StarTag").text, "THE PAINTING")
		assert_eq(Storey.of(case.global_position.y - 0.7), [1, 1, 2][painting], "painting %d's storey" % painting)
		_drop(lvl)


func test_the_badge_and_the_registrar() -> void:
	var lvl := _build(0)
	var curator: Node = lvl.find_child("Curator", true, false)
	assert_true(curator.staff, "the curator's badge can be cloned")
	assert_true(lvl.obstacles.staff_door is KeycardDoor)
	assert_eq(lvl.keyholder.opens, lvl.obstacles.strongroom, "the registrar opens the strongroom")
	assert_lt(lvl.keyholder.global_position.y, -1.0, "down in the basement")
	_drop(lvl)


func test_casing_public_and_staff_areas() -> void:
	var lvl := _build(0)
	assert_false(lvl.is_restricted(Vector3(0, 0, -12)), "the lobby")
	assert_false(lvl.is_restricted(Vector3(0, 0, -26)), "the atrium")
	assert_false(lvl.is_restricted(Vector3(0, Storey.y(1), -12)), "the L1 balcony")
	assert_true(lvl.is_restricted(Vector3(0, Storey.y(1), -40)), "the corridor past the staff door")
	assert_true(lvl.is_restricted(Vector3(-19, Storey.y(1), -24)), "the closed galleries")
	assert_true(lvl.is_restricted(Vector3(0, Storey.y(2), -12)), "the L2 balcony")
	assert_true(lvl.is_restricted(Vector3(0, Storey.y(-1), -40)), "the basement")
	assert_true(lvl.is_restricted(Vector3(0, Storey.y(3), -40)), "the roof")
	_drop(lvl)


func test_mirrored_holes_follow_the_ramp() -> void:
	# The ground's holes mirror with the target: the loading ramp's pit moves
	# west on an odd seed, and the street there is solid ground again.
	for s in [0, 1]:
		var lvl := _build(s)
		var side := -1.0 if lvl.mirrored else 1.0
		var hole_at := Vector3(32 * side, 0, -17)
		var solid_at := Vector3(-32 * side, 0, -17)
		var hole := false
		var solid := false
		for g in lvl.find_children("Ground*", "StaticBody3D", true, false):
			var size: Vector3 = (g.get_child(0).shape as BoxShape3D).size
			hole = hole or (absf(hole_at.x - g.position.x) < size.x / 2.0 and absf(hole_at.z - g.position.z) < size.z / 2.0)
			solid = solid or (absf(solid_at.x - g.position.x) < size.x / 2.0 and absf(solid_at.z - g.position.z) < size.z / 2.0)
		assert_false(hole, "seed %d: the pit is open" % s)
		assert_true(solid, "seed %d: the other side is ground" % s)
		_drop(lvl)


## Walks from the street to the back of the building that skip every way in's
## own route (review finding: open ground-floor stairwell doorways). Each is
## [name, gates that open it, path].
func _bypasses() -> Array:
	var street := Vector3(0, 0, 3)
	var atrium := [street, Vector3(0, 0, -4), Vector3(0, 0, -20)]
	return [
		["west stairwell from the antiquities", ["stair_door_w"],
			atrium + [Vector3(-3, 0, -28), Vector3(-8.5, 0, -28), Vector3(-9, 0, -26), Vector3(-11, 0, -26), Vector3(-19, 0, -26), Vector3(-19, 0, -34), Vector3(-23, 0, -34.5), Vector3(-23, 0, -37.5)]],
		["east stairwell from the kitchen", ["stair_door_e"],
			atrium + [Vector3(9, 0, -26), Vector3(11, 0, -26), Vector3(23, 0, -34.5), Vector3(23, 0, -37.5)]],
		["the corridor from the balcony", ["staff_door"],
			[street, Vector3(0, 0, -4), Vector3(0, 0, -14), Vector3(-3, 0, -28), Vector3(-6.5, 0, -27), Vector3(-6.5, 0, -26),
				Vector3(-6.5, 3.7, -20), Vector3(-6.5, 3.7, -18), Vector3(-8.75, 3.7, -18), Vector3(-8.75, 3.7, -34),
				Vector3(0, 3.7, -34), Vector3(0, 3.7, -38)]],
	]


func test_no_way_past_the_public_floor_without_a_gate() -> void:
	for s in [0, 2, 5]:
		var lvl := _build(s)
		await wait_physics_frames(2)
		for b in _bypasses():
			var walk := {"id": b[0], "gates": b[1], "path": b[2]}
			assert_gt(ApproachCheck.blocked_leg(lvl, walk), 0, "seed %d: %s is shut" % [s, b[0]])
			ApproachCheck.open_gates(lvl, walk, true)
			await wait_physics_frames(1)
			assert_eq(ApproachCheck.blocked_leg(lvl, walk), -1, "seed %d: %s opens with %s" % [s, b[0], b[1]])
			ApproachCheck.open_gates(lvl, walk, false)
			await wait_physics_frames(1)
		_drop(lvl)
		await wait_physics_frames(2)


func test_police_breaches_shut_until_the_assault() -> void:
	var lvl := _build(0)
	var blockers := lvl.find_children("Breach*", "StaticBody3D", true, false)
	assert_eq(blockers.size(), 2, "the cloakroom side door and the bay door")
	for b: StaticBody3D in blockers:
		assert_eq(b.collision_layer, 1)
	_drop(lvl)
