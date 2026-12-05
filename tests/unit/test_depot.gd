extends GutTest
## Ironclad Depot (#83): three trucks, one loaded; the spreader, the loud drill
## and the driver; the dispatch board. Rules: the M9 content spec.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var me: Node3D


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	var players := Node3D.new()
	add_child_autofree(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	heist._swap_level("depot")
	heist.reset_state()
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED


func _id() -> int:
	return me.name.to_int()


func _hold(id: String) -> void:
	for t in heist.get_tools():
		t.carried_by = _id() if t.tool_id == id else (0 if t.carried_by == _id() else t.carried_by)


func _truck(n: String) -> ArmoredTruck:
	return heist.level.obstacles["truck:" + n]


func _loaded() -> ArmoredTruck:
	return _truck(DepotLevel.TRUCK_NAMES[heist.level.loaded_index])


func _stand_at(o: Node3D) -> void:
	me.global_position = Vector3(o.global_position.x, 0.1, o.global_position.z + 1.2)


func test_registered_fourth() -> void:
	assert_eq(Levels.ORDER[5], "depot")
	assert_eq(heist.level.display_name(), "Ironclad Depot")
	assert_gt(SabotageTasks.for_level("depot").size(), 5)


func test_one_truck_loaded_with_four_crates() -> void:
	var loaded := 0
	for n in DepotLevel.TRUCK_NAMES:
		if _truck(n).loaded:
			loaded += 1
			assert_eq(_truck(n).locked_bags.size(), 4)
	assert_eq(loaded, 1)
	for b in _loaded().locked_bags:
		assert_false(b.is_pickable(), "locked in the truck")


func test_truck_needs_a_tool() -> void:
	var t := _loaded()
	_stand_at(t)
	assert_eq(t.get_interaction(t.interact_id, _id()).prompt, "Needs a hydraulic spreader")
	assert_true(t.get_interaction(t.interact_id, _id()).info_only)
	t.request_interact(t.interact_id)
	assert_false(t.open)


func test_spreader_is_quiet() -> void:
	var t := _loaded()
	_stand_at(t)
	_hold("spreader")
	assert_eq(t.get_interaction(t.interact_id, _id()).time, ArmoredTruck.SPREAD_TIME)
	watch_signals(heist)
	t.request_interact(t.interact_id)
	assert_true(t.open)
	for b in t.locked_bags:
		assert_true(b.is_pickable())
	assert_signal_emitted_with_parameters(heist, "heist_event", ["truck_opened", {"by": _id(), "truck": t.interact_id, "empty": false, "tool": "spreader"}])


func test_drill_is_loud_and_empty_trucks_say_so() -> void:
	var empty := _truck(DepotLevel.TRUCK_NAMES[(heist.level.loaded_index + 1) % 3])
	_stand_at(empty)
	_hold("drill")
	heist._guards[2].global_position = empty.global_position + Vector3(0, -1.25, 5)
	watch_signals(heist)
	empty.request_interact(empty.interact_id)
	assert_true(empty.open)
	assert_true(heist._guards[2].is_investigating(), "drilling a lock is loud")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["truck_opened", {"by": _id(), "truck": empty.interact_id, "empty": true, "tool": "drill"}])


func test_driver_opens_his_truck() -> void:
	var driver = heist.get_teller()
	assert_eq(driver.interact_id, "driver")
	assert_eq(driver.opens, _loaded(), "he opens the loaded one")
	var t := _loaded()
	me.global_position = t.global_position + Vector3(1.2, -1.15, 0.6)
	driver.global_position = t.global_position + Vector3(1.8, -1.25, 1.5)
	driver.escorted_by = _id()
	for i in 105:
		driver._step_escort(0.1)
	assert_true(t.open)
	assert_eq(HeistLog.alarm_source("The driver hit the panic button!"), "driver")


func test_dispatch_board_tells_everyone() -> void:
	var board: DispatchBoard = heist.level.obstacles.dispatch
	assert_eq(board.answer, DepotLevel.TRUCK_NAMES[heist.level.loaded_index])
	me.global_position = board.global_position + Vector3(0, -1.5, 1.2)
	watch_signals(heist)
	board.request_interact("dispatch")
	assert_true(board.open)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["dispatch_read", {"by": _id()}])
	assert_eq(board.get_interaction("dispatch", _id()), {}, "already read")
	heist.reset_state()
	assert_false(board.open, "Play again blanks it")


func test_variants_move_the_shipment() -> void:
	var seen := {}
	for s in [2, 4, 6, 8, 10, 12, 14, 16]:
		heist.layout_seed = s
		heist._swap_level("depot")
		seen[heist.level.loaded_index] = true
	assert_eq(seen.size(), 3, "every truck gets to be the loaded one")
