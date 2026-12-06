extends GutTest
## High Street's route board, tracker, HUD line and prep board (#608; the
## vault-routes acceptance A6/A7/A8/A13 as on the Grand Bank): the van's board
## offers The Customer, The Night Shift and The Fire Drill; the host's lock
## picks one; the tracker follows it and the HUD line shows the next step;
## standing past a layer passes it (and skips a route's undone steps for it);
## the prep board shows High Street's five pips; Play again starts over.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const HudScript := preload("res://scripts/ui/hud.gd")

var heist
var lvl: HighStreetLevel


func before_all() -> void:
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	var me := Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	me.global_position = Vector3(40, 0, 40)
	heist._swap_level("high_street")
	lvl = heist.level


func after_all() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


func before_each() -> void:
	heist.reset_state()
	var board: RouteBoard = heist.get_node("RouteBoard")
	board.chosen = -1
	board.votes = {}


func _me() -> Node3D:
	return heist.players_root.get_child(0)


## Stand the player at a level-space point and let the host look.
func _stand(at: Vector3) -> void:
	_me().global_position = lvl.to_global(Vector3(-at.x if lvl.mirrored else at.x, at.y, at.z))
	lvl.layer_watch._acc = 1.0
	lvl.layer_watch._physics_process(0.0)
	lvl.route_tracker.check()


func test_a6_the_board_offers_high_streets_three_routes() -> void:
	var board: RouteBoard = heist.get_node("RouteBoard")
	var ids: Array[String] = []
	for r: Dictionary in lvl.vault_routes():
		ids.append(r.id)
	assert_eq(ids, ["customer", "night_shift", "fire_drill"] as Array[String])
	assert_eq(board.get_interaction("route_card_0", multiplayer.get_unique_id()), {"prompt": "Vote for The Customer", "time": 0.0})
	board.request_interact("route_card_1")
	board.request_interact("route_card_1")
	assert_eq(board.chosen_route().id, "night_shift", "the host's lock")


func test_a7_a8_the_tracker_and_the_line_follow_the_customer() -> void:
	heist.get_node("RouteBoard").lock(0)
	heist.start_heist()
	var t := lvl.route_tracker
	t.check()
	assert_eq(t.route_id, "customer")
	# The walk's order (#827): the café's rota first, then in by the front door.
	assert_eq(RouteLine.line_for(heist), "Next: Read the staff rota in the café next door")
	_stand(HSRoomRoles.centre("HAL") + Vector3(0, 0.1, 0))
	assert_true(1 in t.done, "in the hall: the front door's step done")
	assert_eq(t.current, 0, "the rota still to read")
	lvl.keyring.give_note("staff_rota")
	lvl.keyring.give("staff_badge")
	t.check()
	assert_eq(t.current, 2, "the rota and the badge: next, the head teller")
	assert_true(3 in t.done, "the badge, early")
	assert_eq(RouteLine.line_for(heist), "Next: Be the new starter: the head teller lets you in")
	_stand(HSRoomRoles.centre("COR") + Vector3(0, 0.1, 0))
	assert_eq(Array(lvl.layer_watch.passed), [1], "the staff corridor: past the staff side")
	assert_true(2 in t.skipped, "past the staff side without the head teller: her step skipped, not done")


func test_a8_a_layer_passed_another_way_skips_its_steps() -> void:
	heist.get_node("RouteBoard").lock(0)
	heist.start_heist()
	var t := lvl.route_tracker
	_stand(HSRoomRoles.centre("VLB") + Vector3(0, 0.1, 0))
	assert_eq(Array(lvl.layer_watch.passed), [1, 2], "the vault lobby: past the staff side and the checkpoint")
	assert_true(0 in t.skipped and 2 in t.skipped, "the rota and the head teller: skipped, not done")
	assert_false(3 in t.skipped, "the badge is for the manager (layer 4): not skipped yet")
	assert_false(t.followed_all())


func test_a13_the_prep_board_has_high_streets_five_pips() -> void:
	var hud = HudScript.new()
	add_child(hud)
	var board: PrepBoard = null
	for c in hud.get_children():
		if c is PrepBoard:
			board = c
	board.refresh()
	assert_false(board.showing(), "staging: no pips")
	heist.start_heist()
	lvl.keyring.give("staff_badge")
	lvl.layer_watch.record([] as Array[int])
	board.refresh()
	assert_true(board.showing())
	assert_eq(PrepBoard.pip_states(PrepBoard.state_of(heist)), ["gold", "grey", "grey", "gold", "grey"] as Array[String], "the badge: the staff door and the manager")
	board.refresh(true)
	var text := board.board_text()
	assert_string_contains(text, "1 The staff side: a staff badge")
	assert_string_contains(text, "4 The vault door: a staff badge")
	assert_string_contains(text, "5 The bullion cage: nothing yet")
	hud.free()


func test_play_again_starts_over() -> void:
	heist.get_node("RouteBoard").lock(2)
	heist.start_heist()
	lvl.keyring.give("staff_badge")
	_stand(HSRoomRoles.centre("GTH") + Vector3(0, 0.1, 0))
	assert_eq(Array(lvl.layer_watch.passed), [1, 2, 3])
	heist.reset_state()
	assert_eq(lvl.layer_watch.passed.size(), 0)
	assert_eq(lvl.keyring.keys.size(), 0)
	assert_eq(lvl.route_tracker.done.size(), 0)


func test_layers_nest_and_mirror() -> void:
	var gth := HSRoomRoles.centre("GTH") + Vector3(0, 0.1, 0)
	assert_eq(HSLayerWatch.passed_layers(false, [gth] as Array[Vector3]), [1, 2, 3] as Array[int])
	assert_eq(HSLayerWatch.passed_layers(true, [Vector3(-gth.x, gth.y, gth.z)] as Array[Vector3]), [1, 2, 3] as Array[int])
	assert_eq(HSLayerWatch.passed_layers(false, [HSRoomRoles.centre("HAL")] as Array[Vector3]), [] as Array[int], "the hall is public")


func test_the_break_room_and_lockers_dont_skip_the_customers_errands() -> void:
	heist.get_node("RouteBoard").lock(0)
	heist.start_heist()
	var t := lvl.route_tracker
	_stand(HSRoomRoles.centre("HAL") + Vector3(0, 0.1, 0))
	_stand(HSRoomRoles.centre("BRK") + Vector3(0, 0.1, 0))
	_stand(HSRoomRoles.centre("LOK") + Vector3(0, 0.1, 0))
	assert_eq(lvl.layer_watch.passed.size(), 0, "the break room and the lockers: not past the staff side")
	assert_false(1 in t.skipped or 2 in t.skipped, "the rota and the badge: still to do")


func test_an_open_cage_passes_layer_five() -> void:
	heist.get_node("RouteBoard").lock(1)
	heist.start_heist()
	var cage: Node3D = lvl.obstacles[HSLayerWatch.CAGE_GATE]  # HSLoot's (2.5, #604)
	cage.open = true
	_stand(HSRoomRoles.centre("HAL") + Vector3(0, 0.1, 0))
	assert_eq(Array(lvl.layer_watch.passed), [1, 2, 3, 4, 5], "the cage open: past every layer")
	var cutters := -1
	var r: Dictionary = lvl.route_tracker.route()
	for i in r.steps.size():
		if str(r.steps[i].id).begins_with("ns_cutters"):
			cutters = i
	assert_true(cutters in lvl.route_tracker.done, "the cutters step done by the open cage")
	heist.reset_state()
	assert_false(cage.open, "Play again: the cage shut")
