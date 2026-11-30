extends GutTest
## Hillside Mansion (#259 rev. 2): five storeys from the wine cellar to the sun
## deck, linked in at least two places per pair; ways in on several storeys;
## the seeded rooms (safe room, open balcony door, party, cellar guard); the
## staff-only areas per storey; the mirrored layout's cellar.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const Y1 := MansionLevel.Y1
const Y2 := MansionLevel.Y2


func _build(layout_seed := 0) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("mansion")
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h.level


func _free(lvl: Level) -> void:
	lvl.heist.get_parent().remove_child(lvl.heist)
	lvl.heist.free()


## A seed whose option `name` (of `count`) is `want`.
func _seed_with(name: String, count: int, want: int) -> int:
	var lvl: Level = Levels.create("mansion")
	for s in range(2, 200, 2):  # even: unmirrored
		lvl.built_seed = s
		if lvl.choice(name, count) == want:
			lvl.free()
			return s
	lvl.free()
	return -1


func test_registered_on_the_job_board() -> void:
	assert_true("mansion" in Levels.ORDER)
	assert_false("mansion" in Demo.LEVELS, "not in the demo")
	var lvl := _build()
	assert_eq(lvl.display_name(), "Hillside Mansion")
	assert_gt(SabotageTasks.for_level("mansion").size(), 5)
	assert_eq(lvl.jobs().size(), 4)
	_free(lvl)


func test_five_storeys_linked_twice_each() -> void:
	var lvl := _build()
	assert_almost_eq(lvl.lowest_floor(), -Storey.HEIGHT, 0.01, "the wine cellar is storey -1")
	var links := {
		"-1/0": ["CellarStairs", "PumpStairs", "CellarVent*"],
		"0/1": ["FrontStairs", "GardenStairs", "ServiceStairs", "GarageStairs"],
		"1/2": ["GrandStairs", "BackStairs", "BalconyStairs"],
		"2/3": ["AtticStairs", "DeckStairs"],
	}
	for pair: String in links:
		var n := 0
		for stair: String in links[pair]:
			if not lvl.find_children(stair, "StaticBody3D", true, false).is_empty():
				n += 1
		assert_gte(n, 2, "storeys %s are linked in two places or more" % pair)
	for s in lvl.get_node("Nav").get_children():
		if s.name.ends_with("Stairs"):
			var mi := s.get_child(0).shape as BoxShape3D
			var deg := rad_to_deg(asin(clampf(Storey.HEIGHT / mi.size.z, -1.0, 1.0)))
			assert_lt(deg, Level.MAX_STAIRS_DEG, "%s isn't too steep" % s.name)
	# Patrols on four storeys, NPCs within the budget (rigged bodies are costly).
	var storeys := {}
	for g in lvl.guards:
		for w: Vector3 in g.waypoints:
			storeys[Storey.of(w.y)] = true
	assert_gte(storeys.size(), 3, "guards walk several storeys: %s" % [storeys.keys()])
	assert_lte(lvl.guards.size() + lvl.civilians.size() + 1, 12, "about 12 NPCs at most")
	_free(lvl)


func test_ways_in_span_the_storeys() -> void:
	var lvl: Level = Levels.create("mansion")
	var aps := lvl.approaches()
	lvl.free()
	assert_gte(aps.size(), 4)
	var visited := {}
	for a in aps:
		var mine := {}
		for item in a.path:
			mine[Storey.of(ApproachCheck.point_of(item).y)] = true
		assert_gte(mine.size(), 2, "%s climbs" % a.id)
		visited.merge(mine)
	assert_eq(visited.size(), 5, "the ways in use every storey, cellar to roof: %s" % [visited.keys()])
	var ids := aps.map(func(a: Dictionary) -> String: return a.id)
	for id in ["valet", "cellar", "garden", "front"]:
		assert_true(id in ids, id)
	var crouched := false
	for item in aps[ids.find("cellar")].path:
		crouched = crouched or ApproachCheck.is_crouch(item)
	assert_true(crouched, "the cellar vent is crawled")


func test_every_room_variant_is_used() -> void:
	var lvl: Level = Levels.create("mansion")
	var seen := {}
	for s in range(0, 40):
		lvl.built_seed = s
		seen["safe%d" % lvl.choice("safe", 2)] = true
		seen["balcony%d" % lvl.choice("balcony", 3)] = true
		seen["party%d" % lvl.choice("party", 2)] = true
		seen["cellar%d" % lvl.choice("cellar", 2)] = true
	lvl.free()
	assert_eq(seen.size(), 9, "every option comes up: %s" % [seen.keys()])


func test_ways_in_walkable_on_every_room_variant() -> void:
	# The shared approach test covers seeds 0..2; here every safe room and
	# balcony door combination is walked.
	var done := {}
	for s in range(1, 120):
		var probe: Level = Levels.create("mansion")
		probe.built_seed = s
		var key := "%d/%d/%d" % [s % 2, probe.choice("safe", 2), probe.choice("balcony", 3)]
		probe.free()
		if done.has(key):
			continue
		done[key] = true
		var lvl := _build(s)
		await wait_physics_frames(2)
		for a in lvl.approaches():
			ApproachCheck.open_gates(lvl, a, true)
			await wait_physics_frames(1)
			var leg := ApproachCheck.blocked_leg(lvl, a)
			assert_eq(leg, -1, "seed %d (mirror/safe/balcony %s): %s walkable" % [s, key, a.id])
			ApproachCheck.open_gates(lvl, a, false)
			await wait_physics_frames(1)
		_free(lvl)
		await wait_physics_frames(2)
	assert_eq(done.size(), 12, "two safe rooms × three balcony doors, plain and mirrored")


