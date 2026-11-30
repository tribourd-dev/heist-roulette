extends GutTest
## Mobile phones (#205): one civilian per real target carries a phone. They
## call on the spot when they run for help, sneak a call when tied and left
## alone, and a frisk (F) takes the phone.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const T := preload("res://scripts/gameplay/objective_tracker.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: Node3D
var civ: Civilian


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist._cameras:
		c.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	civ = _carrier()
	me.global_position = civ.global_position + Vector3(0, 0, 1.2)
	await wait_physics_frames(1)


func _carrier() -> Civilian:
	for c in heist.get_civilians():
		if c.has_phone:
			return c
	return null


func _id() -> int:
	return me.name.to_int()


func test_exactly_one_carrier_on_every_real_target() -> void:
	for id in ["bank", "jewelry", "casino", "depot", "chemical", "museum", "mansion", "marina"]:
		heist._swap_level(id)
		var n := 0
		for c in heist.get_civilians():
			n += 1 if c.has_phone else 0
		assert_eq(n, 1, id)
	heist._swap_level("training")
	for c in heist.get_civilians():
		assert_false(c.has_phone, "no phones in training")


func test_a_carrier_calls_on_the_spot_instead_of_running() -> void:
	civ.cstate = Civilian.CState.RUN
	var at := civ.global_position
	civ._think(0.1, 0)
	assert_eq(civ.cstate, Civilian.CState.CALL)
	for i in 45:
		civ._think(0.1, 0)
	assert_true(heist.is_alarm())
	assert_eq(heist.alarm_reason, Civilian.MOBILE_ALARM_TEXT)
	assert_almost_eq(civ.global_position.distance_to(at), 0.0, 0.05, "didn't go anywhere")


func test_grabbing_a_caller_stops_the_call() -> void:
	civ.cstate = Civilian.CState.RUN
	civ._think(0.1, 0)
	civ.set_held(_id())
	for i in 50:
		civ._think(0.1, 0)
	assert_false(heist.is_alarm())


func test_a_tied_carrier_sneaks_a_call_when_left_alone() -> void:
	civ.set_tied(true)
	me.global_position = civ.global_position + Vector3(10, 0, 0)
	for i in int(Civilian.SNEAK_DELAY * 10) + 2:
		civ._think(0.1, 0)
	assert_true(civ.sneaking_call)
	for i in int(PayPhone.CALL_TIME * 10) + 2:
		civ._think(0.1, 0)
	assert_true(heist.is_alarm())


func test_watching_a_tied_carrier_keeps_them_quiet() -> void:
	civ.set_tied(true)
	for i in int(Civilian.SNEAK_DELAY * 10) + 20:
		civ._think(0.1, 0)
	assert_false(civ.sneaking_call)
	assert_false(heist.is_alarm())


func test_frisking_takes_the_phone() -> void:
	heist.request_mask_up()
	civ.set_tied(true)
	var td: Takedowns = heist.get_takedowns()
	var info := td.get_takedown("civ:" + civ.name, _id())
	assert_eq(info.get("kind", ""), "frisk")
	watch_signals(heist)
	td.request_action_start("civ:" + civ.name)
	for i in 12:
		td._host_step(0.1)
	assert_false(civ.has_phone)
	assert_true(civ.phone_taken)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["frisked", {"by": _id(), "civilian": str(civ.name), "found": true}])
	assert_eq(td.get_takedown("civ:" + civ.name, _id()), {}, "once is enough")
	me.global_position = civ.global_position + Vector3(10, 0, 0)
	for i in int(Civilian.SNEAK_DELAY * 10) + 60:
		civ._think(0.1, 0)
	assert_false(heist.is_alarm(), "nothing to call with")


func test_frisking_someone_without_a_phone() -> void:
	var other: Civilian = null
	for c in heist.get_civilians():
		if not c.has_phone:
			other = c
	other.set_tied(true)
	assert_false(other.frisk())
	assert_true(other.frisked)
	assert_false(other.phone_taken)


func test_frisking_mid_call_stops_it() -> void:
	civ.set_tied(true)
	me.global_position = civ.global_position + Vector3(10, 0, 0)
	for i in int(Civilian.SNEAK_DELAY * 10) + 2:
		civ._think(0.1, 0)
	civ.frisk()
	for i in 60:
		civ._think(0.1, 0)
	assert_false(heist.is_alarm())


func test_play_again_gives_the_phone_back() -> void:
	civ.frisk()
	heist.restart_heist()
	assert_true(civ.has_phone)
	assert_false(civ.frisked)


func test_pickpocket() -> void:
	var f := T.new_facts()
	T.record(f, "frisked", {"by": 2, "civilian": "C", "found": false})
	assert_false(T.evaluate("pickpocket", 2, f, {"state": 3, "escaped_ids": [2]}, [2]))
	T.record(f, "frisked", {"by": 2, "civilian": "D", "found": true})
	assert_true(T.evaluate("pickpocket", 2, f, {"state": 3, "escaped_ids": [2]}, [2]))
