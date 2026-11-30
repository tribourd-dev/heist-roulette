extends GutTest
## Ironclad Depot as a big map (#259, big maps §4 + revision 2): four storeys
## (the coin vault's basement to the comms roof), six ways in on every seeded
## variant, nothing into the compound without a gate, no jump or crawl past a
## barrier, the truck gate's alarm, and the NPC budget.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const PlayerScript := preload("res://scripts/gameplay/player.gd")


func _build(layout_seed: int) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("depot")
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h.level


func _drop(lvl: Level) -> void:
	lvl.heist.get_parent().remove_child(lvl.heist)
	lvl.heist.free()


## An even seed whose layout has these picks, or -1.
func _seed_for(fence: int, vault: int, post: int) -> int:
	for s in range(0, 400, 2):
		var lvl: DepotLevel = Levels.create("depot")
		lvl.built_seed = s
		var ok := lvl.weak_fence() == fence and lvl.vault_lock() == vault and (post < 0 or lvl.roving_post() == post)
		lvl.free()
		if ok:
			return s
	return -1


func test_four_storeys_and_their_landmarks() -> void:
	var lvl := _build(0)
	assert_almost_eq(lvl.lowest_floor(), DepotLevel.B, 0.01, "the basement is the lowest floor")
	var tops := {}
	for r in lvl.roofs:
		tops[Storey.of(r.position.y)] = true
	for k in [-1, 0, 1, 2]:
		assert_true(tops.has(k), "a slab on storey %d" % k)
	for n in ["VehicleRamp", "CoinSorter", "Catwalk0", "MonitorWall", "TowerDeck0", "CommsMast", "BoxcarDoor",
			"MaintStairs1", "MaintStairs2", "AlleyStairs", "StaffStairs", "LockerStairs", "GarageStairs",
			"GarageRoofStairs", "ControlRoofStairs"]:
		assert_not_null(lvl.find_child(n, true, false), n)
	var guard_floors := {}
	for g in lvl.guards:
		guard_floors[Storey.of(g.position.y)] = true
	assert_gte(guard_floors.size(), 2, "patrols on several storeys")
	for s in [2, 4, 6, 8, 10, 12, 14, 16, 18, 20]:
		lvl.built_seed = s
		guard_floors[Storey.of([0.0, DepotLevel.B, DepotLevel.T][lvl.roving_post()])] = true
	for k in [-1, 0, 1, 2]:
		assert_true(guard_floors.has(k), "some layout puts a guard on storey %d" % k)
	_drop(lvl)


func test_stairs_are_walkable() -> void:
	for f in [DepotLevel.GARAGE_STAIRS, DepotLevel.GARAGE_ROOF_STAIRS, DepotLevel.CONTROL_ROOF_STAIRS, DepotLevel.ALLEY_STAIRS,
			DepotLevel.STAFF_STAIRS, DepotLevel.MAINT_1, DepotLevel.MAINT_2, DepotLevel.TOWER_STAIRS, DepotLevel.LOCKER_STAIRS,
			DepotLevel.RAMP]:
		assert_lt(Level.stairs_deg(f[0], f[1]), Level.MAX_STAIRS_DEG, "%s" % [f])


func test_six_ways_in_across_the_storeys() -> void:
	var lvl: Level = Levels.create("depot")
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
	assert_lte(n + 1, 12, "about 12 rigged bodies, Hard's extra guard included")
	_drop(lvl)


func test_every_variant_combination_is_walkable() -> void:
	# The weak stretch moves the fence route, the vault's lock changes the
	# culvert's gate: every pair, and one mirrored.
	var combos := [[0, 0, false], [0, 1, false], [1, 0, false], [1, 1, false], [1, 1, true]]
	for c in combos:
		var s := _seed_for(c[0], c[1], -1)
		assert_gt(s, -1, "some seed picks fence %d, vault %d" % [c[0], c[1]])
		if s < 0:
			continue
		var layout_seed: int = s + (1 if c[2] else 0)
		var lvl := _build(layout_seed)
		await wait_physics_frames(2)
		for a in lvl.approaches():
			assert_eq(ApproachCheck.open_gates(lvl, a, true), [] as Array[String], "seed %d %s gates" % [layout_seed, a.id])
			await wait_physics_frames(1)
			var leg := ApproachCheck.blocked_leg(lvl, a)
			var at := "" if leg < 0 else " (%s -> %s)" % [ApproachCheck.point_of(a.path[leg - 1]), ApproachCheck.point_of(a.path[leg])]
			assert_eq(leg, -1, "seed %d (fence %d, vault %d): %s walkable%s" % [layout_seed, c[0], c[1], a.id, at])
			ApproachCheck.open_gates(lvl, a, false)
			await wait_physics_frames(1)
		_drop(lvl)
		await wait_physics_frames(2)


