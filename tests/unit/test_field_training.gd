extends GutTest
## Field training (#280): Part 4 of the practice warehouse, from the main menu
## or --tutorial-part=4. One short step each for what the other parts don't
## teach: punching, frisking for a phone, the knot, weapons (a hold-up said
## out loud, #831), the negotiator and the police assault.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const MainMenuScript := preload("res://scripts/ui/main_menu.gd")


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
	Network.tutorial_part = 4
	tut = Tutorial.new()
	tut.heist = heist
	add_child_autofree(tut)


func after_each() -> void:
	Network.tutorial_part = 1


func _id() -> int:
	return me.name.to_int()


func _goto(id: String) -> void:
	tut._enter(tut._index_of(id))


func test_part_four_steps() -> void:
	var ids := []
	for s in Tutorial.PART4:
		ids.append(s.id)
		assert_ne(s.prompt, "", s.id)
		var d: String = s.done
		assert_true(d.begins_with("event:") or d.begins_with("check:") or d.begins_with("wait:") or d in ["started", "ended"], s.id)
	assert_eq(ids, ["f4_start", "f4_punch", "f4_frisk", "f4_tie", "f4_weapons", "f4_hostage", "f4_assault", "f4_done"])


func test_starts_part_four_in_the_warehouse_without_bots() -> void:
	assert_eq(tut.part, 4)
	assert_eq(tut.current().id, "f4_start")
	assert_eq(heist.level_id, "training")
	assert_true(Network.bot_ids.is_empty(), "no bots: the lessons are yours")
	assert_string_contains(tut.heading(), "FIELD TRAINING")


func test_the_extras_are_on_for_this_lesson_only() -> void:
	assert_true(heist.get_negotiation().enabled(), "the negotiator")
	assert_true(heist.assault_enabled(), "the police assault")
	Network.tutorial_part = 1
	tut._setup_part(1)
	assert_false(heist.get_negotiation().enabled(), "not in the other parts")
	assert_false(heist.assault_enabled())


func test_start_then_punch_the_mannequin() -> void:
	heist.start_heist()
	assert_eq(tut.current().id, "f4_punch")
	assert_false(heist.is_unmasked(_id()), "masked from the start: this lesson isn't casing")
	tut._mannequin().knock_out(30.0)
	tut._process(1.0)
	assert_eq(tut.current().id, "f4_frisk", "out cold: on to frisking")


func test_the_mannequin_carries_a_phone_to_find() -> void:
	heist.start_heist()
	_goto("f4_frisk")
	var m: Civilian = tut._mannequin()
	assert_true(m.has_phone)
	heist.heist_event.emit("frisked", {"by": _id(), "civilian": str(m.name), "found": true})
	assert_eq(tut.current().id, "f4_tie")


func test_tie_then_hold_up() -> void:
	heist.start_heist()
	_goto("f4_tie")
	heist.heist_event.emit("hostage_tied", {"by": _id(), "civilian": "Mannequin"})
	assert_eq(tut.current().id, "f4_weapons")
	heist.heist_event.emit("held_up", {"by": _id(), "target": "guard:GuardCardboard"})
	assert_eq(tut.current().id, "f4_hostage")


func test_an_early_alarm_is_called_off() -> void:
	heist.start_heist()
	_goto("f4_frisk")
	heist.raise_alarm("A guard spotted the crew!")
	await wait_seconds(3.3)  # the tutorial says so, then calls it off
	assert_false(heist.is_alarm(), "not yet: the lesson goes on")


func test_the_hostage_step_rings_the_alarm_and_ties_the_guard() -> void:
	heist.start_heist()
	_goto("f4_hostage")
	assert_true(heist.is_alarm(), "the alarm is the negotiator's cue")
	for g in heist.get_guards():
		assert_true(g.tied, "the guard won't catch you mid-lesson")
	heist.heist_event.emit("hostage_released", {"by": _id(), "civilian": "Mannequin"})
	assert_eq(tut.current().id, "f4_assault")


func test_the_assault_step_brings_the_police() -> void:
	heist.start_heist()
	_goto("f4_hostage")
	_goto("f4_assault")
	assert_lte(heist.time_left, 5.0, "the clock runs out: they storm in")
	assert_false(heist.level.police_entries().is_empty(), "the warehouse has ways in for them")
	heist.heist_event.emit("ended", {})  # any ending finishes the lesson
	tut._on_event("ended", {})
	assert_eq(tut.current().id, "f4_done")


func test_ending_early_restarts_part_four() -> void:
	heist.start_heist()
	_goto("f4_frisk")
	heist._end(HeistScript.State.FAILED, I18n.pack("busted"))
	await wait_process_frames(2)
	assert_false(tut.finished)
	assert_eq(tut.current().id, "f4_start", "back to the start of the course")


