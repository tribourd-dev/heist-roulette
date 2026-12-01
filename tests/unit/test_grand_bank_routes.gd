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


## The doors in the street front that anyone may use (spec: public).
const PUBLIC_DOORS: Array[Vector2] = [Vector2(0, 0), Vector2(-6.5, 0), Vector2(6.5, 0), Vector2(-20.1, -0.72), Vector2(-14, 0), Vector2(20, 0)]


func test_every_door_to_the_outside_is_public_or_gated() -> void:
	# A door in the outer walls (street side, lanes, terraces) with no gate would
	# be a 13th way in that skips every gate: the QA review of stage 1 found three.
	var lvl := _build(0)
	var gates: Array[Vector3] = []
	for o in lvl.obstacles.values():
		gates.append(lvl._m((o as Node3D).global_position))
	var bad := PackedStringArray()
	for d: Array in GrandBankRooms.DOORS:
		var k := int(d[0])
		var opts := GrandBankRooms.door_options(d)
		if opts.get("link", false) or opts.has("sill") or opts.get("low_rail", false) or opts.get("plank", false):
			continue  # a ladder's or a stair's top; a window you can only drop out of; a drop into a court; the plank
		var n := Vector2(0, 0.6) if d[4] == "x" else Vector2(0.6, 0)
		var outside := false
		for s in [-1.0, 1.0]:
			var code := GrandBankRooms.room_at(k, float(d[1]) + n.x * s, float(d[2]) + n.y * s)
			if code == "OUT" or code == "TER" or (k == 3 and code in ["RF", "PLN", "HEL", "SGN"]):
				outside = true
		var at := Vector2(d[1], d[2])
		if not outside or (k == 0 and at in PUBLIC_DOORS) or (k == 3 and at == Vector2(-2, -36)):  # the machine room: its gate is the hatch in its floor
			continue
		var gated := gates.any(func(g: Vector3) -> bool: return Vector2(g.x, g.z).distance_to(at) < 0.6 and absf(g.y - Storey.y(k) - 1.2) < 1.3)
		if not gated:
			bad.append(str(d))
	assert_eq(bad.size(), 0, "outside doors with no gate: %s" % ", ".join(bad))
	await _free(lvl)


func test_climbs_are_on_real_ladders() -> void:
	# A "climb" leg must be up or down a climb volume, on both mirror images.
	for s in [0, 1]:
		var lvl := _build(s)
		for a in lvl.approaches():
			for i in range(1, a.path.size()):
				var p0 := ApproachCheck.point_of(a.path[i - 1])
				var p1 := ApproachCheck.point_of(a.path[i])
				if ApproachCheck.is_climb(a.path[i]) and absf(p1.y - p0.y) > 1.0:
					assert_not_null(Ladder.at(lvl._m(p0)), "seed %d %s: a ladder at the climb's start %s" % [s, a.id, p0])
					assert_not_null(Ladder.at(lvl._m(p1)), "seed %d %s: a ladder at the climb's end %s" % [s, a.id, p1])
		await _free(lvl)


func test_gates_and_shortcuts_are_built() -> void:
	var lvl := _build(1)
	for id in ["escape_door", "president_door", "booth_door", "lift_door_0", "lift_door_1", "lift_door_2", "lmr_hatch",
			"lantern_brd", "lantern_lng", "mail_back_door", "pigeon_window", "clink_window", "control_balcony_door",
			"terrace_door_front_w", "terrace_door_front_e", "terrace_door_gal_w", "terrace_door_gal_e", "laundry_vent", "cart_hatch", "skylight_ctl", "skylight_ren"]:
		assert_true(lvl.obstacles.has(id), "%s is built" % id)
	for id in ["escape_window", "terrace_door_board", "terrace_door_dining", "terrace_door_vp"]:
		assert_true(lvl.obstacles[id] is GlassDoor, "%s is glass in a wall: heard on its own floor" % id)
	var door: PushBarDoor = lvl.obstacles.escape_door
	assert_eq(door.inside, Vector3(1, 0, 0), "mirrored, the control room is on the other side")
	assert_eq(lvl.get_children().filter(func(c: Node) -> bool: return c is Ladder).size(), GrandBankRooms.LADDERS.size(), "every climb volume")
	await _free(lvl)


# --- Ladders and push-bar doors ---------------------------------------------------------

func test_ladder_rules() -> void:
	assert_true(Ladder.climbing(false, Vector2.ZERO, 0.0), "in the air on a ladder you hang on")
	assert_false(Ladder.climbing(true, Vector2(0, 1), 1.0), "at its foot, backing away walks")
	assert_true(Ladder.climbing(true, Vector2(0, -1), 1.0), "at its foot, forward climbs, facing the rungs")
	assert_false(Ladder.climbing(true, Vector2(0, -1), 0.0), "walking past it (side on) doesn't lift you")
	assert_false(Ladder.climbing(true, Vector2(0, -1), -1.0), "nor does walking away from it")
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