func test_gates_really_block() -> void:
	for s in [0, _seed_for(1, 1, -1)]:
		var lvl := _build(s)
		await wait_physics_frames(2)
		for a in lvl.approaches():
			assert_false(a.gates.is_empty(), "%s has a gate" % a.id)
			assert_gt(ApproachCheck.blocked_leg(lvl, a), 0, "seed %d %s: shut, its gates block it" % [s, a.id])
		_drop(lvl)
		await wait_physics_frames(2)


## Walks from the street into the compound that skip every way in's own route:
## each is [name, gates that open it, path]. Unmirrored.
func _bypasses(fence: int) -> Array:
	var street := Vector3(0, 0, 3)
	var sound_x := 47.0 if fence == 0 else -47.0  # the side whose fence has no weak stretch
	var sound_in := 41.0 if fence == 0 else -41.0
	return [
		["over the south fence", [], [street, Vector3(15, 0, 3), Vector3(15, 0, -3)]],
		["through the sound side fence", [], [street, Vector3(sound_x, 0, 4.2), Vector3(sound_x, 0, -13), Vector3(sound_in, 0, -13)]],
		["over the north fence", [], [street, Vector3(-47, 0, 4.2), Vector3(-47, 0, -53), Vector3(0, 0, -53), Vector3(0, 0, -47.9)]],
		["the yard gate", ["gate"], [street, Vector3(0, 0, -2.5)]],
		["the truck gate", ["truck_gate"], [street, Vector3(-9, 0, 3), Vector3(-9, 0, -2.5)]],
		["the staff turnstile", ["staff_gate"], [street, Vector3(30, 0, 3), Vector3(30, 0, -2.5)]],
		["the rail gate", ["rail_gate"], [street, Vector3(-47, 0, 4.2), Vector3(-47, 0, -46), Vector3(-41, 0, -46)]],
		["the culvert", ["culvert_grate"], [street, Vector3(33, 0, 4.2), [Vector3(33, 0, 2.2), "crouch"], [Vector3(33, 0, -2.2), "crouch"],
			Vector3(33, 0, -3.4)]],
	]


func test_no_way_into_the_compound_without_a_gate() -> void:
	for f in [0, 1]:
		var s := _seed_for(f, 0, -1)
		for layout_seed in [s, s + 1]:
			var lvl := _build(layout_seed)
			await wait_physics_frames(2)
			for b in _bypasses(f):
				var walk := {"id": b[0], "gates": b[1], "path": b[2]}
				assert_gt(ApproachCheck.blocked_leg(lvl, walk), 0, "seed %d: %s is shut" % [layout_seed, b[0]])
				if b[1].is_empty():
					continue
				ApproachCheck.open_gates(lvl, walk, true)
				await wait_physics_frames(1)
				assert_eq(ApproachCheck.blocked_leg(lvl, walk), -1, "seed %d: %s opens with %s" % [layout_seed, b[0], b[1]])
				ApproachCheck.open_gates(lvl, walk, false)
				await wait_physics_frames(1)
			_drop(lvl)
			await wait_physics_frames(2)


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


