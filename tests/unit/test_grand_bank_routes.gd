extends GutTest
## The Grand Bank's ways in and circulation (stage 1, #351): the 12 ways in are
## varied and each one's path is walkable by a player capsule once its gates
## are open (ApproachCheck), on layout seeds 0, 1 (mirrored) and 2; shut, every
## gated way in is blocked; the ladders and push-bar doors behave.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func _build(layout_seed: int) -> GrandBankLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("grand_bank")
	return h.level as GrandBankLevel


func _free(lvl: Level) -> void:
	lvl.heist.get_parent().remove_child(lvl.heist)
	lvl.heist.free()
	await wait_physics_frames(2)


func test_twelve_varied_ways_in() -> void:
	var aps := GBWaysIn.approaches()
	assert_eq(aps.size(), 12)
	var ids := {}
	var kinds := {}
	var gates := {}
	var storeys := {}
	for a in aps:
		ids[a.id] = true
		kinds[a.kind] = kinds.get(a.kind, 0) + 1
		storeys[a.enters] = true
		assert_eq(ApproachCheck.point_of(a.path[-1]), GrandBankRooms.VAULT_POINT, "%s ends in the vault" % a.id)
		assert_eq(ApproachCheck.point_of(a.path[0]), GBWaysIn.VAN, "%s starts at the van" % a.id)
		for g: String in a.gates:
			assert_false(gates.has(g), "%s's gate %s is its own" % [a.id, g])
			gates[g] = true
	assert_eq(ids.size(), 12, "distinct ids")
	assert_eq(kinds, {"social": 3, "quiet": 8, "loud": 1}, "spec: three social, eight quiet, one loud")
	assert_gte(storeys.size(), 5, "ways in on five storeys or more")


func _check(layout_seed: int) -> void:
	var lvl := _build(layout_seed)
	await wait_physics_frames(2)
	for a in lvl.approaches():
		var missing := ApproachCheck.open_gates(lvl, a, true)
		assert_eq(missing, [] as Array[String], "seed %d %s: its gates exist" % [layout_seed, a.id])
		await wait_physics_frames(1)
		var leg := ApproachCheck.blocked_leg(lvl, a)
		var at := "" if leg < 0 else " (blocked from %s to %s)" % [ApproachCheck.point_of(a.path[leg - 1]), ApproachCheck.point_of(a.path[leg])]
		assert_eq(leg, -1, "seed %d: %s is walkable%s" % [layout_seed, a.id, at])
		ApproachCheck.open_gates(lvl, a, false)
		await wait_physics_frames(1)
	await _free(lvl)


func test_every_way_in_is_walkable() -> void:
	for s in [0, 1, 2]:
		await _check(s)


func test_shut_gates_block_their_way_in() -> void:
	var lvl := _build(0)
	await wait_physics_frames(2)
	for a in lvl.approaches():
		if a.gates.is_empty():
			continue
		# Each gate alone, shut with the others open, blocks the path.
		for g: String in a.gates:
			ApproachCheck.open_gates(lvl, a, true)
			ApproachCheck.open_gates(lvl, {"gates": [g]}, false)
			await wait_physics_frames(1)
			assert_gt(ApproachCheck.blocked_leg(lvl, a), 0, "%s: shut, %s blocks it" % [a.id, g])
		ApproachCheck.open_gates(lvl, a, false)
	await _free(lvl)


func test_gates_and_shortcuts_are_built() -> void:
	var lvl := _build(1)
	for id in ["escape_door", "president_door", "booth_door", "lift_door_0", "lift_door_1", "lift_door_2", "lmr_hatch",
			"dome_hatch", "laundry_vent", "cart_hatch", "skylight_ctl", "skylight_ren"]:
		assert_true(lvl.obstacles.has(id), "%s is built" % id)
	var door: PushBarDoor = lvl.obstacles.escape_door
	assert_eq(door.inside, Vector3(1, 0, 0), "mirrored, the control room is on the other side")
	assert_eq(lvl.get_children().filter(func(c: Node) -> bool: return c is Ladder).size(), GrandBankRooms.LADDERS.size(), "every climb volume")
	await _free(lvl)


# --- Ladders and push-bar doors ---------------------------------------------------------

func test_ladder_rules() -> void:
	assert_true(Ladder.climbing(false, Vector2.ZERO), "in the air on a ladder you hang on")
	assert_false(Ladder.climbing(true, Vector2(0, 1)), "at its foot, backing away walks")
	assert_true(Ladder.climbing(true, Vector2(0, -1)), "at its foot, forward climbs")
	assert_eq(Ladder.climb_speed(Vector2(0, -1)), Ladder.CLIMB_SPEED, "forward is up")
	assert_eq(Ladder.climb_speed(Vector2(0, 1)), -Ladder.CLIMB_SPEED, "back is down")
	assert_eq(Ladder.climb_speed(Vector2.ZERO), 0.0, "no input: you stay put")
	assert_eq(Ladder.horizontal_scale(Vector2(0, 1)), 0.0, "going down doesn't drift you off it")


func test_ladder_volume_lookup() -> void:
	var l := Ladder.new()
	l.box = AABB(Vector3(0, 0, 0), Vector3(1, 4, 1))
	add_child_autofree(l)
	assert_eq(Ladder.at(Vector3(0.5, 1.0, 0.5)), l)
	assert_eq(Ladder.at(Vector3(0.5, -0.1, 0.5)), l, "feet on the floor at its foot")
	assert_null(Ladder.at(Vector3(2, 1, 0.5)))
	assert_null(Ladder.at(Vector3(0.5, 4.5, 0.5)), "above its top: you've climbed out")


func test_push_bar_opens_from_its_inside_only() -> void:
	var door := Vector3(10, 0, 0)
	var inside := Vector3(-1, 0, 0)
	assert_true(PushBarDoor.from_inside(door, inside, Vector3(9, 0, 0)))
	assert_false(PushBarDoor.from_inside(door, inside, Vector3(11, 0, 0)))
