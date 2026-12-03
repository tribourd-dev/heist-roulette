extends GutTest
## Marina Yacht Club (#259, big maps §8): four levels (the water's level to the
## roofs), four ways in, the seeded mooring, gangway and safe cabin, the yacht's
## decks, the owner, and nothing onto the private quay without a gate.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const PlayerScript := preload("res://scripts/gameplay/player.gd")


func _build(layout_seed: int) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("marina")
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h.level


func _drop(lvl: Level) -> void:
	lvl.heist.get_parent().remove_child(lvl.heist)
	lvl.heist.free()


## An even seed whose layout has these picks, or -1.
func _seed_for(moored: int, gangway: int, safe: int) -> int:
	for s in range(0, 400, 2):
		var lvl: MarinaLevel = Levels.create("marina")
		lvl.built_seed = s
		var ok := lvl.moored() == moored and lvl.gangway() == gangway and lvl.safe_cabin() == safe
		lvl.free()
		if ok:
			return s
	return -1


func test_registered_on_the_job_board() -> void:
	assert_true(Levels.has("marina"))
	assert_eq(Levels.ORDER[8], "marina")
	assert_false("marina" in Demo.LEVELS, "not in the demo")


func test_four_levels_water_to_roof() -> void:
	var lvl := _build(0)
	assert_almost_eq(lvl.lowest_floor(), MarinaLevel.WADE, 0.01, "the harbour floor, under the piers")
	assert_eq(Storey.of(MarinaLevel.WADE), -1, "wading counts as the piers' storey")
	assert_true(Storey.same(Vector3(0, MarinaLevel.WADE, 0), Vector3(0, Storey.y(-1), 0)), "guards on the piers see waders")
	var tops := {}
	for r in lvl.roofs:
		tops[Storey.of(r.position.y)] = true
	for k in [-1, 0, 1, 2]:
		assert_true(tops.has(k), "a slab on storey %d" % k)
	var guard_floors := {}
	for g in lvl.guards:
		guard_floors[Storey.of(g.position.y)] = true
	assert_gte(guard_floors.size(), 2, "patrols on several storeys")
	_drop(lvl)


func test_the_yacht_has_three_decks() -> void:
	var lvl := _build(0)
	for n in ["YachtLower0", "YachtMain0", "SunDeck0", "CrewStair", "Companionway", "BridgeStair", "SunDeckStair"]:
		assert_not_null(lvl.find_child(n, true, false), n)
	var keys := lvl.find_child("GuardDeck", true, false)
	assert_not_null(keys, "the deck guard (the frisk job)")
	_drop(lvl)


func test_four_ways_in_on_several_storeys() -> void:
	var lvl: Level = Levels.create("marina")
	var aps := lvl.approaches()
	lvl.free()
	assert_gte(aps.size(), 4)
	var kinds := {}
	var storeys := {}
	for a in aps:
		kinds[a.kind] = true
		for item in a.path:
			storeys[Storey.of(ApproachCheck.point_of(item).y)] = true
	for k in ["quiet", "social", "loud"]:
		assert_true(kinds.has(k), k)
	for k in [-1, 0, 1, 2]:
		assert_true(storeys.has(k), "a way in crosses storey %d" % k)


func test_npcs_within_the_budget() -> void:
	var lvl := _build(0)
	var n: int = lvl.guards.size() + lvl.civilians.size() + (1 if lvl.keyholder != null else 0)
	assert_lte(n, 12, "about 12 rigged bodies on Normal")
	_drop(lvl)


func test_every_variant_combination_is_walkable() -> void:
	# The mooring and the gangway reroute the boarding, the safe's cabin the end:
	# prove all four ways in on a layout of every mooring and gangway pair (each
	# safe cabin turns up among them), and one of them mirrored.
	var combos := [[0, 0, 0, false], [0, 1, 1, false], [1, 0, 2, false], [1, 1, 0, false], [1, 1, 0, true]]
	for c in combos:
		var s := _seed_for(c[0], c[1], c[2])
		assert_gt(s, -1, "some seed picks moored %d, gangway %d, safe %d" % [c[0], c[1], c[2]])
		if s < 0:
			continue
		var layout_seed: int = s + (1 if c[3] else 0)
		var lvl := _build(layout_seed)
		await wait_physics_frames(2)
		for a in lvl.approaches():
			assert_eq(ApproachCheck.open_gates(lvl, a, true), [] as Array[String], "seed %d %s gates" % [layout_seed, a.id])
			await wait_physics_frames(1)
			var leg := ApproachCheck.blocked_leg(lvl, a)
			var at := "" if leg < 0 else " (%s -> %s)" % [ApproachCheck.point_of(a.path[leg - 1]), ApproachCheck.point_of(a.path[leg])]
			assert_eq(leg, -1, "seed %d (moored %d, gangway %d, safe %d): %s walkable%s" % [layout_seed, c[0], c[1], c[2], a.id, at])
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