func test_gates_and_shut_doors_block() -> void:
	var lvl := _build()
	await wait_physics_frames(2)
	for a in lvl.approaches():
		assert_gt(ApproachCheck.blocked_leg(lvl, a), 0, "%s: shut, its gates block it" % a.id)
	_free(lvl)
	await wait_physics_frames(2)
	# Seed 0 leaves the master bedroom's balcony door open; on a layout that
	# left another one open, seed 0's garden way is shut even with its gates open.
	var garden0: Dictionary = {}
	var plain: Level = Levels.create("mansion")
	for a in plain.approaches():
		if a.id == "garden":
			garden0 = a
	plain.free()
	var s := _seed_with("balcony", 3, 1)
	var other := _build(s)
	await wait_physics_frames(2)
	# The safe room may be elsewhere too: open everything the way could need.
	ApproachCheck.open_gates(other, {"gates": ["vault", "office_door"]}, true)
	await wait_physics_frames(1)
	assert_gt(ApproachCheck.blocked_leg(other, garden0), 0, "seed %d: the master bedroom's balcony door is shut" % s)
	_free(other)


func test_safe_room_moves_with_the_seed() -> void:
	var north := _build(_seed_with("safe", 2, 0))
	assert_almost_eq(north.obstacles.vault.position.z, -48.0, 0.01, "north: at the top of the grand stair")
	assert_true(north.find_child("PrizeBag", true, false).position.z < -50.0)
	_free(north)
	var south := _build(_seed_with("safe", 2, 1))
	assert_almost_eq(south.obstacles.vault.position.z, -34.0, 0.01, "south: off the mezzanine's south strip")
	assert_true(south.find_child("PrizeBag", true, false).position.z > -34.0)
	_free(south)


func test_staff_areas_per_storey() -> void:
	var lvl := _build()
	var public := {"the drive": Vector3(0, 0, -10), "the pool house": Vector3(-32, 0, -28),
		"the foyer": Vector3(-2, Y1, -30), "the ballroom": Vector3(3, Y1, -40), "the garden": Vector3(28, Y1, -44),
		"the gallery": Vector3(2, Y1, -50)}
	var staff := {"the garage": Vector3(-16, 0, -28), "the pump room": Vector3(-35, -Storey.HEIGHT, -30),
		"the wine cellar": Vector3(-14, -Storey.HEIGHT, -33), "the kitchen": Vector3(-16, Y1, -30),
		"the security room": Vector3(9, Y1, -30), "the master bedroom": Vector3(8, Y2, -30),
		"the balcony": Vector3(16, Y2, -40), "the sun deck": Vector3(-5, MansionLevel.Y3, -40)}
	for k: String in public:
		assert_false(lvl.is_restricted(public[k]), k + " is public")
	for k: String in staff:
		assert_true(lvl.is_restricted(staff[k]), k + " is staff only")
	# The kitchen sits over the garage: the garage's box doesn't reach it, and
	# the cellar's doesn't reach the garage (it's restricted for itself).
	assert_true(lvl.is_restricted(Vector3(-16, 0, -28)))
	assert_false(lvl.is_restricted(Vector3(-32, 0, -28)), "the pool house over the pump room")
	_free(lvl)


func test_valet_carries_a_keycard_and_the_collector_holds_the_key() -> void:
	var lvl := _build()
	var valet = lvl.find_child("Valet", true, false)
	assert_true(valet.staff, "staff: the cloner copies his card")
	assert_true(lvl.obstacles.garage_door is KeycardDoor)
	assert_eq(lvl.keyholder, lvl.get("collector"))
	assert_eq(lvl.keyholder.opens, null, "he opens the safe room (heist.gd's vault)")
	assert_almost_eq(lvl.keyholder.position.y, Y2, 0.01, "upstairs, on the mezzanine")
	_free(lvl)


func test_hostage_label_on_the_ballroom_floor() -> void:
	var lvl := _build()
	var label: Label3D = lvl.get_node("HostageLabel")
	assert_almost_eq(label.position.y, Y1 + 0.05, 0.01)
	_free(lvl)


func test_mirrored_cellar_has_its_hole_in_the_ground() -> void:
	# The ground's hole follows the mirror, or the mirrored garage floor would be
	# doubled by the street's ground and the cellar stairs capped.
	var lvl := _build(1)
	await wait_physics_frames(2)
	var space := lvl.get_world_3d().direct_space_state
	var down := PhysicsRayQueryParameters3D.create(Vector3(21, 1.0, -30), Vector3(21, -3.0, -30), 1)
	var hit := space.intersect_ray(down)
	assert_false(hit.is_empty())
	assert_lt(hit.position.y, -0.5, "the mirrored cellar stairs open downwards (hit at %s)" % [hit.get("position")])
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(16, 1.0, -29), Vector3(16, -1.0, -29), 1))
	assert_almost_eq(floor_hit.position.y, 0.0, 0.01, "the mirrored garage floor")
	_free(lvl)
