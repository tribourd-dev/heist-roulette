extends GutTest
## Tutorial part 1 matches a real heist: casing unmasked (a STAFF ONLY bay that
## gets you noticed, then masking up), beating a guard's warning, dragging a body
## out of sight, the score line, and Advanced training offered at the end.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var tut: Tutorial
var me: Node3D


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	tut = Tutorial.new()
	tut.heist = heist
	add_child_autofree(tut)


func after_each() -> void:
	Network.tutorial_part = 1


func _id() -> int:
	return me.name.to_int()


func _goto(id: String) -> void:
	tut._enter(tut._index_of(id))


func _guard() -> Node:
	return heist.get_guards()[0]


func _started() -> void:
	me.global_position = Vector3(0, 0.1, 5.4)  # at the van
	heist.start_heist()


# --- The step list ---------------------------------------------------------------------

func test_part_one_steps_in_order() -> void:
	var ids := []
	for s in Tutorial.PART1:
		ids.append(s.id)
	assert_eq(ids, ["start", "case", "mask", "lockpicks", "camera", "sightline", "vault", "bag", "take",
		"tie", "body", "untie", "alarm", "reveal_1"])


# --- Casing ----------------------------------------------------------------------------

func test_part_one_starts_unmasked_with_the_tapes_gone() -> void:
	_started()
	assert_eq(tut.current().id, "case")
	assert_true(heist.is_unmasked(_id()), "a real heist starts with casing")
	assert_false(heist.get_tape_recorder().recording(), "tapes are Advanced training's lesson")


func test_staff_only_bay_is_trespassing_only_unmasked() -> void:
	_started()
	me.global_position = Vector3(6, 0.1, -3)
	assert_true(heist.trespassing(_id()), "the STAFF ONLY bay")
	me.global_position = Vector3(0, 0.1, -3)
	assert_false(heist.trespassing(_id()), "the shop floor is public")
	me.global_position = Vector3(6, 0.1, -3)
	heist.unmasked_ids = PackedInt32Array()
	assert_false(heist.trespassing(_id()), "masked, it's not trespassing: it's robbery")


## Freeze the guard facing +x at the west end of his rail, cameras off: only he watches.
func _guard_looking_east() -> Node:
	var g := _guard()
	g.set_physics_process(false)
	g.global_position = Vector3(3, 0, -5.5)
	g.rotation.y = -PI / 2.0  # forward (-z) turned to +x
	heist.cameras_on = false
	return g


func test_case_step_needs_a_watcher_that_sees_you() -> void:
	_started()
	var g := _guard_looking_east()
	me.global_position = Vector3(6, 0.1, -5.5)  # in the bay, 3 m in front of him
	await wait_physics_frames(2)
	assert_true(g.can_spot(me), "test setup: he can see you")
	tut._process(1.0)
	assert_eq(tut.current().id, "case", "nobody's noticed yet")
	g.suspicion = Tutorial.CASE_NOTICED + 0.05
	tut._process(0.1)
	assert_eq(tut.current().id, "mask")


func test_a_meter_filling_on_something_else_doesnt_count() -> void:
	_started()
	var g := _guard_looking_east()
	me.global_position = Vector3(11, 0.1, -3)  # in the bay, but behind the pole: not where he's looking
	g.rotation.y = PI / 2.0  # facing west, his back to you
	await wait_physics_frames(2)
	assert_false(g.can_spot(me), "test setup: he can't see you")
	g.suspicion = 0.9
	tut._process(1.0)
	assert_eq(tut.current().id, "case", "his meter isn't about you")


func test_case_step_doesnt_count_the_public_floor() -> void:
	_started()
	me.global_position = Vector3(0, 0.1, -3)
	_guard().suspicion = 0.9  # (whatever he's looking at, it isn't you trespassing)
	tut._process(1.0)
	assert_eq(tut.current().id, "case")


func test_masking_up_finishes_the_mask_step() -> void:
	_started()
	_goto("mask")
	me.global_position = Vector3(-9, 0.1, 1.5)  # outside, round the corner
	heist.request_mask_up()
	assert_false(heist.is_unmasked(_id()))
	assert_eq(tut.current().id, "lockpicks")


func test_masking_up_early_skips_the_casing_lesson() -> void:
	_started()
	heist.request_mask_up()
	assert_eq(tut.current().id, "lockpicks", "masked already: no casing to do")
	assert_string_contains(I18n.show(tut.prompt_text), "Masked already")


func test_skipping_the_mask_step_masks_you() -> void:
	_started()
	_goto("mask")
	tut.skip_step()
	assert_eq(tut.current().id, "lockpicks")
	assert_false(heist.is_unmasked(_id()), "unmasked you can't pick a lock: never stuck")


# --- The guard's warning -------------------------------------------------------------------