## Walks from the street onto the private quay that skip every way in's own
## route: each is [name, gates that open it, path].
func _bypasses() -> Array:
	var street := Vector3(0, 0, 3)
	return [
		["the lounge to the members' wing", ["members_door"],
			[street, Vector3(-26, 0, 0), Vector3(-26, 0, -6), Vector3(-26, 0, -13), Vector3(-26, 0, -16), Vector3(-20, 0, -24)]],
		["the alley to the quay", [],
			[street, Vector3(43, 0, 2), Vector3(43, 0, -6), Vector3(41.3, 0, -7.6), Vector3(41.3, 0, -26), Vector3(41.3, 0, -31)]],
		["the slip lane at street level", [],
			[street, Vector3(-41, 0, 2), Vector3(-41, 0, -6)]],
		["the yard gate", ["marina_gate"], [street, Vector3(0, 0, -2.5), Vector3(0, 0, -6)]],
		["the boathouse from the street", [], [street, Vector3(29, 0, 0), Vector3(29, 0, -6)]],
	]


func test_no_way_onto_the_quay_without_a_gate() -> void:
	for s in [0, 1]:
		var lvl := _build(s)
		await wait_physics_frames(2)
		for b in _bypasses():
			var walk := {"id": b[0], "gates": b[1], "path": b[2]}
			assert_gt(ApproachCheck.blocked_leg(lvl, walk), 0, "seed %d: %s is shut" % [s, b[0]])
			if b[1].is_empty():
				continue
			ApproachCheck.open_gates(lvl, walk, true)
			await wait_physics_frames(1)
			assert_eq(ApproachCheck.blocked_leg(lvl, walk), -1, "seed %d: %s opens with %s" % [s, b[0], b[1]])
			ApproachCheck.open_gates(lvl, walk, false)
			await wait_physics_frames(1)
		_drop(lvl)
		await wait_physics_frames(2)


func test_the_water_is_railed_off() -> void:
	# Nobody walks (or carries a bag) off the boardwalk, the piers or the decks
	# into the harbour: a straight walk off each edge hits a rail.
	var lvl := _build(0)
	await wait_physics_frames(2)
	var space := lvl.get_world_3d().direct_space_state
	var xc: float = lvl.yacht_x()
	for leg in [
			[Vector3(-30, 0, -33), Vector3(-30, 0, -38), "the boardwalk's edge"],
			[Vector3(-25, -3.7, -33), Vector3(-25, -3.7, -38), "the catwalk's edge"],
			[Vector3(13.5, -3.7, -60), Vector3(18, -3.7, -60), "the east pier's outer edge"],
			[Vector3(13.5, -3.7, -60), Vector3(9, -3.7, -60), "the east pier's inner edge"],
			[Vector3(0, -3.7, -75.5), Vector3(0, -3.7, -80), "the cross pontoon"],
			[Vector3(xc + 4, 0, -64), Vector3(xc + 7, 0, -64), "the yacht's side deck"],
			[Vector3(xc, 0, -66), Vector3(xc, 0, -72), "the yacht's bow"],
			[Vector3(xc - 2, 3.7, -48), Vector3(xc - 6, 3.7, -48), "the sun deck"],
			[Vector3(xc + 3.5, 0, -39), Vector3(xc + 3.5, 0, -34), "the yacht's stern"]]:
		assert_false(ApproachCheck.leg_clear(space, lvl._m(leg[0]), lvl._m(leg[1]), false), leg[2])
	_drop(lvl)


