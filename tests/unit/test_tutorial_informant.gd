extends GutTest
## Tutorial part 2 teaches the informant (#518): one mission, the cut phone
## spliced, the call, the florist van (on a short clock), the ride.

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
	tut.part = 2
	heist.start_heist()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	heist.get_informant().deal(_id(), rng)  # Roles isn't here: deal the host as the informant


func _id() -> int:
	return me.name.to_int()


func _goto(id: String) -> void:
	tut._enter(tut._index_of(id))


func test_part_two_is_the_informants_loop() -> void:
	var ids: Array[String] = []
	for s in Tutorial.PART2:
		ids.append(s.id)
	assert_eq(ids, ["sab_start", "sab_mission", "sab_phone", "sab_call", "sab_van", "sab_ride", "reveal_2", "reveal_jobs"])
	for s in Tutorial.PART2:
		assert_false("tip off" in String(s.prompt), "the retired tip isn't taught: " + s.id)


func test_the_lesson_gives_one_mission() -> void:
	await wait_process_frames(2)  # the heist's own (deferred) deal finds no Roles here: deal again after it
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	heist.get_informant().deal(_id(), rng)
	_goto("sab_mission")
	await wait_process_frames(3)
	assert_eq(heist.get_informant().missions(), ["face_time"] as Array[String])
	assert_false(heist.cameras_on, "the crew killed the camera: the lesson is the informant's")
	assert_false(tut._step_checks("check:missions_done"))
	heist.get_informant()._complete("face_time")
	assert_true(tut._step_checks("check:missions_done"))


func test_the_phone_is_cut_and_splicing_it_advances() -> void:
	var phone = heist.get_pay_phone()
	if phone == null:
		pass_test("no level loaded in this unit setup: the dev tutorial run covers the phone")
		return
	_goto("sab_phone")
	assert_false(phone.works(), "someone cut the line")
	tut._on_event("phone_repaired", {"by": _id(), "how": "spliced"})
	assert_eq(tut.current().id, "sab_call")


func test_the_call_step_advances_on_the_call() -> void:
	_goto("sab_call")
	tut._on_event("phone_call", {"by": _id(), "kind": "contact", "loud": false})
	assert_eq(tut.current().id, "sab_van")


func test_the_florist_van_comes_quickly() -> void:
	var inf: Informant = heist.get_informant()
	for id in inf.missions():
		inf._complete(id)
	inf.make_call(_id())
	_goto("sab_van")
	var sting: Sting = heist.get_sting()
	assert_false(sting.shown)
	sting.tick(5.0)  # a few seconds, not 25
	assert_true(sting.shown, "the florist van parks after a short wait")
	assert_true(tut._step_checks("check:sting_shown"))
	assert_false(sting.in_place())


func test_the_ride_step_sets_the_sting() -> void:
	var inf: Informant = heist.get_informant()
	for id in inf.missions():
		inf._complete(id)
	inf.make_call(_id())
	_goto("sab_ride")
	heist.get_sting().tick(0.1)
	assert_true(heist.get_sting().in_place())


func test_a_skipped_call_is_made_for_you() -> void:
	_goto("sab_van")
	assert_true(heist.get_sting().called(), "skipping to the van doesn't leave it waiting forever")


func test_an_alarm_in_part_two_is_called_off() -> void:
	_goto("sab_phone")
	heist.raise_alarm("A guard spotted the crew!")
	tut._on_event("alarm_raised", {"by": _id()})
	assert_eq(tut.current().id, "sab_phone")
	assert_string_starts_with(tut.prompt_text, "Spotted!")


func test_set_missions_needs_a_dealt_informant() -> void:
	var inf := Informant.new()
	add_child_autofree(inf)
	inf.set_missions(["face_time"])
	assert_true(inf.missions().is_empty(), "nobody dealt: nothing to set")


func test_an_alarm_doesnt_take_the_lessons_mission_away() -> void:
	await wait_process_frames(2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	heist.get_informant().deal(_id(), rng)
	_goto("sab_mission")
	await wait_process_frames(3)
	heist.raise_alarm("A guard spotted the crew!")  # the informant swaps face time (#519)...
	tut._on_event("alarm_raised", {"by": _id()})
	await wait_process_frames(3)
	assert_eq(heist.get_informant().missions(), ["face_time"] as Array[String], "...and the lesson gives it back")


func test_the_reveal_says_so_when_the_informant_didnt_win() -> void:
	_goto("sab_phone")
	tut._part2_winner = "none"
	tut._on_event("ended", {"state": 3, "winner": "none"})
	assert_eq(tut.current().id, "reveal_2")
	assert_string_starts_with(I18n.show(tut.prompt_text), "No win this time")


## #831: after the informant's reveal, a word on how real jobs start today.
func test_real_jobs_follow_the_reveal() -> void:
	_goto("reveal_2")
	tut.skip_step()
	assert_eq(tut.current().id, "reveal_jobs")
	var text := I18n.show(tut.prompt_text)
	for word in ["job board", "Head Office", "High Street", "route board", "hold {prep_board}", "Heisting for Dummies", "Character screen"]:
		assert_string_contains(text, word)
	tut.skip_step()
	assert_true(tut.finished, "then the tutorial's done")
	assert_true(tut.offer_advanced, "and Advanced training is offered")


func test_the_demo_skips_the_real_jobs_card() -> void:
	Demo.forced = true
	_goto("reveal_2")
	tut.skip_step()
	Demo.forced = false
	assert_true(tut.finished, "the demo has only the Branch Office: no card about the others")


func test_play_again_during_the_reveals_ends_without_an_offer() -> void:
	_goto("reveal_jobs")
	tut._on_event("started", {})
	assert_true(tut.finished)
	assert_false(tut.offer_advanced, "no Advanced training offer in the middle of a heist")
	assert_false(heist.practice_score_line, "free practice from here")


func test_ending_early_shows_the_informant_reveal_first() -> void:
	_goto("sab_call")
	tut._on_event("ended", {"state": 3, "winner": "none"})
	assert_eq(tut.current().id, "reveal_2", "not straight to the last step")


func test_the_reveal_cheers_the_informants_win() -> void:
	_goto("sab_ride")
	tut._part2_winner = "saboteur"
	_goto("reveal_2")
	assert_string_starts_with(I18n.show(tut.prompt_text), "The informant wins")


func test_coop_ride_has_loot_in_the_van() -> void:
	Network.bot_ids.clear()  # co-op: no bots to carry a bag out
	if heist.level == null or heist.level.bags.is_empty():
		pass_test("no level loaded in this unit setup")
		return
	heist.cash = 0
	_goto("sab_ride")
	assert_gt(heist.cash, 0, "the van won't leave empty: a bag is already aboard")
