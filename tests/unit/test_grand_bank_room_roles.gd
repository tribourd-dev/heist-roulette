extends GutTest
## Every major room serves the vault (#461, vault-routes spec section 1): the
## 62 rows of GBRoomRoles, each with a role; every id a room gives is defined;
## every row's room and spot match the plan; every layer keeps two answers on
## every seed; every spot is on the navmesh on seeds 0, 1 (mirrored), 2 and 7;
## and a room whose script isn't written yet builds nothing.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func test_every_major_room_has_a_role() -> void:
	assert_eq(GBRoomRoles.ROWS.size(), 62)
	for code: String in GBRoomRoles.ROWS:
		var r: Dictionary = GBRoomRoles.ROWS[code]
		assert_gt(r.roles.size(), 0, code)
		assert_gt(r.layers.size(), 0, code)
		assert_true(r.status in ["T", "W", "N"], code)
		for role: String in r.roles:
			assert_true(role in GBRoomRoles.ROLES, "%s: %s" % [code, role])


func test_gives_are_defined() -> void:
	for code: String in GBRoomRoles.ROWS:
		for id: String in GBRoomRoles.ROWS[code].gives:
			assert_true(GBRoomRoles.defined(id), "%s gives %s" % [code, id])
	for id: String in GBRoomRoles.KEYS:
		assert_true(GBKeyring.NAMES.has(id), "the keyring names %s" % id)


func test_scripts_follow_the_naming() -> void:
	for code: String in GBRoomRoles.ROWS:
		for path: String in GBRoomRoles.ROWS[code].scripts:
			assert_true(path.begins_with(GBRoomRoles.ROLES_DIR + code.to_lower() + "_"), path)
	for id: String in GBRoomRoles.LEVERS:
		var room := id.substr(0, 3).to_upper()
		assert_true(GBRoomRoles.ROWS.has(room) and id in GBRoomRoles.ROWS[room].gives, "lever %s is its room's" % id)
		assert_true(GBRoomRoles.ROLE_LURE in GBRoomRoles.ROWS[room].roles or GBRoomRoles.ROLE_POWER in GBRoomRoles.ROWS[room].roles, id)


func test_rows_match_the_rooms() -> void:
	for code: String in GBRoomRoles.ROWS:
		var r: Dictionary = GBRoomRoles.ROWS[code]
		assert_true(GrandBankRooms.has_room(code, r.storey), code)
		assert_true(GrandBankRooms.contains(code, r.storey, r.spot), "%s's spot is in the room" % code)
		assert_almost_eq(r.spot.y, Storey.y(r.storey), 0.01, "%s's spot is on its floor" % code)


func test_every_layer_has_two_answers_on_every_seed() -> void:
	for layer in range(1, 7):
		assert_gte(GBRoomRoles.answers_for(layer).size(), 2, "layer %d's answers" % layer)
	for s in range(20):
		var ch := GBRoomRoles.choices_for_seed(s)
		for layer in range(1, 7):
			assert_gte(GBRoomRoles.rooms_for(layer, ch).size(), 2, "seed %d layer %d: %s" % [s, layer, ch])


func test_available_by_lock_and_choice() -> void:
	assert_true(GBRoomRoles.available_on("VPO", {"lock": "dial"}))
	assert_false(GBRoomRoles.available_on("VPO", {"lock": "keys"}), "the digits only matter on the dial")
	assert_true(GBRoomRoles.available_on("BRD", {"lock": "keys", "second_key": 2}))
	assert_false(GBRoomRoles.available_on("BRD", {"lock": "keys", "second_key": 0}))
	assert_false(GBRoomRoles.available_on("STR", {"stores_cutters": 0}))
	assert_true(GBRoomRoles.available_on("LOK", {}))
	assert_false(GBRoomRoles.available_on("WC", {}), "a minor room has no row")
	assert_eq(GBRoomRoles.choices_for_seed(0), {"lock": "dial", "second_key": 0, "stores_cutters": 0, "inspection": 0}, "seed 0 is the original")


func test_answers_for_lists_keys_notes_levers_and_tools() -> void:
	var four := GBRoomRoles.answers_for(4)
	for id in ["badge", "vip_pass", "inspection_order", "pln_breaker", "laptop", "jammer"]:
		assert_true(id in four, id)
	assert_true("digit_1" in GBRoomRoles.answers_for(5))
	assert_false("digit_1" in four)


func test_missing_scripts_are_skipped() -> void:
	var heist = _build(0)
	var lvl: GrandBankLevel = heist.level
	assert_not_null(lvl.get_node_or_null("RoomRoles"), "the level builds the room roles")
	var before := lvl.get_child_count()
	GBRoomRoles.build_rooms(lvl, {"ZZZ": {"scripts": [GBRoomRoles.ROLES_DIR + "zzz_nothing.gd"]}})
	assert_eq(lvl.get_child_count(), before, "nothing built, nothing said")
	await _free(heist)


## Every row's spot (where a player stands to use it) is on the navmesh, on the
## original layout, its mirror and two others (spec A2).
func test_spots_are_reachable() -> void:
	for s in [0, 1, 2, 7]:
		var heist = _build(s)
		var lvl: GrandBankLevel = heist.level
		# The level's own map: the shared one can still answer with the last
		# seed's freed layout (seed 7 got a floor 3 m off, on CI).
		var map: RID = await NavSettle.own_map(lvl)
		for i in 300:
			var probe := lvl.to_global(lvl._m(Vector3(0, 0, -10)))
			if NavigationServer3D.map_get_iteration_id(map) > 0 					and NavigationServer3D.map_get_closest_point(map, probe).distance_to(probe) < 1.0:
				break
			await get_tree().physics_frame
		for code: String in GBRoomRoles.ROWS:
			var at := lvl.to_global(GBRoomRoles.spot(lvl, code))
			var q := NavigationServer3D.map_get_closest_point(map, at)
			var flat := Vector2(q.x - at.x, q.z - at.z).length()
			assert_true(flat <= 0.6 and absf(q.y - at.y) < 1.0, "seed %d %s: %s is %.2f m from the navmesh (%s)" % [s, code, at, flat, q])
		await _free(heist)
		NavigationServer3D.free_rid(map)


func _build(layout_seed: int):
	var heist = HeistScript.new()
	heist.layout_seed = layout_seed
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist._swap_level("grand_bank")
	return heist


func _free(heist) -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)
