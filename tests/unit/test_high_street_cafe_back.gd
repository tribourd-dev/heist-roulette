extends GutTest
## The café's back rebuilt (#823): a smaller kitchen, the walk-in freezer with
## its floor hatch under a stack of boxes, the old wine cellar under them with
## its boarded-up doorway hidden behind a wine rack, the forgotten coal workings
## beyond, the bin yard in the freed space, and no café stairs or storeroom.
## The plan (pure) and the hatch's and boards' rules on the built level
## (layouts 0 and 1): shut while anything rests on them, open once clear, synced
## state, put back by Play again; a box on another falls when that one goes.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const B1 := -3.7
const CAFE_BLOCK := Rect2(-32, -34, 10, 34)

var heist
var lvl: HighStreetLevel


func _load(seed: int) -> void:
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
	await wait_physics_frames(2)


func _plan_to_world(p: Vector3) -> Vector3:
	return lvl.to_global(lvl._m(p))


func _area(code: String) -> float:
	var a := 0.0
	for r: Rect2 in HSRooms.room(code).rects:
		a += r.get_area()
	return a


# --- The plan (pure) -------------------------------------------------------------------

func test_the_storeroom_and_the_cafe_stairs_are_gone() -> void:
	assert_true(HSRooms.room("CST1").is_empty(), "the café's storeroom is gone")
	assert_false("CST1" in HSRoomRoles.ROWS, "and its role row")
	for s: Dictionary in HSLinks.STAIRS:
		for p: Vector3 in [s.low, s.high]:
			assert_false(CAFE_BLOCK.has_point(Vector2(p.x, p.z)), "%s: no flight in the café's block" % s.id)
	for z: Dictionary in HSNav.STAIR_ZONES:
		assert_false(CAFE_BLOCK.intersects(z.rect), "no stair zone in the café's block")
	assert_eq(HSRooms.room("CFU").kind, HSRooms.SEALED, "upstairs: a shut shell")
	assert_eq(HSRooms.doors_of(1, "CFU").size(), 0, "with no way in")


func test_the_kitchen_is_a_kitchen_sized_room_with_a_freezer_at_its_back() -> void:
	var main: Rect2 = HSRooms.room("CAK").rects[0]
	assert_eq(main.size, Vector2(10, 8), "the kitchen proper: 10 x 8 m behind the café")
	assert_lt(_area("CAK"), _area("CAF") + 40.0, "no longer a hall")
	var frz: Rect2 = HSRooms.room("FRZ").rects[0]
	assert_eq(frz.size, Vector2(3, 4), "the walk-in freezer: 3 x 4 m")
	assert_lt(frz.position.y, main.position.y, "at the kitchen's back (north)")
	assert_eq(HSRooms.room("FRZ").access, HSRooms.STAFF)
	assert_true(HSRooms.door_on_edge(0, "CAK", "FRZ", Vector2(-24, -22)), "its own door from the kitchen")
	assert_true(HSRooms.door_on_edge(0, "CAK", "BIN", Vector2(-29, -26)), "the kitchen's back door to the bin yard")
	assert_eq(HSRooms.room("BIN").kind, HSRooms.OUTDOOR, "the freed space: an open-air bin yard")
	assert_eq(HSShell.edge_kind(0, "BIN", "LNE"), "", "open to the back lane")
	assert_eq(HSShell.cafe_roof(), Rect2(-32, -26, 10, 26), "the café's roof stops where its building does")


func test_the_hatch_drops_into_the_wine_cellar() -> void:
	var lad: Dictionary = HSLinks.LADDERS[0]
	assert_eq(lad.id, "FreezerHatchLadder")
	assert_eq(lad.hole, HSCafeBack.HATCH, "the hatch is the ladder's opening")
	var h := HSCafeBack.HATCH
	for c: Vector2 in [h.position, h.end, Vector2(h.position.x, h.end.y), Vector2(h.end.x, h.position.y)]:
		var inside := c + (h.get_center() - c).normalized() * 0.05
		assert_eq(HSRooms.room_at(0, inside.x, inside.y), "FRZ", "the hatch is in the freezer's floor")
		assert_eq(HSRooms.room_at(-1, inside.x, inside.y), "CEL", "over the wine cellar")
	assert_true(h in HSLinks.holes_on(0), "it opens the ground")
	assert_gte(minf(h.size.x, h.size.y), 1.39, "a player fits through")


