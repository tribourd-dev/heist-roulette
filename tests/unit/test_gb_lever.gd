extends GutTest
## Levers, errands and blackouts (#463, vault-routes spec section 2): a lever's
## window, cooldown and uses; it refuses in the alarm (and stops); its noise
## and its checker; an errand walks a guard (or a member of staff) somewhere,
## stands him there and puts him back, and ends the moment he sees the crew;
## blackouts extend, never stack; a running lever's hazards reach SlipTrip.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const AT := Vector3(-22, 0, -42)  # the canteen (unmirrored)


class TestLever:
	extends GBLever
	var applied := 0
	var ended := 0

	func build_look() -> void:
		target_body(lever_id, "Handle", Vector3(0, 1.0, 0), Vector3(0.4, 0.4, 0.4))

	func _apply(_by: int) -> void:
		applied += 1

	func _end() -> void:
		ended += 1

	func hazards() -> Array[Dictionary]:
		return [{"test_spill": true}]


var heist
var lvl: GrandBankLevel
var me: Node3D
var lever: TestLever
var events: Array = []


func before_all() -> void:
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	heist._swap_level("grand_bank")
	lvl = heist.level
	for n in heist.get_guards() + heist.get_civilians() + heist._cameras:
		n.process_mode = Node.PROCESS_MODE_DISABLED  # the tests step what they need
	lever = TestLever.new()
	lever.lever_id = "test_lever"
	lever.window = 10.0
	lever.cooldown = 5.0
	lever.uses = 2
	lever.noise = 8.0
	lever.checker = "GuardTea"
	lever.use_time = 1.0
	GBLever.add(lvl, lever, "TestLever", AT)
	lever.process_mode = Node.PROCESS_MODE_DISABLED
	lvl.errands.process_mode = Node.PROCESS_MODE_DISABLED
	heist.heist_event.connect(func(kind: String, data: Dictionary) -> void: events.append([kind, data]))


func after_all() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


func before_each() -> void:
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	me.global_position = Vector3(40, 0, 40)
	lever.applied = 0
	lever.ended = 0
	lvl.clock.elapsed = 0.0
	events.clear()


func _id() -> int:
	return me.name.to_int()


func _at(t: float) -> void:
	lvl.clock.elapsed = t
	lever.tick()


func _guard(n: String) -> Node3D:
	for g in lvl.guards:
		if str(g.name) == n:
			return g
	return null


func _kinds() -> Array:
	return events.map(func(e: Array) -> String: return e[0])


# --- Levers ------------------------------------------------------------------------------

func test_window_and_cooldown() -> void:
	assert_true(lever.ready())
	assert_true(lever.pull(_id()))
	assert_eq(lever.applied, 1)
	assert_true(lever.active())
	assert_eq(_kinds().count("lever_pulled"), 1)
	assert_eq(events[_kinds().find("lever_pulled")][1], {"by": _id(), "lever": "test_lever"})
	_at(9.9)
	assert_true(lever.active(), "still in its window")
	assert_almost_eq(lever.seconds_left(), 0.1, 0.01)
	assert_false(lever.pull(_id()), "running: not again")
	_at(10.0)
	assert_false(lever.active())
	assert_eq(lever.ended, 1, "the window's over")
	assert_true("lever_ended" in _kinds())
	_at(14.9)
	assert_false(lever.ready(), "cooling down")
	assert_eq(lever.get_interaction("test_lever", _id()).prompt, GBLever.COOLDOWN_TEXT)
	_at(15.0)
	assert_true(lever.ready())
	assert_eq(lever.get_interaction("test_lever", _id()), {"prompt": GBLever.PULL_TEXT, "time": 1.0})


func test_uses_run_out() -> void:
	assert_true(lever.pull(_id()))
	_at(15.0)
	assert_true(lever.pull(_id()))
	_at(30.0)
	assert_false(lever.pull(_id()), "two uses a heist")
	var info: Dictionary = lever.get_interaction("test_lever", _id())
	assert_eq(info.prompt, GBLever.USED_UP_TEXT)
	assert_eq(info.time, 0.0)
	assert_true(info.info_only)
	assert_eq(lever.applied, 2)