func test_warning_beaten_rule() -> void:
	assert_false(Tutorial.warning_beaten(false, [[0.0, 0.0]], false), "he has to have warned you")
	assert_false(Tutorial.warning_beaten(true, [[0.4, 0.3]], false), "still warning")
	assert_false(Tutorial.warning_beaten(true, [[0.8, 0.0]], false), "still on edge: he'd warn again")
	assert_false(Tutorial.warning_beaten(true, [[0.0, 0.0]], true), "an alarm isn't beating it")
	assert_true(Tutorial.warning_beaten(true, [[0.4, 0.0], [0.0, 0.0]], false))


func test_sightline_step_needs_a_warning_then_calm() -> void:
	_started()
	heist.unmasked_ids = PackedInt32Array()
	_goto("sightline")
	tut._process(1.0)
	assert_eq(tut.current().id, "sightline", "no warning yet: nothing beaten")
	_guard().warning = 0.4
	tut._process(0.1)
	assert_eq(tut.current().id, "sightline", "still warning")
	_guard().warning = 0.0
	_guard().suspicion = 0.8
	tut._process(0.1)
	assert_eq(tut.current().id, "sightline", "still on edge")
	_guard().suspicion = 0.3
	tut._process(0.1)
	assert_eq(tut.current().id, "vault")


func test_a_leftover_warning_doesnt_count() -> void:
	_started()
	heist.unmasked_ids = PackedInt32Array()
	_guard().set_physics_process(false)
	_guard().warning = 0.3  # still warning from before the step
	_goto("sightline")
	tut._process(1.0)
	_guard().warning = 0.0
	_guard().suspicion = 0.0
	tut._process(0.1)
	assert_eq(tut.current().id, "sightline", "a warning from before the step isn't one you beat")
	_guard().warning = 0.4  # now a new one
	tut._process(0.1)
	_guard().warning = 0.0
	tut._process(0.1)
	assert_eq(tut.current().id, "vault")


func test_snooping_alarm_says_it_counts() -> void:
	_started()
	_goto("mask")
	heist.raise_alarm(heist.SNOOPING_ALARM_TEXT)
	assert_string_starts_with(I18n.show(tut.prompt_text), "Caught snooping!")


func test_an_alarm_resets_the_sightline_step() -> void:
	_started()
	heist.unmasked_ids = PackedInt32Array()
	_goto("sightline")
	_guard().warning = 0.4
	tut._process(1.0)
	# The real order: the warning fills, the alarm goes off, the tutorial looks
	# (the guard hasn't cleared his warning yet), then it's called off.
	_guard().warning = 1.0
	heist.raise_alarm("A guard spotted the crew!")
	tut._process(0.1)
	await wait_seconds(3.3)  # _calm_alarm
	assert_false(heist.is_alarm(), "called off")
	_guard().warning = 0.0
	_guard().suspicion = 0.0
	tut._process(0.1)
	assert_eq(tut.current().id, "sightline", "getting caught isn't beating the warning")


func test_sightline_turns_the_camera_off() -> void:
	_started()
	heist.unmasked_ids = PackedInt32Array()
	_goto("sightline")
	assert_false(heist.cameras_on, "even if the camera step was skipped: the lesson is the guard")


func test_sightline_with_the_guard_out_doesnt_stick() -> void:
	_started()
	heist.unmasked_ids = PackedInt32Array()
	_goto("sightline")
	_guard().knock_out(60.0)
	tut._process(1.0)
	assert_eq(tut.current().id, "vault")


# --- The body ----------------------------------------------------------------------------

func test_body_hidden_rule() -> void:
	assert_false(Tutorial.body_hidden(false, false, [[0.0, 0.0]]), "you have to drag it")
	assert_false(Tutorial.body_hidden(true, true, [[0.0, 0.0]]), "still in his view")
	assert_false(Tutorial.body_hidden(true, false, [[1.0, 0.5]]), "his warning hasn't faded")
	assert_true(Tutorial.body_hidden(true, false, [[0.1, 0.0]]))


func test_body_by_the_door_is_seen_from_his_beat() -> void:
	_started()
	heist.unmasked_ids = PackedInt32Array()
	_goto("body")
	var m: Civilian = tut._mannequin()
	await wait_physics_frames(2)  # the level's walls in the physics space
	m.global_position = Vector3(-1.5, 0, 1.1)  # just outside the door: in line with the rail
	assert_true(tut._body_in_view(m), "he'd see it as he paces")
	m.global_position = Vector3(-8, 0, 2.0)  # round the corner
	assert_false(tut._body_in_view(m), "the wall hides it from all of his beat")
	m.global_position = Vector3(-10, 0, -2.5)  # back in its corner
	assert_false(tut._body_in_view(m), "too far from anywhere on his beat")
	m.global_position = Tutorial.BODY_SPOT
	assert_true(tut._body_in_view(m), "where Mouse props it, he'll see it")