## A player-sized capsule (scenes/player.tscn, player.gd's gravity, jump and
## speeds) set down at floor point `from` (unmirrored), running along `dir` at
## `speed` and jumping once if `jump`: where it ends up after 3 s (unmirrored).
## Stepped synchronously at 60 Hz (move_and_slide queries the space directly).
func _run_and_jump(lvl: Level, from: Vector3, dir: Vector3, speed: float, jump: bool,
		height: float = PlayerScript.STAND_HEIGHT) -> Vector3:
	var body := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = height
	shape.shape = cap
	shape.position = Vector3(0, height / 2.0, 0)
	body.add_child(shape)
	lvl.add_child(body)
	body.global_position = lvl._m(from) + Vector3(0, 0.02, 0)
	var d := lvl._m(dir)
	var jumped := false
	for i in 180:
		if i > 9:
			body.velocity.x = d.x * speed
			body.velocity.z = d.z * speed
		if i > 12 and jump and not jumped and body.is_on_floor():
			body.velocity.y = PlayerScript.JUMP_VELOCITY
			jumped = true
		elif body.is_on_floor():
			body.velocity.y = 0.0
		else:
			body.velocity.y -= PlayerScript.GRAVITY / 60.0
		body.move_and_slide()
	var at := lvl._m(body.global_position)
	body.queue_free()
	return at


func test_no_jump_skips_the_skylight_or_leaves_the_map() -> void:
	# Review finding: a 1.0 m rail doesn't stop a running jump. Where the public
	# roof route borders the private quay and yard, the barriers are 1.25 m; and a
	# jump into the harbour lands on its walled floor, never off the map (a fall
	# reset would put a bag-carrier beside the van).
	for s in [0, 1]:
		var lvl := _build(s)
		await wait_physics_frames(2)
		var sprint := PlayerScript.SPRINT_SPEED
		for c in [[Vector3(43, 7.4, -25.5), Vector3(0, 0, -1), "the kayak landing, north"],
				[Vector3(44.5, 7.4, -25.5), Vector3(1, 0, -1).normalized(), "the kayak landing, north-east"],
				[Vector3(30, 7.4, -26.5), Vector3(0, 0, -1), "the boathouse roof, north"],
				[Vector3(19.5, 7.4, -15), Vector3(-1, 0, 0), "the boathouse roof, west"]]:
			for speed in [PlayerScript.WALK_SPEED, sprint]:
				var at := _run_and_jump(lvl, c[0], c[1], speed, true)
				var where := "seed %d: %s at %.1f m/s (ends at %s)" % [s, c[2], speed, at]
				assert_gt(at.z, -28.0, where + ": not on the quay")
				assert_gt(at.x, 17.9, where + ": not in the yard")
				assert_gt(at.y, 0.0, where + ": still up top")
		var xc: float = lvl.yacht_x()
		for c in [[Vector3(-30, 0, -34.5), Vector3(0, 0, -1), "over the boardwalk rail"],
				[Vector3(15.3, -3.7, -50), Vector3(1, 0, 0), "over a pier rail"],
				[Vector3(xc - 1.0, 4.5, -48.5), Vector3(-1, 0, 0), "off the jacuzzi, over the sun deck rail"],
				[Vector3(xc + 2.3, 3.1, -45), Vector3(1, 0, 0), "off the sun deck stair's side"]]:
			var at := _run_and_jump(lvl, c[0], c[1], sprint, true)
			assert_gt(at.y, MarinaLevel.WADE - 0.3, "seed %d: %s: on a floor, not off the map (%s)" % [s, c[2], at])
		# Crouched in the water, crawling south under the catwalk and the slip (review finding).
		for x in [0.0, 20.0, -43.0]:
			var at := _run_and_jump(lvl, Vector3(x, MarinaLevel.WADE, -34), Vector3(0, 0, 1), 2.2, false, PlayerScript.CROUCH_HEIGHT)
			assert_gt(at.y, MarinaLevel.WADE - 0.3, "seed %d: crouched under the catwalk at x %.0f: still in the harbour (%s)" % [s, x, at])
			assert_lt(at.z, -29.9, "seed %d: crouched at x %.0f: no further than the quay wall" % [s, x])
		# Off the cleat into the slot by the tender: back down on the harbour floor.
		var cleat := _run_and_jump(lvl, Vector3(0, -3.7, -76.5), Vector3(0, 0, -1), PlayerScript.WALK_SPEED, true)
		assert_lt(cleat.y, -3.0, "seed %d: off the pontoon, in the water or on the tender (%s)" % [s, cleat])
		assert_gt(cleat.y, MarinaLevel.WADE - 0.3, "seed %d: not off the map (%s)" % [s, cleat])
		_drop(lvl)
		await wait_physics_frames(2)


