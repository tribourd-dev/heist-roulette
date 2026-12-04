extends GutTest
## The prep board (#464, vault-routes spec section 4 and A13): six pips, grey,
## gold or passed, from a state dictionary (what every peer reads from synced
## state); the full board lists only the answers the crew holds; a lever shows
## its countdown; the layers the crew is past nest; and the board is the Grand
## Bank's only.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const HudScript := preload("res://scripts/ui/hud.gd")


func _st(over := {}) -> Dictionary:
	var st := {"keys": [], "notes": [], "tools": [], "levers": {}, "passed": []}
	st.merge(over, true)
	return st


func test_pips_grey_gold_passed() -> void:
	assert_eq(PrepBoard.pip_states(_st()), ["grey", "grey", "grey", "grey", "grey", "grey"] as Array[String])
	assert_eq(PrepBoard.pip_states(_st({"keys": ["badge"]}))[3], "gold", "a badge answers the man-trap")
	var s := PrepBoard.pip_states(_st({"passed": [1, 2], "keys": ["badge"]}))
	assert_eq(s, ["passed", "passed", "grey", "gold", "grey", "grey"] as Array[String])
	assert_eq(PrepBoard.pip_states(_st({"tools": ["bolt_cutters"]}))[5], "gold", "a carried tool counts")
	assert_eq(PrepBoard.pip_states(_st({"levers": {"pln_breaker": 12.0}}))[3], "gold", "a lever in its window counts")


func test_rows_list_only_held_answers() -> void:
	var rows := PrepBoard.rows(_st({"notes": ["digit_1"]}))
	assert_eq(rows.size(), 6)
	assert_eq(rows[4].layer, 5)
	assert_eq(rows[4].name, "The vault door")
	assert_eq(rows[4].answers, ["a digit of the combination"] as Array[String])
	for i in 6:
		if i != 4:
			assert_eq(rows[i].answers, [] as Array[String], "layer %d: nothing held, nothing listed" % (i + 1))
	assert_eq(PrepBoard.rows(_st({"notes": ["digit_1", "digit_2"]}))[4].answers.size(), 1, "the same name once")


func test_lever_countdown() -> void:
	var rows := PrepBoard.rows(_st({"levers": {"pln_breaker": 41.2}}))
	assert_eq(rows[3].answers, ["the breaker: 41 s"] as Array[String])


func test_passed_layers_nest() -> void:
	assert_eq(PrepBoard.held(_st({"keys": ["badge", "day_gate_key"]}), 4), ["badge"] as Array[String])
	assert_eq(GBRoomRoles.layer_past(false, Vector3(0, -7.4, -28)), 4, "the rotunda is past the man-trap")
	assert_eq(GBRoomRoles.layer_past(false, Vector3(0, -7.4, -10)), 6, "inside the cage")
	assert_eq(GBRoomRoles.layer_past(false, Vector3(0, 0, -10)), 0, "the public hall")
	var crew: Array[Vector3] = [Vector3(0, 0, -10), Vector3(0, -7.4, -28)]
	assert_eq(GBRoomRoles.passed_layers(false, crew), [1, 2, 3, 4] as Array[int], "past the man-trap is past the rest")
	var mirrored: Array[Vector3] = [Vector3(-12, -7.4, -38)]  # the bullion passage, on a mirrored layout
	assert_eq(GBRoomRoles.passed_layers(true, mirrored), [1, 2, 3] as Array[int])


func test_on_the_grand_bank() -> void:
	var heist = _heist("grand_bank")
	var lvl: GrandBankLevel = heist.level
	var hud = HudScript.new()
	add_child(hud)
	var board: PrepBoard = null
	for c in hud.get_children():
		if c is PrepBoard:
			board = c
	assert_not_null(board, "the HUD has a prep board")
	board.refresh()
	assert_false(board.showing(), "staging: no pips")
	heist.start_heist()
	lvl.keyring.give("badge")
	lvl.room_roles.record([1, 2] as Array[int])
	board.refresh()
	assert_true(board.showing())
	assert_eq(PrepBoard.pip_states(PrepBoard.state_of(heist)), ["passed", "passed", "grey", "gold", "grey", "grey"] as Array[String])
	board.refresh(true)
	var text := board.board_text()
	assert_string_contains(text, "1 The staff line: passed")
	assert_string_contains(text, "4 The man-trap: a staff badge")
	assert_string_contains(text, "6 The bullion cage: nothing yet")
	heist.reset_state()
	assert_eq(lvl.room_roles.passed.size(), 0, "Play again: nothing passed")
	hud.free()
	await _free(heist)


func test_hidden_off_grand_bank() -> void:
	var heist = _heist("bank")
	heist.start_heist()
	assert_eq(PrepBoard.state_of(heist), {}, "the Branch Office has no board")
	var board := PrepBoard.new()
	add_child(board)
	board.refresh()
	assert_false(board.showing())
	board.free()
	await _free(heist)


func test_host_records_where_the_crew_stands() -> void:
	var heist = _heist("grand_bank")
	var lvl: GrandBankLevel = heist.level
	heist.start_heist()
	var me: Node3D = heist.players_root.get_child(0)
	me.global_position = lvl.to_global(lvl._m(Vector3(0, -3.7, -44)))  # the vault lobby: past the day gate
	lvl.room_roles._acc = 1.0
	lvl.room_roles._physics_process(0.0)
	assert_eq(Array(lvl.room_roles.passed), [1, 2])
	await _free(heist)


func _heist(level_id: String):
	var heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	var me := Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	me.global_position = Vector3(40, 0, 40)
	heist._swap_level(level_id)
	return heist


func _free(heist) -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)
