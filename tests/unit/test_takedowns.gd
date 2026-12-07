extends GutTest
## Takedowns (#184): silent from behind or loud from anywhere; out cold, then
## awake (a guard calls it in); tie to keep them out; drag to hide them.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: Node3D
var tds: Takedowns
var guard: Node3D
var other_guard: Node3D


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
	tds = heist.get_takedowns()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	guard = heist._guards[0]
	other_guard = heist._guards[1]
	guard.global_position = Vector3(-5, 0, -3)
	guard.rotation.y = 0.0  # facing -z
	other_guard.global_position = Vector3(-14, 0, -20)
	heist._guards[2].global_position = Vector3(14, 0, -20)


func _id() -> int:
	return me.name.to_int()


func _target() -> String:
	return "guard:" + guard.name


func _behind() -> void:
	me.global_position = guard.global_position + Vector3(0, 0.1, 1.2)


func _in_front() -> void:
	me.global_position = guard.global_position + Vector3(0, 0.1, -1.2)


func _run(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		tds._host_step(0.1)
		t += 0.1


func test_silent_only_from_behind() -> void:
	_behind()
	assert_eq(tds.get_takedown(_target(), _id()).kind, "silent")
	_in_front()
	assert_eq(tds.get_takedown(_target(), _id()), {}, "seen: no quiet way (the loud way is a punch, #332)")


func test_suspicious_guard_cant_be_taken_quietly() -> void:
	_behind()
	guard.suspicion = 0.6
	assert_eq(tds.get_takedown(_target(), _id()), {})


func test_needs_empty_hands_and_range() -> void:
	_behind()
	heist.get_tools()[0].carried_by = _id()
	assert_eq(tds.get_takedown(_target(), _id()), {}, "hands full")
	heist.get_tools()[0].carried_by = 0
	me.global_position = guard.global_position + Vector3(0, 0.1, 2.5)
	assert_eq(tds.get_takedown(_target(), _id()), {}, "too far")


func test_no_takedowns_on_guards_in_the_alarm() -> void:
	_behind()
	heist.raise_alarm("test")
	assert_eq(tds.get_takedown(_target(), _id()), {})
	var civ: Civilian = heist.get_civilians()[0]
	me.global_position = civ.global_position + Vector3(0, 0.1, 1.2)
	assert_false(tds.get_takedown("civ:" + civ.name, _id()).is_empty(), "civilians still can")


func test_silent_takedown_is_quiet() -> void:
	_behind()
	other_guard.global_position = guard.global_position + Vector3(6, 0, 0)
	watch_signals(heist)
	tds.request_action_start(_target())
	_run(Takedowns.SILENT_TIME + 0.2)
	assert_true(guard.is_down())
	assert_false(other_guard.is_investigating(), "nobody heard")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["takedown", {"by": _id(), "target": _target(), "silent": true}])


func test_silent_fails_if_they_turn_round() -> void:
	_behind()
	tds.request_action_start(_target())
	_run(0.5)
	guard.rotation.y = PI  # now facing you
	_run(1.5)
	assert_false(guard.is_down())


## The loud way is a punch (#332): masked, empty hands, LMB.
func _punch_guard() -> void:
	heist.unmasked_ids = PackedInt32Array()
	var pn: Punches = heist.get_punches()
	pn.punch(_id(), guard.global_position - me.global_position)
	pn._host_step(Punches.WINDUP + 0.02)


func test_a_punch_is_loud() -> void:
	_in_front()
	other_guard.global_position = guard.global_position + Vector3(6, 0, 0)
	_punch_guard()
	assert_true(guard.is_down())
	assert_true(other_guard.is_investigating(), "heard it")


func test_witness_panics_and_runs() -> void:
	var civ: Civilian = heist.get_civilians()[0]
	civ.global_position = guard.global_position + Vector3(0, 0, -4)
	civ.rotation.y = PI  # facing the guard (+z)
	_in_front()
	await wait_physics_frames(2)
	_punch_guard()
	assert_eq(civ.cstate, Civilian.CState.RUN, "saw it: running for help")