func test_skipping_through_part_four_finishes() -> void:
	for i in Tutorial.PART4.size():
		tut.skip_step()
	assert_true(tut.finished)
	assert_string_contains(I18n.show(tut.prompt_text), "Field training complete")


func test_parse_tutorial_part_four() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--tutorial-part=4"])).tutorial_part, 4)
	assert_eq(Network.parse_dev_args(PackedStringArray(["--tutorial-part=3"])).tutorial_part, 3)
	assert_eq(Network.parse_dev_args(PackedStringArray(["--tutorial-part=9"])).tutorial_part, 1)


func test_menu_has_field_training() -> void:
	var menu = MainMenuScript.new()
	add_child_autofree(menu)
	await wait_process_frames(1)
	var found := false
	for b in menu.find_children("*", "Button", true, false):
		if (b as Button).text == "Field training":
			found = true
	assert_true(found)


func test_the_mannequin_can_be_punched_and_frisked_here() -> void:
	heist.start_heist()
	var m: Civilian = tut._mannequin()
	assert_true(m.inert, "the prop mannequin")
	var pn: Punches = heist.get_punches()
	me.global_position = m.global_position + Vector3(0, 0.1, 1.1)
	pn.punch(_id(), m.global_position - me.global_position)
	pn._host_step(Punches.WINDUP + 0.02)
	assert_true(m.is_out(), "a bonk knocks it over")
	assert_false(m.can_frisk() and not m.has_phone, "no phone, nothing to frisk")
	_goto("f4_frisk")
	assert_true(m.can_frisk(), "Field training gave it a phone")


# --- Review fixes ---

func test_an_old_call_off_doesnt_cancel_the_lessons_alarm() -> void:
	heist.start_heist()
	_goto("f4_weapons")
	heist.raise_alarm("Shots fired!")  # a warning shot: the tutorial starts calling it off
	_goto("f4_hostage")  # held the guard up within the 3 s
	await wait_seconds(3.4)
	assert_true(heist.is_alarm(), "the negotiator's alarm stays on")


func test_the_police_wait_while_you_release_the_hostage() -> void:
	heist.start_heist()
	_goto("f4_hostage")
	heist.time_left = 1.0
	tut._process(0.1)
	assert_gte(heist.time_left, Tutorial.HOSTAGE_TIME_FLOOR, "no assault until the next step")


func test_skipping_puts_the_mannequin_where_the_next_step_needs_it() -> void:
	heist.start_heist()
	var m: Civilian = tut._mannequin()
	tut.skip_step()  # skip the punch
	assert_eq(tut.current().id, "f4_frisk")
	assert_true(m.is_out(), "out cold, as the frisk prompt says")
	assert_true(m.can_frisk())
	_goto("f4_hostage")
	assert_eq(m.cstate, Civilian.CState.TIED, "tied, so the negotiator takes it")


func test_leaving_clears_the_extras() -> void:
	assert_true(heist.training_extras)
	remove_child(tut)
	tut.queue_free()
	assert_false(heist.training_extras, "a later game on the warehouse is plain practice")


## #831: the hired help board is gone, and the course doesn't mention it.
func test_no_hiring_in_field_training() -> void:
	assert_eq(tut.current().id, "f4_start", "the course starts at the van")
	for s in Tutorial.PART4:
		for key in ["prompt", "hint"]:
			var text: String = s.get(key, "")
			assert_false("hire" in text.to_lower() or "planning board" in text.to_lower(), "%s: %s" % [s.id, text])


## #831: the hold-up step teaches saying it (talk to anyone, #383) as well as the key.
func test_the_hold_up_can_be_said_out_loud() -> void:
	var s: Dictionary = Tutorial.PART4[tut._index_of("f4_weapons")]
	assert_string_contains(s.prompt, "{talk_to_npc}")
	assert_string_contains(s.prompt, "hands up")
	assert_eq(s.done, "event:held_up", "a spoken hold-up emits the same event as the key's")
	heist.start_heist()
	_goto("f4_weapons")
	heist.heist_event.emit("held_up", {"by": _id(), "target": "guard:GuardCardboard"})
	assert_eq(tut.current().id, "f4_hostage")


func test_the_mannequin_is_only_punchable_in_field_training() -> void:
	Network.tutorial_part = 1
	tut._setup_part(1)
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	var m: Civilian = tut._mannequin()
	me.global_position = m.global_position + Vector3(0, 0.1, 1.1)
	var pn: Punches = heist.get_punches()
	pn.punch(_id(), m.global_position - me.global_position)
	pn._host_step(Punches.WINDUP + 0.02)
	assert_false(m.is_out(), "part 1 teaches tying in pairs: no bonking the mannequin there")


func test_the_officers_come_in_well_away_from_the_van() -> void:
	for e: Vector3 in heist.level.police_entries():
		assert_gt(e.z, 0.0, "on the street")
		assert_gt(Vector2(e.x, e.z - 6.0).length(), 10.0, "not on top of the van")