func test_lever_refuses_in_alarm() -> void:
	heist.state = heist.State.ALARM
	assert_eq(lever.get_interaction("test_lever", _id()).prompt, GBLever.REFUSE_TEXT)
	assert_true(lever.get_interaction("test_lever", _id()).info_only)
	assert_false(lever.pull(_id()))
	assert_eq(lever.applied, 0, "nothing happens")


func test_alarm_stops_a_running_lever() -> void:
	lever.pull(_id())
	_guard("GuardTea")._investigate_point = null  # he heard the pull from his round; that one is over
	_at(2.0)
	heist.state = heist.State.ALARM
	lever.tick()
	assert_eq(lever.ended, 1, "the alarm ends it at once")
	assert_false(lever.active())
	assert_false(_guard("GuardTea").is_investigating(), "nobody checks a lever in the alarm")


func test_noise_and_checker() -> void:
	var noises := []
	var on_noise := func(at: Vector3, r: float, _w: bool) -> void: noises.append([at, r])
	heist.noise_made.connect(on_noise)
	lever.pull(_id())
	heist.noise_made.disconnect(on_noise)
	assert_eq(noises.size(), 1)
	assert_eq(noises[0][1], 8.0, "an 8 m noise")
	assert_almost_eq(noises[0][0].distance_to(lever.spot()), 0.0, 0.01, "at the lever")
	var tea := _guard("GuardTea")
	tea._investigate_point = null  # he heard the pull from his round; that one is over
	_at(9.9)
	assert_false(tea.is_investigating())
	_at(10.0)
	assert_true(tea.is_investigating(), "the tea-round guard comes to look")


func test_checker_off_duty_falls_back_to_the_nearest() -> void:
	lever.checker = "Nobody"
	var g := lever.checker_guard()
	lever.checker = "GuardTea"
	assert_not_null(g)
	assert_ne(str(g.name), "")


func test_lever_hazards_only_while_active() -> void:
	assert_false({"test_spill": true} in lvl.set_pieces.hazards())
	lever.pull(_id())
	assert_true({"test_spill": true} in lvl.set_pieces.hazards(), "the spill reaches SlipTrip")
	_at(10.0)
	assert_false({"test_spill": true} in lvl.set_pieces.hazards())


func test_reset() -> void:
	lever.pull(_id())
	heist.reset_state()
	assert_eq(lever.used, 0)
	assert_false(lever.active())
	assert_eq(lever.ended, 1, "Play again mid-window ends the effect")
	heist.start_heist()
	assert_true(lever.ready())


# --- Errands -----------------------------------------------------------------------------

func test_errand_and_return() -> void:
	var tea := _guard("GuardTea")
	var route: Array[Vector3] = tea.waypoints.duplicate()
	var p := lvl._m(AT)
	lvl.errands.send(["GuardTea"] as Array[String], p, 5.0, "lunch")
	assert_true(lvl.errands.on_errand(tea))
	assert_eq(tea.waypoints, [p] as Array[Vector3], "he walks to the canteen")
	tea.global_position = p
	lvl.errands.step(0.2)
	lvl.errands.step(4.0)
	assert_true(lvl.errands.on_errand(tea), "he stands there")
	lvl.errands.step(1.1)
	assert_false(lvl.errands.on_errand(tea))
	assert_eq(tea.waypoints, route, "back on his own round")
	assert_eq(events[_kinds().find("errand_ended")][1], {"who": "GuardTea", "why": "lunch"})


func test_errand_ends_on_sight() -> void:
	var tea := _guard("GuardTea")
	var p := lvl._m(AT)
	tea.global_position = p + Vector3(0, 0, 3)
	tea.look_at(p + Vector3(0, 1.6, 0))
	lvl.errands.send(["GuardTea"] as Array[String], p, 30.0, "lunch")
	await wait_physics_frames(1)
	me.global_position = p
	assert_true(tea.can_spot(me), "he can see the masked player")
	lvl.errands.step(0.2)
	assert_false(lvl.errands.on_errand(tea), "he saw the crew: errand over")


