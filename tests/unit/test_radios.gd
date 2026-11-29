extends GutTest
## Guard radios (#187): dispatch checks in on every guard, staggered. A guard
## who's out or tied can't answer, so his radio squawks; the crew has 15 s to
## answer for him, or the alarm goes. No radios during the alarm.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3) -> void:
		global_position = pos


var heist
var me: Node3D
var guard: Node3D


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
	guard = heist._guards[0]


func _id() -> int:
	return me.name.to_int()


func _radio(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		guard._step_radio(0.1)
		t += 0.1


func test_check_ins_are_staggered() -> void:
	assert_almost_eq(heist._guards[0]._radio_next, guard.CHECKIN_EVERY, 0.01)
	assert_almost_eq(heist._guards[1]._radio_next, guard.CHECKIN_EVERY + guard.CHECKIN_STAGGER, 0.01)


func test_an_awake_guard_answers_himself() -> void:
	_radio(guard.CHECKIN_EVERY + 1.0)
	assert_eq(guard.radio_left, 0.0)
	assert_false(heist.is_alarm())


func test_a_downed_guards_radio_squawks() -> void:
	guard.knock_out(1000.0)
	watch_signals(heist)
	_radio(guard.CHECKIN_EVERY + 0.2)
	assert_gt(guard.radio_left, 0.0)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["radio_squawk", {"guard": str(guard.name)}])


func test_silence_raises_the_alarm() -> void:
	guard.set_tied(true)
	_radio(guard.CHECKIN_EVERY + 0.2)
	_radio(guard.ANSWER_WINDOW - 1.0)
	assert_false(heist.is_alarm(), "still time")
	_radio(1.5)
	assert_true(heist.is_alarm())
	assert_eq(heist.alarm_reason, guard.RADIO_ALARM_TEXT)


func test_answering_clears_it() -> void:
	guard.knock_out(1000.0)
	_radio(guard.CHECKIN_EVERY + 0.2)
	me.global_position = guard.global_position + Vector3(1, 0.1, 0)
	var hostages: Hostages = heist.get_hostages()
	var offer: Dictionary = hostages.get_interaction("guard:" + guard.name, _id())
	assert_eq(offer.prompt, "Answer his radio (\"All clear\")")
	hostages._start(_id(), offer.hold_action)
	var t := 0.0
	while t < Hostages.RADIO_TIME + 0.2:
		hostages._host_step(0.1)
		t += 0.1
	assert_eq(guard.radio_left, 0.0)
	_radio(guard.ANSWER_WINDOW + 1.0)
	assert_false(heist.is_alarm(), "dispatch is happy")
	assert_eq(hostages.get_interaction("guard:" + guard.name, _id()).prompt, "Tie them up", "back to the usual")


func test_no_radios_in_the_alarm() -> void:
	guard.knock_out(1000.0)
	heist.raise_alarm("test")
	_radio(guard.CHECKIN_EVERY + 1.0)
	assert_eq(guard.radio_left, 0.0)


func test_play_again_resets_the_schedule() -> void:
	guard.knock_out(1000.0)
	_radio(guard.CHECKIN_EVERY + 0.2)
	heist.reset_state()
	assert_eq(guard.radio_left, 0.0)
	assert_almost_eq(guard._radio_next, guard.CHECKIN_EVERY, 0.01)
