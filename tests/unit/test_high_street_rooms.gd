extends GutTest
## The High Street Branch's room table (#594): sound data for the shell, the
## links, the navmesh and the map; and the level loads with a floor per room.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func test_rooms_are_well_formed() -> void:
	var codes := {}
	for r: Dictionary in HSRooms.rooms():
		assert_false(codes.has(r.code), "%s is unique" % r.code)
		codes[r.code] = true
		assert_between(int(r.k), HSRooms.LOWEST, HSRooms.HIGHEST, "%s: a storey" % r.code)
		assert_gt((r.rects as Array).size(), 0, "%s: at least one rect" % r.code)
		assert_true(r.kind in [HSRooms.ROOM, HSRooms.OPEN, HSRooms.VOID, HSRooms.OUTDOOR, HSRooms.CRAWL, HSRooms.SEALED], "%s: a kind" % r.code)
		assert_true(r.access in [HSRooms.PUBLIC, HSRooms.STAFF, HSRooms.VAULT], "%s: an access" % r.code)
		assert_ne(String(r.name), "", "%s: a name for the map" % r.code)
		for rect: Rect2 in r.rects:
			assert_eq(rect.position, rect.position.round(), "%s: on the 1 m grid" % r.code)
			assert_eq(rect.size, rect.size.round(), "%s: on the 1 m grid" % r.code)


func test_no_overlaps_on_a_storey() -> void:
	for k in range(HSRooms.LOWEST, HSRooms.HIGHEST + 1):
		var rs := HSRooms.rooms_on(k)
		for i in rs.size():
			for j in range(i + 1, rs.size()):
				for a: Rect2 in rs[i].rects:
					for b: Rect2 in rs[j].rects:
						assert_lte(a.intersection(b).get_area(), 0.0, "storey %d: %s overlaps %s" % [k, rs[i].code, rs[j].code])


func test_the_block_is_covered_above_ground() -> void:
	for k in [0, 1]:
		var gaps: Array[String] = []
		for x in range(int(HSRooms.BLOCK.position.x), int(HSRooms.BLOCK.end.x)):
			for z in range(int(HSRooms.BLOCK.position.y), int(HSRooms.BLOCK.end.y)):
				if HSRooms.room_at(k, x + 0.5, z + 0.5) == "":
					gaps.append("(%d, %d)" % [x, z])
		assert_eq(gaps.size(), 0, "storey %d: no gaps in the block: %s" % [k, gaps.slice(0, 5)])


func test_doors_sit_on_their_rooms_edge() -> void:
	for d: Array in HSRooms.DOORS:
		var k := int(d[0])
		assert_true(d[1] == "" or not HSRooms.room(d[1]).is_empty(), "door's room %s exists" % d[1])
		assert_true(d[2] == "" or not HSRooms.room(d[2]).is_empty(), "door's room %s exists" % d[2])
		assert_true(HSRooms.door_on_edge(k, d[1], d[2], d[3]), "storey %d: the %s-%s door at %s is on their edge" % [k, d[1], d[2], d[3]])
		# (#863: the squeeze under the mine's roof fall is open the gallery's whole width, 4 m, at both ends)
		assert_between(float(d[4]), 1.0, 4.0 if d[2] in ["TUN", "HED"] else 3.2, "a door's width")


func test_every_walled_room_has_a_way_in() -> void:
	for r: Dictionary in HSRooms.rooms():
		if r.kind in [HSRooms.VOID, HSRooms.OUTDOOR, HSRooms.SEALED] or r.code in HSRooms.STAIR_ONLY:
			continue
		assert_gt(HSRooms.doors_of(int(r.k), r.code).size(), 0, "%s has a door" % r.code)


func test_the_vault_is_four_layers_down() -> void:
	# The plan's shape (spec section 3): the staff gate on the ground floor, the
	# checkpoint on B1, the time-lock gate and the vault door on B2.
	assert_eq(HSRooms.room_at(-1, 7, -28), "CHK")
	assert_eq(HSRooms.room_at(-2, 7, -28), "VLB")
	assert_eq(HSRooms.room_at(-2, -14, -26), "VLT")
	assert_true(HSRooms.door_on_edge(0, "HAL", "TLR", Vector2(-3, -14)), "layer 1: the tellers' staff gate (#847: the counter under the mezzanine)")
	assert_true(HSRooms.door_on_edge(-2, "VLB", "GTH", Vector2(2, -28)), "layer 3: the time-lock gate")
	assert_true(HSRooms.door_on_edge(-2, "GTH", "VLT", Vector2(-6, -28)), "layer 4: the vault door")
	assert_true(HSRooms.door_on_edge(0, "HAL", "ANT", Vector2(7, -18)), "the vault stair in sight from the hall")


func test_level_loads() -> void:
	assert_false(Levels.IN_CONSTRUCTION.has("high_street"), "out of construction (#624)")
	assert_true(Levels.ALL.has("high_street"), "a finished target: every target's rules apply")
	assert_true("high_street" in Levels.LAUNCH, "on the launch board, between the two banks")
	var heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist._swap_level("high_street")
	var lvl = heist.level
	assert_true(lvl is HighStreetLevel)
	assert_eq(lvl.level_id(), "high_street")
	assert_gt(lvl.floors.size(), 30, "a floor for every room")
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)