func test_body_spot_is_out_of_the_pole_cameras_range() -> void:
	var cam: Node3D = get_tree().get_nodes_in_group("security_cameras")[0]
	assert_gt(Vector2(cam.global_position.x - Tutorial.BODY_SPOT.x, cam.global_position.z - Tutorial.BODY_SPOT.z).length(),
		cam.RANGE, "Rook's camera mustn't turn the body lesson into a camera alarm")


func test_body_step_props_the_tied_mannequin_in_view() -> void:
	_started()
	heist.unmasked_ids = PackedInt32Array()
	_goto("body")
	var m: Civilian = tut._mannequin()
	assert_eq(m.cstate, Civilian.CState.TIED, "tied, even if the tie step was skipped")
	assert_almost_eq(m.global_position.x, Tutorial.BODY_SPOT.x, 0.01)
	assert_true(m in heist.get_bodies(), "a guard who sees it warns")
	tut._process(1.0)
	assert_eq(tut.current().id, "body", "nobody dragged it yet")


func test_body_step_done_once_dragged_out_of_sight() -> void:
	_started()
	heist.unmasked_ids = PackedInt32Array()
	_goto("body")
	var m: Civilian = tut._mannequin()
	me.global_position = m.global_position + Vector3(0.8, 0, 0)
	heist.request_take_target("civ:" + m.name)
	assert_eq(heist.get_hostages().dragging(_id()), "civ:" + m.name)
	m.global_position = Vector3(-10, 0, -2.5)  # dragged back to its corner, out of his range
	me.global_position = Vector3(-11, 0.1, -2.0)
	_guard().warning = 0.0
	_guard().suspicion = 0.0
	tut._process(1.0)
	assert_eq(tut.current().id, "untie")
	assert_eq(heist.get_hostages().dragging(_id()), "", "hands free for untying Ace")


# --- The score line ------------------------------------------------------------------------

func test_score_line_is_taught_in_part_one() -> void:
	assert_eq(heist.score_line(), 2500, "a quarter of the warehouse's $11,000, rounded down")
	_goto("bag")
	assert_string_contains(I18n.show(tut.prompt_text), "$" + HeistScript.money(2500))
	assert_string_contains(I18n.show(tut.prompt_text), "SCORE LINE")


func test_score_line_off_outside_the_tutorial() -> void:
	tut.free()
	assert_false(heist.practice_score_line)
	assert_eq(heist.score_line(), 0, "the practice warehouse alone: any getaway counts")


func test_short_getaway_is_short_in_the_tutorial() -> void:
	_started()
	assert_false(heist.haul_ok(), "nothing secured: under the score line")


# --- Advanced training, next ------------------------------------------------------------------

func test_advanced_training_offered_and_started_in_session() -> void:
	for i in Tutorial.PART1.size() + Tutorial.PART2.size():
		tut.skip_step()
	assert_true(tut.finished)
	assert_true(tut.offer_advanced, "the natural next step")
	assert_string_contains(I18n.show(tut.prompt_text), "Advanced training")
	tut.request_skip()
	assert_eq(tut.part, 3)
	assert_false(tut.finished)
	assert_eq(tut.current().id, "adv_start")
	assert_true(Network.bot_ids.is_empty(), "the bots clock off")
	assert_false(heist.practice_score_line, "part 3 is masks and tapes")
	assert_false(tut.offer_advanced)


func test_playing_again_ends_the_offer_and_the_score_line() -> void:
	for i in Tutorial.PART1.size() + Tutorial.PART2.size():
		tut.skip_step()
	assert_false(heist.practice_score_line, "finished: free practice from here")
	heist.restart_heist()
	heist.start_heist()
	assert_false(tut.offer_advanced, "played again instead: no F2 surprise later")
	tut.request_skip()
	assert_eq(tut.part, 2, "nothing restarts")


func test_skipped_loot_steps_dont_fail_the_getaway() -> void:
	_started()
	heist.unmasked_ids = PackedInt32Array()
	_goto("alarm")
	assert_true(heist.haul_ok(), "the bag steps were skipped: the score line steps aside")


func test_no_offer_mid_tutorial() -> void:
	_goto("vault")
	tut.request_skip()  # can't skip yet either
	assert_eq(tut.part, 1)
	assert_eq(tut.current().id, "vault")


func test_tutorial_talks_on_the_results_panel() -> void:
	var results := ResultsScreen.new()
	add_child_autofree(results)
	results.show()
	for i in Tutorial.PART1.size() + Tutorial.PART2.size():
		tut.skip_step()
	tut._draw_ui()
	assert_false(tut._ui.visible, "not under the panel")
	assert_true(results.note_label().visible)
	assert_string_contains(results.note_label().text, "Advanced training")
	assert_true(results.extra_button().visible, "the next step, as a button")
	results.extra_button().pressed.emit()
	assert_eq(tut.part, 3)
	results.hide()
	tut._draw_ui()
	assert_true(tut._ui.visible)
	assert_false(results.note_label().visible)
	assert_false(results.extra_button().visible)
