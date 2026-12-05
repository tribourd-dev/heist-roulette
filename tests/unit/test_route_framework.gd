extends GutTest
## The route framework off the Grand Bank (#606, High Street spec section 6):
## the prep board, the map item and view, the manual's photos and the route
## tracker ask the Level interface (room_table, vault_layers, layer_answers,
## held_answers, layers_passed, room_code_at, role_spot, send_errand) instead
## of GrandBankLevel. A plain level answers "none"; the Grand Bank answers with
## its own tables, exactly as before; a stand-in level with four layers and
## High Street's room table drives the same board, map and tracker.


## A level with four layers and High Street's room table, as High Street will be.
class FourLayers:
	extends Level
	var keys: Array = []
	var passed: Array[int] = []

	func room_table() -> Script:
		return HSRooms

	func floor_name(k: int) -> String:
		return "Storey %d" % k

	func map_style(kind: String) -> String:
		return "void" if kind in ["void", "crawl"] else ("open" if kind in ["open", "outdoor"] else "room")

	func vault_layers() -> Dictionary:
		return {1: {"name": "The staff side"}, 2: {"name": "The checkpoint"}, 3: {"name": "The time lock"}, 4: {"name": "The vault door"}}

	func layer_answers(layer: int) -> Array[String]:
		var a: Array[String] = []
		a.assign({1: ["staff_badge", "lockpicks"], 2: ["day_gate_key"], 3: ["override_code", "drill"], 4: ["combination"]}[layer])
		return a

	func answer_name(id: String) -> String:
		return {"staff_badge": "a staff badge", "day_gate_key": "the day-gate key"}.get(id, "")

	func has_route_state() -> bool:
		return true

	func held_answers() -> Dictionary:
		return {"keys": keys, "notes": []}

	func layers_passed() -> Array[int]:
		return passed


func _four() -> FourLayers:
	var l := FourLayers.new()
	autofree(l)
	return l


func test_a_plain_level_has_no_route_framework() -> void:
	var l := Level.new()
	autofree(l)
	assert_null(l.room_table(), "no map")
	assert_true(l.vault_layers().is_empty(), "no layers: no prep board")
	assert_false(l.has_route_state())
	assert_eq(l.room_code_at(Vector3.ZERO), "", "no rooms")
	assert_eq(l.role_spot("SEC"), Vector3.INF)
	assert_false(l.send_errand(null, Vector3.ZERO, 1.0, "x"), "no errands")
	assert_eq(l.answer_name("badge"), "")


func test_the_grand_bank_answers_with_its_own_tables() -> void:
	var g := GrandBankLevel.new()
	autofree(g)
	assert_eq(g.room_table(), GrandBankRooms)
	assert_eq(g.vault_layers(), GBRoomRoles.LAYER_NAMES)
	for layer in range(1, 7):
		assert_eq(g.layer_answers(layer), GBRoomRoles.answers_for(layer), "layer %d" % layer)
	assert_eq(g.map_style(GrandBankRooms.BALCONY), "open")
	assert_eq(g.map_style(GrandBankRooms.SHAFT), "void")
	assert_eq(g.map_style(GrandBankRooms.WELL), "well", "a well is hatched but named")
	assert_eq(g.map_title(), "THE GRAND BANK")
	assert_eq(g.floor_name(-2), GBLandmarks.LEVELS[0])
	assert_eq(PrepBoard.answer_name("badge", g), GBKeyring.name_of("badge"))
	assert_eq(PrepBoard.answer_name("drill", g), I18n.t(Tools.DEFS.drill.name), "a van tool: the board names it")
	assert_false(g.has_route_state(), "no keyring until it's built")


func test_the_prep_board_draws_any_levels_layers() -> void:
	var l := _four()
	var st := {"keys": ["staff_badge"], "notes": [], "tools": ["drill"], "levers": {}, "passed": [] as Array[int],
		"layers": l.vault_layers(), "answers": {}, "level": l}
	for layer: int in l.vault_layers():
		st.answers[layer] = l.layer_answers(layer)
	assert_eq(PrepBoard.pip_states(st), ["gold", "grey", "gold", "grey"] as Array[String], "four pips, not six")
	st.passed = [1, 2] as Array[int]
	assert_eq(PrepBoard.pip_states(st), ["passed", "passed", "gold", "grey"] as Array[String])
	var rows := PrepBoard.rows(st)
	assert_eq(rows.size(), 4)
	assert_eq(rows[3].name, "The vault door")
	assert_eq(PrepBoard.rows({"keys": ["staff_badge"], "notes": [], "tools": [], "levers": {}, "passed": [],
		"layers": l.vault_layers(), "answers": {1: l.layer_answers(1)}, "level": l})[0].answers,
		["a staff badge"] as Array[String], "the level's own name for its key")


func test_the_map_reads_the_levels_room_table() -> void:
	var sheet := Rect2(100, 50, 400, 300)
	var plan: Rect2 = HSRooms.PLAN
	assert_eq(MapView.to_screen(plan.position, sheet, HSRooms), sheet.position + Vector2(MapView.PAD, MapView.PAD + MapView.TITLE_H),
		"High Street's north-west corner")
	assert_eq(MapView.floor_of(50.0, HSRooms), HSRooms.HIGHEST, "clamped to High Street's storeys")
	assert_eq(MapView.floor_of(50.0), GrandBankRooms.HIGHEST, "the Grand Bank's by default")
	assert_false(ManualPhotos.room_of("HAL", HSRooms).is_empty(), "a High Street room to photograph")
	assert_eq(ManualPhotos.room_of("HAL", HSRooms).name, "The hall")
	assert_eq(ManualPhotos.table_of(_four()), HSRooms)
	assert_null(ManualPhotos.table_of(null))


func test_the_tracker_reads_any_level() -> void:
	var l := _four()
	assert_eq(l.room_code_at(Vector3(0, 0.1, -6)), "HAL", "a point in the hall")
	l.mirrored = true
	assert_eq(l.room_code_at(Vector3(0, 0.1, -6)), "HAL", "mirrored: x flips")
	var t := GBRouteTracker.new()
	autofree(t)
	t.lvl = l
	assert_true(t.route().is_empty(), "no route chosen")
	var steps := [{"id": "badge", "layer": 1, "done": {"kind": "key", "id": "staff_badge"}},
		{"id": "pass", "layer": 2, "done": {"kind": "layer", "layer": 2}}]
	var out := GBRouteTracker.evaluate(steps, {"keys": l.held_answers().keys, "passed": l.layers_passed()},
		PackedInt32Array(), PackedInt32Array())
	assert_eq(out.current, 0, "nothing held yet")
	l.keys = ["staff_badge"]
	l.passed = [1, 2] as Array[int]
	out = GBRouteTracker.evaluate(steps, {"keys": l.held_answers().keys, "passed": l.layers_passed()},
		PackedInt32Array(), PackedInt32Array())
	assert_eq(Array(out.done), [0, 1], "both steps by the book")


func test_an_unknown_room_has_no_tray_spot() -> void:
	var g := GrandBankLevel.new()
	autofree(g)
	assert_eq(g.role_spot("NOPE"), Vector3.INF, "an unknown room: no spot (the tray falls back to the rack)")
	assert_ne(g.role_spot("SEC"), Vector3.INF, "the security room's tray")
