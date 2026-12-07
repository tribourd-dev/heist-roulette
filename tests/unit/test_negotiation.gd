extends GutTest
## Hostage negotiation (#204): releasing tied hostages outside buys police
## time; the negotiator's demands reward or punish.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const T := preload("res://scripts/gameplay/objective_tracker.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: Node3D
var neg: Negotiation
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
	neg = heist.get_negotiation()
	neg.process_mode = Node.PROCESS_MODE_DISABLED  # the tests step it
	civ = heist.get_civilians()[0]
	heist.raise_alarm("test")
	me.global_position = Vector3(0, 0, 2)
	await wait_physics_frames(1)


func _tie_outside() -> void:
	civ.set_tied(true)
	civ.global_position = Vector3(0, 0, 2.5)


func test_a_tied_hostage_left_outside_is_released() -> void:
	watch_signals(heist)
	_tie_outside()
	var before: float = heist.time_left
	neg.step(0.1)
	assert_true(civ.is_released())
	assert_almost_eq(heist.time_left, before + Negotiation.RELEASE_TIME, 0.01)
	assert_lt(civ.global_position.y, -10.0, "gone from the level")
	assert_signal_emitted_with_parameters(heist, "heist_event",
		["hostage_released", {"by": me.name.to_int(), "civilian": str(civ.name), "demanded": false}])


func test_nobody_is_released_inside_or_while_carried() -> void:
	civ.set_tied(true)
	civ.global_position = Vector3(0, 0, -3)
	neg.step(0.1)
	assert_false(civ.is_released(), "inside")
	civ.global_position = Vector3(0, 0, 2.5)
	heist.get_limp_bodies().pick_up_target(me.name.to_int(), "civ:" + str(civ.name))
	assert_ne(heist.carrying(me.name.to_int()), "", "picked up")
	neg.step(0.1)
	assert_false(civ.is_released(), "still in someone's arms")


func test_no_releases_before_the_alarm() -> void:
	heist.reset_state()
	heist.start_heist()
	_tie_outside()
	neg._physics_process(0.1)
	assert_false(civ.is_released())


func test_the_negotiator_demands_a_hostage() -> void:
	civ.set_tied(true)
	neg.step(Negotiation.DEMAND_DELAY - 0.5)
	assert_eq(neg.demand_left, 0.0)
	neg.step(1.0)
	assert_almost_eq(neg.demand_left, Negotiation.DEMAND_TIME, 0.01)
	assert_true(neg.banner_lines()[0].begins_with("NEGOTIATOR"))


func test_meeting_a_demand_pays_more() -> void:
	civ.set_tied(true)
	neg.step(Negotiation.DEMAND_DELAY + 0.1)
	var before: float = heist.time_left
	civ.global_position = Vector3(0, 0, 2.5)
	neg.step(0.1)
	assert_almost_eq(heist.time_left, before + Negotiation.DEMAND_RELEASE_TIME, 0.01)
	assert_eq(neg.demand_left, 0.0)


func test_ignoring_a_demand_costs_time() -> void:
	civ.set_tied(true)
	neg.step(Negotiation.DEMAND_DELAY + 0.1)
	var before: float = heist.time_left
	neg.step(Negotiation.DEMAND_TIME + 0.1)
	assert_almost_eq(heist.time_left, before - Negotiation.DEMAND_PENALTY, 0.01)
	neg.step(Negotiation.DEMAND_GAP - 1.0)
	assert_eq(neg.demand_left, 0.0, "a break before the next demand")
	neg.step(1.5)
	assert_gt(neg.demand_left, 0.0, "the next demand")


func test_no_demand_without_hostages() -> void:
	neg.step(Negotiation.DEMAND_DELAY + 5.0)
	assert_eq(neg.demand_left, 0.0)


func test_play_again_brings_released_hostages_back() -> void:
	_tie_outside()
	neg.step(0.1)
	heist.restart_heist()
	assert_false(civ.is_released())
	assert_eq(neg.released, 0)
	assert_gt(civ.global_position.y, -1.0)


func test_no_negotiator_in_training() -> void:
	heist._swap_level("training")
	assert_false(heist.get_negotiation().enabled())


func test_deal_maker() -> void:
	var f := T.new_facts()
	T.record(f, "hostage_released", {"by": 2, "civilian": "C", "demanded": false})
	assert_false(T.evaluate("deal_maker", 2, f, {"state": 3, "escaped_ids": [2]}, [2]))
	T.record(f, "hostage_released", {"by": 2, "civilian": "D", "demanded": true})
	assert_true(T.evaluate("deal_maker", 2, f, {"state": 3, "escaped_ids": [2]}, [2]))