## The report's timing (#446): seeing a punch sends a witness running at once,
## but the alarm waits until they reach a guard (Civilian.REPORT_RANGE). It's
## travel-bound, so a witness standing next to a guard (the bank's janitor, #383)
## reports fast and one across the hall doesn't.
func test_a_punch_witness_reports_only_on_reaching_a_guard() -> void:
	var civs: Array = heist.get_civilians()
	var victim: Civilian = civs[1]
	var witness: Civilian = civs[0]
	victim.global_position = Vector3(-5, 0, -5.5)
	witness.global_position = Vector3(-5, 0, -8)
	witness.rotation.y = PI  # facing the victim and the guard (+z)
	witness.has_phone = false
	heist.get_pay_phone()._open()  # no phone to call from: off to the guard
	# Stepped by hand below, but still in the physics space so they can walk.
	witness.process_mode = Node.PROCESS_MODE_INHERIT
	witness.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	witness.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_physics_frames(2)
	var reported: Array = []
	heist.heist_event.connect(func(kind: String, d: Dictionary) -> void:
		if kind == "civilian_reported":
			reported.append(d))
	tds.take_down(_id(), "civ:" + victim.name, false)
	assert_eq(witness.cstate, Civilian.CState.RUN, "saw it: running for help at once")
	assert_false(heist.is_alarm(), "seeing it isn't reporting it")
	var start := witness.global_position
	var t := 0.0
	while not heist.is_alarm() and t < 8.0:
		witness._think(0.05, 0)
		t += 0.05
	assert_true(heist.is_alarm(), "they get there and report it")
	assert_eq(heist.alarm_reason, Civilian.ALARM_TEXT)
	assert_eq(reported, [{"civilian": str(witness.name), "on": _id()}])
	# Travel-bound: no sooner than running the gap down to REPORT_RANGE.
	var gap := Vector2(start.x - guard.global_position.x, start.z - guard.global_position.z).length() - Civilian.REPORT_RANGE
	assert_gt(gap, 2.0, "set-up: the witness starts well away from the guard")
	assert_gte(t, gap / witness.run_speed() - 0.1, "no faster than running to the guard (%.2f s)" % t)
	assert_lte(Vector2(witness.global_position.x - guard.global_position.x,
			witness.global_position.z - guard.global_position.z).length(), Civilian.REPORT_RANGE + 0.01, "reported at the guard")


func test_guard_wakes_and_calls_it_in() -> void:
	guard.knock_out(Takedowns.OUT_TIME)
	for i in 449:
		guard._step_out(0.1)
	assert_false(heist.is_alarm(), "still out")
	for i in 3:
		guard._step_out(0.1)
	assert_true(heist.is_alarm())
	assert_eq(heist.alarm_reason, guard.WAKE_ALARM_TEXT)


func test_civilian_wakes_and_runs() -> void:
	var civ: Civilian = heist.get_civilians()[0]
	civ.knock_out(2.0)
	assert_true(civ.is_out())
	civ._think(1.0, 0)
	assert_true(civ.is_out(), "still out")
	civ._think(1.1, 0)
	assert_eq(civ.cstate, Civilian.CState.RUN)


func test_no_running_to_a_guard_whos_out() -> void:
	var civ: Civilian = heist.get_civilians()[0]
	for g in heist._guards:
		g.knock_out(Takedowns.OUT_TIME)
	heist.get_pay_phone()._open()  # and the phone's cut (#186)
	civ.cstate = Civilian.CState.RUN
	civ._think(0.1, 0)
	assert_false(heist.is_alarm(), "nobody awake to tell")
	assert_eq(civ.cstate, Civilian.CState.PANIC)


func test_tie_keeps_a_guard_out_untie_raises_the_alarm() -> void:
	var hostages: Hostages = heist.get_hostages()
	guard.knock_out(Takedowns.OUT_TIME)
	_behind()
	assert_eq(hostages.get_interaction(_target(), _id()).prompt, "Tie them up")
	hostages._start(_id(), "tie_guard:" + guard.name, true)
	var t := 0.0
	while t < Hostages.TIE_TIME + 0.2:
		hostages._host_step(0.1)
		t += 0.1
	assert_true(guard.tied)
	for i in 500:
		guard._step_out(0.1)
	assert_false(heist.is_alarm(), "tied: never wakes up into the alarm")
	guard.set_tied(false)
	assert_true(heist.is_alarm())