func test_errand_skips_and_ends_for_the_knocked_out() -> void:
	var tea := _guard("GuardTea")
	var route: Array[Vector3] = tea.waypoints.duplicate()
	tea.knock_out(30.0)
	lvl.errands.send(["GuardTea"] as Array[String], lvl._m(AT), 5.0, "lunch")
	assert_false(lvl.errands.on_errand(tea), "out cold: no lunch")
	tea.reset()
	tea.waypoints = route
	lvl.errands.send(["GuardTea"] as Array[String], lvl._m(AT), 5.0, "lunch")
	tea.knock_out(30.0)
	lvl.errands.step(0.2)
	assert_false(lvl.errands.on_errand(tea), "knocked out mid-errand: it ends")
	assert_eq(tea.waypoints, route, "his round is back for when he wakes")
	tea.reset()


func test_staff_errand() -> void:
	var barista: Civilian = null
	for c in lvl.civilians:
		if str(c.name) == "Barista":
			barista = c
	var wander := barista.wander.duplicate()
	lvl.errands.send(["Barista"] as Array[String], lvl._m(AT), 5.0, "lunch")
	assert_eq(barista.wander, [lvl._m(AT)] as Array[Vector3])
	lvl.errands.end(barista)
	assert_eq(barista.wander, wander)


func test_alarm_ends_errands() -> void:
	var tea := _guard("GuardTea")
	lvl.errands.send(["GuardTea"] as Array[String], lvl._m(AT), 60.0, "lunch")
	heist.state = heist.State.ALARM
	lvl.errands.step(0.2)
	assert_false(lvl.errands.on_errand(tea))


func test_later_errand_wins_and_keeps_his_round() -> void:
	var tea := _guard("GuardTea")
	var route: Array[Vector3] = tea.waypoints.duplicate()
	lvl.errands.send(["GuardTea"] as Array[String], lvl._m(AT), 60.0, "lunch")
	lvl.errands.send(["GuardTea"] as Array[String], lvl._m(Vector3(0, 0, -10)), 20.0, "crash")
	assert_eq(lvl.errands.errand_of(tea), "crash")
	lvl.errands.end(tea)
	assert_eq(tea.waypoints, route, "his own round, not the first errand's")


func test_send_nearest_along() -> void:
	var hall := _guard("GuardHall")
	var at: Vector3 = hall.global_position + Vector3(1, 0, 0)
	lvl.errands.send_nearest_along(12.0, at, 1, 30.0, "donuts")
	lvl.errands.step(0.2)
	var sent := 0
	for g in lvl.guards:
		if lvl.errands.on_errand(g):
			sent += 1
	assert_eq(sent, 1, "the next guard to pass, only one")
	lvl.errands.reset()


func test_reset_puts_everyone_back() -> void:
	var tea := _guard("GuardTea")
	var route: Array[Vector3] = tea.waypoints.duplicate()
	lvl.errands.send(["GuardTea"] as Array[String], lvl._m(AT), 60.0, "lunch")
	heist.reset_state()
	assert_false(lvl.errands.on_errand(tea))
	assert_eq(tea.waypoints, route)


# --- Blackouts ---------------------------------------------------------------------------

func test_blackouts_extend_not_stack() -> void:
	assert_gt(lvl.cameras.size(), 0)
	GBLever.blind_cameras(lvl, 10.0)
	GBLever.blind_cameras(lvl, 4.0)
	for c in lvl.cameras:
		assert_eq(c.jammed_left, 10.0, "the later end, not 14")
		assert_true(c.is_jammed())
		c.jammed_left -= 5.0  # five seconds on
	GBLever.blind_cameras(lvl, 20.0)
	for c in lvl.cameras:
		assert_eq(c.jammed_left, 20.0, "until second 25")
		c.jammed_left = 0.0
	var laser: BlinkingLaser = lvl.get_node("CartHatchLaser")
	GBLever.lasers_off(lvl, 30.0)
	GBLever.lasers_off(lvl, 10.0)
	assert_eq(laser.off_left, 30.0)
	assert_false(laser.lit(), "dark whatever the blink")
	heist.reset_state()
	assert_eq(laser.off_left, 0.0, "Play again: back on")