func test_out_of_the_water_by_the_ladders() -> void:
	var lvl := _build(0)
	await wait_physics_frames(2)
	var w := MarinaLevel.WADE
	for walk in [
			{"id": "catwalk ladder", "path": [Vector3(-30, w, -42), Vector3(-30, w, -38.5), Vector3(-30, -3.7, -36), Vector3(-30, -3.7, -33)]},
			{"id": "pontoon ladder", "path": [Vector3(-8, w, -70.5), Vector3(-8, w, -71.5), Vector3(-8, -3.7, -74), Vector3(-8, -3.7, -75.5)]}]:
		assert_eq(ApproachCheck.blocked_leg(lvl, walk), -1, walk.id)
	# The sea walls keep waders in.
	var space := lvl.get_world_3d().direct_space_state
	for leg in [[Vector3(40, w, -50), Vector3(50, w, -50)], [Vector3(-40, w, -50), Vector3(-50, w, -50)],
			[Vector3(0, w, -78.6), Vector3(5, w, -84)]]:
		assert_false(ApproachCheck.leg_clear(space, leg[0], leg[1], false), "walled in: %s" % [leg])
	_drop(lvl)


func test_the_safe_follows_the_seed() -> void:
	for safe in 3:
		var s := _seed_for(0, 0, safe)
		var lvl := _build(s)
		var at: Vector3 = lvl.obstacles.safe.global_position
		assert_eq(Storey.of(at.y - 0.6), -1, "safe %d below deck" % safe)
		assert_eq(at.z < -60.0, safe == 0, "safe %d: the suite is forward" % safe)
		if safe != 0:
			assert_eq(at.x < lvl.yacht_x(), safe == 1, "safe %d: port or starboard" % safe)
		assert_eq(lvl.keyholder.opens, lvl.obstacles.safe, "the owner opens it")
		# The laser curtain at the suite's door: the walk to the safe crosses it
		# only when the safe is in the suite.
		var grid: Node = lvl.find_child("SuiteLasers", true, false)
		var crosses := false
		for item in lvl.approaches()[0].path:
			crosses = crosses or Storey.in_area(grid.area, lvl._m(ApproachCheck.point_of(item)))
		assert_eq(crosses, safe == 0, "safe %d: the lasers guard the suite only" % safe)
		_drop(lvl)


func test_the_mooring_and_gangway_change_the_boarding() -> void:
	var picks := {}
	for s in range(2, 60, 2):
		var lvl: MarinaLevel = Levels.create("marina")
		lvl.built_seed = s
		picks["%d:%d" % [lvl.moored(), lvl.gangway()]] = true
		var guest: Dictionary = lvl.approaches()[0]
		var on_pier := false
		for item in guest.path:
			var p := ApproachCheck.point_of(item)
			on_pier = on_pier or (absf(p.x) > 11.0 and p.y < -1.0)
		assert_eq(on_pier, lvl.gangway() == 1, "seed %d: the side gangway goes by the pier" % s)
		lvl.free()
	assert_eq(picks.size(), 4, "every mooring and gangway pair turns up")


func test_the_member_card_and_the_owner() -> void:
	var lvl := _build(0)
	var member: Node = lvl.find_child("Member", true, false)
	assert_true(member.staff, "the member's card can be cloned")
	assert_true(lvl.obstacles.members_door is KeycardDoor)
	assert_true(lvl.obstacles.salon_door is KeycardDoor)
	assert_almost_eq(lvl.keyholder.global_position.y, 0.0, 0.3, "the owner's in the salon")
	_drop(lvl)


func test_casing_public_and_staff_areas() -> void:
	var lvl := _build(0)
	assert_false(lvl.is_restricted(Vector3(0, 0, 3)), "the street")
	assert_false(lvl.is_restricted(Vector3(-26, 0, -9)), "the clubhouse lounge")
	assert_true(lvl.is_restricted(Vector3(-26, 0, -20)), "the members' wing")
	assert_true(lvl.is_restricted(Vector3(-26, Storey.y(1), -9)), "upstairs")
	assert_true(lvl.is_restricted(Vector3(0, 0, -15)), "the yard")
	assert_true(lvl.is_restricted(Vector3(0, 0, -33)), "the boardwalk")
	assert_true(lvl.is_restricted(Vector3(13.5, Storey.y(-1), -60)), "the piers")
	assert_true(lvl.is_restricted(Vector3(lvl.yacht_x(), Storey.y(1), -48)), "the sun deck")
	assert_true(lvl.is_restricted(Vector3(29, Storey.y(2), -16)), "the boathouse roof")
	_drop(lvl)
