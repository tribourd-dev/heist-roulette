extends GutTest
## Pay phones (#186): a civilian running for help goes to the nearer of a
## working phone and an awake guard; a 4 s call raises the alarm with the police
## 20 s closer. Cut the line quietly (bolt cutters) or loudly (by hand).

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: Node3D
var phone: PayPhone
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
		g.global_position = Vector3(-14, 0, -20)
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	phone = heist.get_pay_phone()
	civ = heist.get_civilians()[0]
	civ.cstate = Civilian.CState.RUN


func _id() -> int:
	return me.name.to_int()


func _think(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		civ._think(0.1, 0)
		t += 0.1


func _cut(with_cutters: bool) -> void:
	if with_cutters:
		var cutters
		for t in heist.get_tools():
			if t.tool_id == "bolt_cutters":
				cutters = t
		if cutters == null:  # the bank has none: make some
			cutters = heist.get_tools()[0]
			cutters.tool_id = "bolt_cutters"
		cutters.carried_by = _id()
	me.global_position = phone.global_position + Vector3(-1, -1.2, 0)
	phone.request_interact("phone")


func test_every_target_has_one() -> void:
	assert_not_null(phone, "bank")
	assert_eq(phone.interact_id, "phone")
	assert_true(phone.works())


func test_runs_to_the_phone_when_its_nearer() -> void:
	civ.global_position = phone.global_position + Vector3(-1.0, -1.3, 0)
	civ._think(0.1, 0)
	assert_eq(civ.cstate, Civilian.CState.CALL)


func test_runs_to_a_guard_when_hes_nearer() -> void:
	civ.global_position = Vector3(-14, 0, -19)  # right by a guard, far from the phone
	civ._think(0.1, 0)
	assert_true(heist.is_alarm())
	assert_eq(heist.alarm_reason, Civilian.ALARM_TEXT)


func test_a_call_takes_four_seconds_and_brings_the_police_early() -> void:
	civ.global_position = phone.global_position + Vector3(-1.0, -1.3, 0)
	watch_signals(heist)
	civ._think(0.1, 0)
	_think(PayPhone.CALL_TIME - 0.5)
	assert_false(heist.is_alarm(), "still on the phone")
	_think(0.7)
	assert_true(heist.is_alarm())
	assert_eq(heist.alarm_reason, PayPhone.CALLED_ALARM_TEXT)
	assert_almost_eq(heist.time_left, heist.police_time() - PayPhone.HEAD_START, 0.01)
	assert_signal_emitted(heist, "heist_event")
	assert_eq(civ.cstate, Civilian.CState.PANIC)


func test_grabbing_the_caller_stops_the_call() -> void:
	civ.global_position = phone.global_position + Vector3(-1.0, -1.3, 0)
	civ._think(0.1, 0)
	civ.set_held(_id())
	_think(PayPhone.CALL_TIME + 1.0)
	assert_false(heist.is_alarm())


func test_a_caller_cant_be_taken_down_quietly_but_a_punch_stops_the_call() -> void:
	civ.global_position = phone.global_position + Vector3(-1.0, -1.3, 0)
	civ._think(0.1, 0)
	me.global_position = civ.global_position + Vector3(0, 0.1, 1.2)
	assert_eq(heist.get_takedowns().get_takedown("civ:" + civ.name, _id()), {}, "on the phone: they notice")
	heist.unmasked_ids = PackedInt32Array()
	var pn: Punches = heist.get_punches()
	pn.punch(_id(), civ.global_position - me.global_position)
	pn._host_step(Punches.WINDUP + 0.02)
	assert_true(civ.is_out(), "a punch (#332) does it")
	_think(PayPhone.CALL_TIME + 1.0)
	assert_false(heist.is_alarm(), "the call never went through")


func test_cut_quietly_with_bolt_cutters() -> void:
	var guard: Node3D = heist._guards[0]
	guard.global_position = phone.global_position + Vector3(-5, -1.3, 0)
	watch_signals(heist)
	_cut(true)
	assert_false(phone.works())
	assert_false(guard.is_investigating(), "quiet")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["phone_cut", {"by": _id(), "loud": false}])


func test_rip_it_out_loudly() -> void:
	var guard: Node3D = heist._guards[0]
	guard.global_position = phone.global_position + Vector3(-5, -1.3, 0)
	assert_eq(phone.get_interaction("phone", _id()).prompt, "Rip out the phone (loud)")
	_cut(false)
	assert_false(phone.works())
	assert_true(guard.is_investigating(), "heard it")


func test_a_cut_phone_is_ignored() -> void:
	_cut(false)
	civ.process_mode = Node.PROCESS_MODE_INHERIT  # it runs off (needs physics)
	civ.global_position = phone.global_position + Vector3(-1.0, -1.3, 0)
	await wait_physics_frames(2)
	civ._think(0.1, 0)
	assert_ne(civ.cstate, Civilian.CState.CALL)


func test_cutting_mid_call_sends_them_to_a_guard() -> void:
	civ.global_position = phone.global_position + Vector3(-1.0, -1.3, 0)
	civ._think(0.1, 0)
	_cut(true)
	civ._think(0.1, 0)
	assert_eq(civ.cstate, Civilian.CState.RUN)


func test_play_again_reconnects_it() -> void:
	_cut(false)
	heist.reset_state()
	assert_true(phone.works())


func test_every_level_has_a_phone() -> void:
	for id in ["jewelry", "casino", "depot", "museum", "mansion", "marina", "training"]:
		heist._swap_level(id)
		assert_not_null(heist.get_pay_phone(), id)