func test_nothing_below_sticks_out_past_what_is_above() -> void:
	for code: String in ["CEL", "MIN"]:
		for r: Rect2 in HSRooms.room(code).rects:
			for x in range(int(r.position.x), int(r.end.x)):
				for z in range(int(r.position.y), int(r.end.y)):
					var above := HSRooms.room_at(0, x + 0.5, z + 0.5)
					# #863: the haulage road's north end runs out under the back lane, as the tunnel beyond it does
					var ok := ["CAK", "FRZ", "BIN", "LNE"] if code == "MIN" and z < -34 else ["CAK", "FRZ", "BIN"]
					assert_true(above in ok, "%s (%d, %d): under the café's back, not %s" % [code, x, z, above])
	for x in range(-30, -22):
		for z in range(-26, -19):
			assert_true(HSRooms.room_at(0, x + 0.5, z + 0.5) in ["CAK", "FRZ"], "the cellar is under the kitchen")


func test_the_boarded_doorway_leads_from_the_cellar_into_the_workings() -> void:
	assert_true(HSRooms.door_on_edge(-1, "CEL", "MIN", HSCafeBack.BOARDS_AT), "the boards stand in the cellar's doorway")
	assert_true(HSRooms.door_on_edge(-1, "MIN", "TUN", Vector2(-22, -36)), "the haulage road runs into the squeeze (#863)")
	assert_eq(HSRooms.doors_of(-1, "CEL").size(), 1, "the boards are the cellar's only door")
	var f := HSCafeBack.BOARDS_FRONT
	assert_eq(HSRooms.room_at(-1, f.get_center().x, f.get_center().y), "CEL", "the strip in front is cellar floor")
	var rack: Array = HSCafeBack.CELLAR_MOVABLES[0]
	assert_eq(rack[0], "wine_rack")
	assert_eq(HSCafeCrate.resting_in([rack[1]], f, B1 - 0.3, B1 + 2.5), 1, "the rack hides the boards")
	assert_eq(HSRooms.room_at(-1, -31.5, -30), "MIN", "the caved-in side gallery: part of the workings, a dead end")


func test_every_cafe_room_has_a_role_and_a_way_in() -> void:
	for r: Dictionary in HSRooms.ROOMS:
		assert_true(HSRoomRoles.ROWS.has(r.code), "%s has a role row" % r.code)
	for code: String in ["CAK", "FRZ", "CEL", "MIN"]:
		assert_gt(HSRooms.doors_of(int(HSRooms.room(code).k), code).size(), 0, "%s has a door" % code)


func test_the_boxes_cover_the_hatch() -> void:
	var pts: Array = []
	for b: Array in HSCafeBack.HATCH_BOXES:
		pts.append(b[1])
	assert_eq(HSCafeCrate.resting_in(pts, HSCafeBack.HATCH, -0.3, 2.5), pts.size(), "every box is on the leaf")
	assert_gte(pts.size(), 4, "a stack to shift")
	assert_true(HSCafeCrate.stacked(0.6, 0.4), "the top box stands on another")
	assert_false(HSCafeCrate.stacked(0.2, 0.4), "a bottom box stands on the leaf")
	assert_false(HSCafeCrate.stacked(B1 + 0.45, 0.9), "a barrel on the cellar floor")
	assert_eq(HSCafeCrate.resting_in([Vector3(-26, 0.2, -23)], HSCafeBack.HATCH, -0.3, 2.5, 0.2), 0, "a box in the kitchen: clear")
	assert_eq(HSCafeCrate.resting_in([Vector3(-23.5, -3.0, -25.2)], HSCafeBack.HATCH, -0.3, 2.5, 0.2), 0, "fallen through: clear")


func test_the_route_text_tells_the_new_way() -> void:
	var t := HSVaultRoutes.NIGHT_SHIFT
	var hatch: Dictionary = t[0][0]
	var tunnel: Dictionary = t[1][0]
	assert_eq(hatch.id, "ns_hatch")
	assert_string_contains(hatch.long, "freezer")
	assert_string_contains(hatch.long, "wine cellar")
	assert_string_contains(tunnel.long, "boards")
	assert_string_contains(tunnel.long, "coal workings")
	for s: Dictionary in [hatch, tunnel]:
		assert_lte(String(s.short).length(), HSVaultRoutes.SHORT_MAX, "%s: fits the board" % s.id)


# --- On the built level --------------------------------------------------------------------

