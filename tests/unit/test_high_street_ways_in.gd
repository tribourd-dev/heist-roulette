extends GutTest
## The High Street Branch's outdoors and ways in (#597): seven approaches from
## the street to the vault, each walkable (ApproachCheck) on layouts 0 and 1
## once its gates are open; the yard's gate shuts its way until then; the map is
## closed by the neighbours' walls.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var lvl: Level


func _load(seed: int) -> void:
	if heist != null:
		_unload()
		await wait_physics_frames(2)
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist.layout_seed = seed
	heist._swap_level("high_street")
	lvl = heist.level
	await wait_physics_frames(3)


func _unload() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	heist = null


func after_all() -> void:
	if heist != null:
		_unload()
	await wait_physics_frames(2)


func test_the_ways_in() -> void:
	var aps := HSWaysIn.approaches()
	assert_eq(aps.size(), 7)
	var kinds := {}
	for a: Dictionary in aps:
		kinds[a.kind] = true
		assert_ne(String(a.name), "", "%s: named" % a.id)
		var last := ApproachCheck.point_of(a.path[-1])
		assert_eq(HSRooms.room_at(-2, last.x, last.z), "VLT", "%s ends in the vault" % a.id)
		var first := ApproachCheck.point_of(a.path[0])
		assert_eq(HSRooms.room_at(0, first.x, first.z), "", "%s starts outside" % a.id)
	# #827: the dock and the yard gate were labelled loud but need no noise (the dock has no door, the
	# gate's charge burns silent): truthful for now, until pass 2 puts locks on them.
	assert_eq(kinds.keys().size(), 2, "quiet and social")
	assert_eq((aps.filter(func(a: Dictionary) -> bool: return a.id in ["dock", "yard_gate"]) as Array).map(
		func(a: Dictionary) -> String: return a.kind), ["quiet", "quiet"], "the dock and the yard gate need no noise")


func test_through_orders_the_sides() -> void:
	var t := HSWaysIn.through(0, "", "HAL")
	assert_gt(t[0].z, 0.0, "the street's side first")
	assert_lt(t[1].z, 0.0)
	var u := HSWaysIn.through(0, "HAL", "")
	assert_lt(u[0].z, 0.0, "the hall's side first")


func test_ways_in_walkable_both_layouts() -> void:
	for seed in [0, 1]:
		await _load(seed)
		assert_eq(lvl.approaches().size(), 7)
		for a: Dictionary in lvl.approaches():
			var missing := ApproachCheck.open_gates(lvl, a, true)
			await wait_physics_frames(2)
			assert_eq(missing.size(), 0, "layout %d, %s: its gates exist" % [seed, a.id])
			var leg := ApproachCheck.blocked_leg(lvl, a)
			var where := ""
			if leg > 0:
				where = " %s -> %s" % [ApproachCheck.point_of(a.path[leg - 1]), ApproachCheck.point_of(a.path[leg])]
			assert_eq(leg, -1, "layout %d, %s: clear%s" % [seed, a.id, where])
			ApproachCheck.open_gates(lvl, a, false)
			await wait_physics_frames(2)


func test_the_yard_gate_shuts_its_way() -> void:
	await _load(0)
	var gate: Dictionary = lvl.approaches().filter(func(a: Dictionary) -> bool: return a.id == "yard_gate")[0]
	assert_gt(ApproachCheck.blocked_leg(lvl, gate), 0, "blocked until the gate opens")


func test_the_map_is_closed() -> void:
	await _load(0)
	var space := lvl.get_world_3d().direct_space_state
	# Out past each neighbour's wall from inside the map, at chest height.
	for ray: Array in [[Vector3(-34, 1.2, 10), Vector3(-39, 1.2, 10)], [Vector3(30, 1.2, 10), Vector3(39, 1.2, 10)],
			[Vector3(0, 1.2, -36), Vector3(0, 1.2, -43)], [Vector3(0, 1.2, 15), Vector3(0, 1.2, 19.9)]]:
		var q := PhysicsRayQueryParameters3D.create(lvl.to_global(lvl._m(ray[0])), lvl.to_global(lvl._m(ray[1])), 1)
		assert_false(space.intersect_ray(q).is_empty(), "a wall between %s and %s" % [ray[0], ray[1]])
