extends GutTest
## The planning board (#206): the host hires help in staging; it's set up
## when the heist starts and paid out of every cut.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var plan: Planning


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	var me := FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	plan = heist.get_planning()


func test_the_host_hires_in_staging() -> void:
	var info := plan.get_interaction("plan:inside_man", 1)
	assert_eq(info.prompt, "Hire the inside man (15% of the take)")
	plan.toggle("inside_man")
	assert_true(plan.is_hired("inside_man"))
	assert_eq(plan.get_interaction("plan:inside_man", 1).prompt, "Cancel the inside man")
	assert_true(plan.get_interaction("plan:inside_man", 2).get("info_only", false), "only the host")
	plan.toggle("inside_man")
	assert_false(plan.is_hired("inside_man"))


func test_hires_are_set_up_when_the_heist_starts() -> void:
	for id in Planning.ORDER:
		plan.toggle(id)
	assert_almost_eq(plan.total_share(), 0.30, 0.001)
	heist.start_heist()
	assert_true(heist.office_door_open, "inside man")
	assert_false(heist.get_pay_phone().works(), "phone tap")
	assert_false(heist.get_tape_recorder().recording(), "cleaner")
	assert_eq(plan.get_interaction("plan:cleaner", 1), {}, "no hiring mid-heist")


func test_play_again_keeps_the_hires() -> void:
	plan.toggle("phone_tap")
	heist.start_heist()
	heist.restart_heist()
	assert_true(heist.get_pay_phone().works(), "reset for staging")
	heist.start_heist()
	assert_false(heist.get_pay_phone().works(), "and set up again")


func test_a_new_target_clears_them() -> void:
	plan.toggle("cleaner")
	heist.set_level("jewelry")
	assert_false(plan.is_hired("cleaner"))
	assert_almost_eq(plan.total_share(), 0.0, 0.001)


func test_no_inside_man_at_the_depot_and_no_board_in_training() -> void:
	heist.set_level("depot")
	assert_false(plan.available("inside_man"))
	assert_true(plan.available("phone_tap"))
	heist.set_level("training")
	for id in Planning.ORDER:
		assert_false(plan.available(id), id)


func test_hired_help_comes_out_of_the_cut() -> void:
	var ctx := {"state": 3, "cash": 10000, "saboteur": -1, "escaped_ids": [2], "crew_ids": [2]}
	var base: int = Progression.payout(2, ctx).total
	ctx["hired_share"] = 0.15
	assert_eq(base - Progression.payout(2, ctx).total, 1500)
	ctx["state"] = 4
	var failed: int = Progression.payout(2, ctx).total
	ctx.erase("hired_share")
	assert_eq(Progression.payout(2, ctx).total, failed, "a failed job costs nothing")


func test_the_brief_lists_the_hires() -> void:
	plan.toggle("phone_tap")
	assert_true(heist.brief()[-1].begins_with("HIRED: Phone tap"))
	assert_almost_eq(float(Roles.payout_context(2, {"state": 3}, {}, heist).hired_share), 0.05, 0.001)
