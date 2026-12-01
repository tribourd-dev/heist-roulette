extends GutTest
## Advanced training (#232): Part 3 of the practice warehouse, started from the
## main menu: start unmasked, mask up, take the tapes, a quiet takedown.
## Spec: docs/superpowers/specs/2026-11-29-advanced-training-design.md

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
	Network.tutorial_part = 3
	tut = Tutorial.new()
	tut.heist = heist
	add_child_autofree(tut)


func after_each() -> void:
	Network.tutorial_part = 1


func _id() -> int:
	return me.name.to_int()


func test_part_three_steps() -> void:
	var ids := []
	for s in Tutorial.PART3:
		ids.append(s.id)
		assert_ne(s.prompt, "", s.id)
	assert_eq(ids, ["adv_start", "adv_tapes", "adv_takedown", "adv_done"])


func test_starts_at_part_three() -> void:
	assert_eq(tut.part, 3)
	assert_eq(tut.current().id, "adv_start")
	assert_eq(heist.level_id, "training")
	assert_true(Network.bot_ids.is_empty(), "no bots: it's about you")


func test_start_unmasks_everyone() -> void:
	heist.start_heist()
	assert_true(heist.is_unmasked(_id()), "casing, this part only")
	assert_eq(tut.current().id, "adv_tapes")


func test_tapes_step_records_faces() -> void:
	heist.start_heist()
	assert_true(heist.is_taped(_id()), "the camera got you as you walked in")


func test_tapes_taken_advances() -> void:
	heist.start_heist()
	heist.heist_event.emit("tapes_taken", {"by": _id()})
	assert_eq(tut.current().id, "adv_takedown")


func test_takedown_advances() -> void:
	heist.start_heist()
	tut._enter(tut._index_of("adv_takedown"))
	heist.heist_event.emit("takedown", {"by": _id(), "target": "guard:GuardCardboard", "silent": true})
	assert_eq(tut.current().id, "adv_done")


func test_any_player_can_do_part_three() -> void:
	heist.start_heist()
	heist.heist_event.emit("tapes_taken", {"by": 7})  # a co-op friend
	assert_eq(tut.current().id, "adv_takedown")


func test_skipping_through_part_three_finishes() -> void:
	for i in Tutorial.PART3.size():
		tut.skip_step()
	assert_true(tut.finished)
	assert_string_contains(I18n.show(tut.prompt_text), "Advanced training complete")


func test_tutorial_part_resets_on_exit() -> void:
	remove_child(tut)
	tut.queue_free()
	assert_eq(Network.tutorial_part, 1, "a normal game next")


func test_training_has_a_tape_recorder() -> void:
	assert_not_null(heist.get_tape_recorder(), "by the office panel")


func test_part_one_cases_unmasked_part_two_masked() -> void:
	tut.free()  # no Part 3 session listening
	Network.tutorial_part = 1
	var t2 := Tutorial.new()
	t2.heist = heist
	add_child_autofree(t2)
	heist.start_heist()
	assert_true(heist.is_unmasked(_id()), "part 1 starts with casing, like a real heist")
	assert_false(heist.is_taped(_id()), "the tapes are this part's lesson, not part 1's")
	t2._setup_part(2)
	heist.start_heist()
	assert_false(heist.is_unmasked(_id()), "part 2 (the saboteur) starts masked")


# --- Review fixes ---

func test_alarm_in_part_three_is_called_off() -> void:
	heist.start_heist()
	tut._enter(tut._index_of("adv_takedown"))
	heist.raise_alarm("the pole camera saw you")
	await wait_seconds(3.3)
	assert_false(heist.is_alarm(), "called off, like Part 1, so the lesson can go on")
	assert_eq(tut.current().id, "adv_takedown")


func test_ending_early_restarts_part_three_without_the_reward() -> void:
	heist.start_heist()
	heist._end(HeistScript.State.FAILED, I18n.pack("busted"))
	await wait_process_frames(2)  # the restart waits for the end signal to finish
	assert_false(tut.finished, "getting busted isn't finishing")
	assert_eq(tut.current().id, "adv_start", "back to the start of the course")


func test_hud_heading_for_part_three() -> void:
	assert_string_contains(tut.heading(), "ADVANCED TRAINING")
	assert_false(tut.heading().contains("3/2"))


func test_office_open_and_staff_only_in_part_three() -> void:
	heist.start_heist()
	assert_true(heist.office_door_open, "the lesson is masks and tapes, not lockpicks")
	assert_true(heist.level.is_restricted(Vector3(-8, 0, -15)), "the office is staff-only: casing has something to push against")


func test_loud_takedown_doesnt_count() -> void:
	heist.start_heist()
	tut._enter(tut._index_of("adv_takedown"))
	heist.heist_event.emit("takedown", {"by": _id(), "target": "guard:GuardCardboard", "silent": false})
	assert_eq(tut.current().id, "adv_takedown", "from behind, quietly")