func test_out_cold_civilian_can_be_tied_by_one() -> void:
	var civ: Civilian = heist.get_civilians()[0]
	civ.knock_out(Takedowns.OUT_TIME)
	me.global_position = civ.global_position + Vector3(1, 0.1, 0)
	assert_eq(heist.get_hostages().get_interaction("civ:" + civ.name, _id()).prompt, "Tie them up")


func test_t_on_a_knocked_out_guard_picks_him_up() -> void:
	guard.knock_out(Takedowns.OUT_TIME)
	_behind()
	assert_eq(heist.get_take(_target(), _id()).prompt, "Pick them up", "limp (#410): into your arms")


func test_carry_a_tied_guard_out_of_sight() -> void:
	guard.knock_out(Takedowns.OUT_TIME)
	guard.set_tied(true)  # tied: up on his feet, tied (#409)
	_behind()
	assert_eq(heist.get_take(_target(), _id()).prompt, "Pick them up", "tied: the same pick-up (the pick-up spec)")
	heist.request_take_target(_target())
	assert_eq(heist.carrying(_id()), _target())
	me.global_position += Vector3(3, 0, 0)
	var lb: LimpBodies = heist.get_limp_bodies()
	for i in 4:
		lb.body_for(guard)._physics_process(0.05)
		lb._physics_process(0.05)
	assert_lt(Vector2(guard.global_position.x - me.global_position.x, guard.global_position.z - me.global_position.z).length(), 1.0)
	assert_true(guard.tied, "still tied in your arms")


## The pick-up spec: a tie under way stops when someone picks him up mid-tie.
func test_picked_up_mid_tie_the_tie_stops() -> void:
	var mate := FakePlayer.new()
	mate.name = "4243"
	heist.players_root.add_child(mate)
	guard.knock_out(Takedowns.OUT_TIME)
	_behind()
	mate.global_position = me.global_position + Vector3(0.5, 0, 0)
	var hostages: Hostages = heist.get_hostages()
	hostages._start(_id(), "tie_guard:" + guard.name, true)
	hostages._host_step(0.1)
	assert_true(heist.get_limp_bodies().pick_up_target(4243, _target()), "the other one picks him up")
	var t := 0.0
	while t < Hostages.TIE_TIME + 0.5:
		hostages._host_step(0.1)
		t += 0.1
	assert_false(guard.tied, "no tie out of someone's arms")
	assert_eq(heist.get_limp_bodies().carrier_of(_target()), 4243, "still in their arms")


## The pick-up spec: a tied guard thrown gets up where he lands, still tied.
func test_a_tied_guard_thrown_gets_up_still_tied() -> void:
	guard.knock_out(Takedowns.OUT_TIME)
	guard.set_tied(true)
	_behind()
	heist.request_take_target(_target())
	assert_eq(heist.carrying(_id()), _target())
	var lb: LimpBodies = heist.get_limp_bodies()
	lb.throw(_id())
	assert_eq(heist.carrying(_id()), "", "out of your arms")
	var t := 0.0
	while t < LimpBodies.WAKE_WAIT + LimpBodies.THROWN_FOR + 1.0 and lb.body_for(guard) != null:
		var b := lb.body_for(guard)
		b._physics_process(0.05)
		lb._physics_process(0.05)
		t += 0.05
	assert_null(lb.body_for(guard), "up where he landed")
	assert_true(guard.tied, "still tied")


func test_taking_down_counts_as_acting() -> void:
	_behind()
	tds.request_action_start(_target())
	_run(0.2)
	assert_true(heist.is_acting(_id()))


func test_play_again_wakes_everyone() -> void:
	guard.knock_out(10.0)
	guard.set_tied(true)
	heist.reset_state()
	assert_false(guard.is_out())