func test_the_hatch_opens_only_when_clear_both_layouts() -> void:
	for seed in [0, 1]:
		await _load(seed)
		var hatch: HSFreezerHatch = lvl.obstacles[HSCafeBack.HATCH_ID]
		assert_eq(hatch.boxes.size(), HSCafeBack.HATCH_BOXES.size(), "seed %d: its boxes" % seed)
		for b in hatch.boxes:
			assert_true(b in lvl.prop_items and b in heist.get_items(), "seed %d %s: a loose thing Play again resets" % [seed, b.name])
		assert_almost_eq(hatch.global_position.x, -23.5 if seed == 0 else 23.5, 0.01, "seed %d: mirrored with the layout" % seed)
		assert_eq(hatch.blocked(), hatch.boxes.size(), "seed %d: all the boxes rest on it" % seed)
		assert_true(hatch._offer(1).get("info_only", false), "seed %d: boxes on it: nothing to heave" % seed)
		# One box left on: still shut.
		for i in hatch.boxes.size() - 1:
			hatch.boxes[i].global_position = _plan_to_world(Vector3(-28.0 + i * 0.7, 0.25, -23.0))
		assert_eq(hatch.blocked(), 1, "seed %d: one left" % seed)
		hatch._use(1)
		assert_false(hatch.open, "seed %d: a box on it: it stays shut" % seed)
		hatch.boxes[-1].global_position = _plan_to_world(Vector3(-29.0, 0.25, -24.5))
		assert_eq(hatch.blocked(), 0, "seed %d: clear" % seed)
		var offer := hatch._offer(1)
		assert_false(offer.get("info_only", false), "seed %d: clear: heave it" % seed)
		assert_gt(float(offer.time), 0.0, "a hold")
		watch_signals(heist)
		hatch._use(1)
		assert_true(hatch.open, "seed %d: open" % seed)
		assert_signal_emitted(heist, "heist_event", "the sound hook")
		hatch._process(0.016)  # every peer draws it from the synced flag
		assert_eq(hatch.collision_layer, 0, "open: walk-through, down the ladder")
		var sync := hatch.get_node_or_null("Sync") as MultiplayerSynchronizer
		assert_not_null(sync, "its state syncs")
		assert_true(sync.replication_config.has_property(NodePath(".:open")), "open is synced (late joiners: spawn)")
		# Play again: shut, the boxes back on it.
		hatch.reset()
		for b in hatch.boxes:
			b.reset()
		assert_false(hatch.open, "Play again shuts it")
		assert_eq(hatch.blocked(), hatch.boxes.size(), "seed %d: and the boxes are back on it" % seed)
		await _unload()


func test_the_boards_hide_behind_the_rack() -> void:
	await _load(0)
	var boards: HSCellarBoards = lvl.obstacles[HSCafeBack.BOARDS_ID]
	assert_eq(boards.movables.size(), HSCafeBack.CELLAR_MOVABLES.size())
	assert_gte(boards.blocked(), 1, "the rack stands in front")
	assert_true(boards.get_interaction(HSCafeBack.BOARDS_ID, 1).is_empty(), "hidden: nothing offered")
	var rack: Node3D = boards.movables[0]
	rack.global_position = _plan_to_world(Vector3(-26.5, B1 + 0.8, -22.2))
	assert_eq(boards.blocked(), 0, "the rack shifted: clear")
	assert_eq(String(boards._offer(1).prompt), "Pull the boards off")
	boards._use(1)
	assert_true(boards.open, "the doorway stands open")
	boards._process(0.016)  # every peer draws it from the synced flag
	assert_eq(boards.collision_layer, 0, "walk through into the workings")
	assert_true((boards.get_node("LooseBoards") as Node3D).visible, "the planks on the floor")
	boards.reset()
	rack.reset()
	assert_false(boards.open, "Play again boards it up again")
	assert_gte(boards.blocked(), 1, "the rack back in front")
	await _unload()


func test_a_box_on_another_falls_when_that_one_goes() -> void:
	await _load(0)
	var hatch: HSFreezerHatch = lvl.obstacles[HSCafeBack.HATCH_ID]
	var top: Node3D = hatch.boxes[-1]
	await wait_physics_frames(5)  # the bodies are made, parked
	var y0 := top.global_position.y
	assert_almost_eq(y0, 0.6, 0.05, "on top of the stack")
	for i in 4:
		hatch.boxes[i].global_position = _plan_to_world(Vector3(-28.0 + i * 0.8, 0.25, -23.0))
	await wait_physics_frames(60)
	assert_lt(top.global_position.y, 0.4, "it fell onto the leaf (y %.2f), not left floating" % top.global_position.y)
	assert_gt(top.global_position.y, 0.0, "and rests on the shut leaf")
	await _unload()