func test_no_jump_or_crawl_past_the_fence_or_a_barrier() -> void:
	# Marina review lesson: a running jump clears a 1.0 m rail. Here the public
	# street meets the private compound only at the 2.5 m fence (and its gates);
	# the ramp's edges and the control room's window are 1.25 m barriers; the
	# map's edge is a wall; the tower deck and the roof bridge have barriers.
	# Jumping and crouching capsules, both layouts.
	for s in [0, 1]:
		var lvl := _build(s)
		await wait_physics_frames(2)
		var sprint := PlayerScript.SPRINT_SPEED
		for speed in [PlayerScript.WALK_SPEED, sprint]:
			for jump in [true, false]:
				var crouch := PlayerScript.CROUCH_HEIGHT
				var h: float = PlayerScript.STAND_HEIGHT if jump else crouch
				var how := "seed %d at %.1f m/s %s" % [s, speed, "jumping" if jump else "crouched"]
				var at := _run_and_jump(lvl, Vector3(15, 0, 2), Vector3(0, 0, -1), speed, jump, h)
				assert_gt(at.z, 0.0, how + ": still on the street, not over the south fence (%s)" % at)
				at = _run_and_jump(lvl, Vector3(-47, 0, -20), Vector3(1, 0, 0), speed, jump, h)
				assert_lt(at.x, -44.0, how + ": not over the west fence (%s)" % at)
				at = _run_and_jump(lvl, Vector3(0, 0, -53), Vector3(0, 0, 1), speed, jump, h)
				assert_lt(at.z, -50.0, how + ": not over the north fence (%s)" % at)
				at = _run_and_jump(lvl, Vector3(47, 0, -10), Vector3(1, 0, 0), speed, jump, h)
				assert_lt(at.x, 50.0, how + ": not off the map's east edge (%s)" % at)
				# The ramp's barriers: nobody falls (or jumps) into it from the yard.
				at = _run_and_jump(lvl, Vector3(19.5, 0, -10), Vector3(1, 0, 0), speed, jump, h)
				assert_gt(at.y, -0.2, how + ": not into the ramp over its west barrier (%s)" % at)
				at = _run_and_jump(lvl, Vector3(25, 0, -18.5), Vector3(0, 0, 1), speed, jump, h)
				assert_gt(at.y, -0.2, how + ": not into the ramp over its head (%s)" % at)
				# The control room's open window: a sill nobody jumps.
				at = _run_and_jump(lvl, Vector3(12, DepotLevel.U, -21), Vector3(0, 0, 1), speed, jump, h)
				assert_gt(at.y, DepotLevel.U - 0.2, how + ": still in the control room (%s)" % at)
				# The tower deck, 2 m from the east fence (review finding): nobody jumps out.
				at = _run_and_jump(lvl, Vector3(39, DepotLevel.U, -10), Vector3(1, 0, 0), speed, jump, h)
				assert_lt(at.x, 44.0, how + ": not off the tower over the fence (%s)" % at)
				assert_gt(at.y, DepotLevel.U - 0.2, how + ": still on the deck (%s)" % at)
				# The plank bridge: nobody hops down on to the alley landing past the hatch.
				at = _run_and_jump(lvl, Vector3(4, DepotLevel.T, -26.8), Vector3(0, 0, 1), speed, jump, h)
				assert_gt(at.y, DepotLevel.T - 0.2, how + ": still on the bridge (%s)" % at)
		_drop(lvl)
		await wait_physics_frames(2)


func test_variants_move_the_weak_spot_the_vault_lock_and_the_post() -> void:
	var fences := {}
	var vaults := {}
	var posts := {}
	for s in range(2, 60, 2):
		var lvl: DepotLevel = Levels.create("depot")
		lvl.built_seed = s
		fences[lvl.weak_fence()] = true
		vaults[lvl.vault_lock()] = true
		posts[lvl.roving_post()] = true
		lvl.free()
	assert_eq(fences.size(), 2)
	assert_eq(vaults.size(), 2)
	assert_eq(posts.size(), 3)
	var lvl := _build(0)
	assert_true(lvl.obstacles.coin_cage is ChainedGate, "seed 0: a chained grille")
	assert_lt(lvl.obstacles.fence_cut.global_position.x, 0.0, "seed 0: the weak stretch is west")
	assert_not_null(lvl.find_child("GuardLot", true, false), "seed 0: the roving post is the north lot")
	_drop(lvl)
	lvl = _build(_seed_for(1, 1, 1))
	assert_true(lvl.obstacles.coin_cage is KeycardDoor, "a badge door on the vault")
	assert_gt(lvl.obstacles.fence_cut.global_position.x, 0.0, "the weak stretch is east")
	assert_not_null(lvl.find_child("GuardVault", true, false), "the roving post is the basement")
	_drop(lvl)


func test_the_truck_gate_alarm() -> void:
	var lvl := _build(0)
	var heist: Node = lvl.heist
	var me := Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	var g: AlarmedDoor = heist.level.obstacles["truck_gate"]
	me.global_position = Vector3(g.global_position.x, 0.1, g.global_position.z + 1.0)
	assert_eq(g.get_interaction("truck_gate", me.name.to_int()).prompt, "Barge the truck gate open (alarm)")
	g.request_interact("truck_gate")
	assert_true(g.open)
	assert_true(heist.is_alarm(), "barged open: the alarm")
	assert_eq(heist.alarm_reason, "Someone barged the truck gate: the door alarm went off!")
	assert_eq(HeistLog.alarm_source(heist.alarm_reason), "door")
	_drop(heist.level)


func test_the_loot_upstairs_and_down() -> void:
	var lvl := _build(0)
	var coins := 0
	for b in lvl.obstacles.coin_cage.locked_bags:
		coins += 1
		assert_eq(Storey.of(b.position.y), -1, "the coins are in the basement")
		assert_true(b.locked)
	assert_eq(coins, 3)
	assert_eq(lvl.obstacles.boxcar.locked_bags.size(), 2, "the boxcar's bonus crates")
	var where := {}
	for j in lvl.jobs():
		where[Storey.of(j.pos.y)] = true
	assert_eq(where.size(), 2, "jobs on the ground floor and upstairs")
	_drop(lvl)
