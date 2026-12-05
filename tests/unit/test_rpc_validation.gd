extends GutTest
## Client RPC validation (K15, #253): the host times "hold E" interactions
## itself, so a modded client can't skip a hold; struggle taps are rate-capped.
## The per-RPC audit is in docs/qa/rpc-audit.md.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const CLIENT := 5  # a remote peer: not the host, not a tutorial bot


func test_gate_needs_a_matching_start() -> void:
	var starts := {}
	assert_false(HoldGate.ok(starts, CLIENT, "vault", 6.0, 100.0), "no hold reported: refused")
	HoldGate.record(starts, CLIENT, "office_door", 90.0)
	assert_false(HoldGate.ok(starts, CLIENT, "vault", 6.0, 100.0), "held something else")


func test_gate_needs_the_hold_time() -> void:
	var starts := {}
	HoldGate.record(starts, CLIENT, "vault", 100.0)
	assert_false(HoldGate.ok(starts, CLIENT, "vault", 6.0, 101.0), "1 s into a 6 s hold")
	assert_true(HoldGate.ok(starts, CLIENT, "vault", 6.0, 106.0), "6 s later")
	assert_true(HoldGate.ok(starts, CLIENT, "vault", 6.0, 100.0 + HoldGate.required(6.0) + 0.01), "some slack for network jitter")
	assert_false(HoldGate.ok(starts, CLIENT, "vault", 6.0, 103.0), "half the hold is not the hold")


func test_gate_is_one_use_per_hold() -> void:
	var starts := {}
	HoldGate.record(starts, CLIENT, "vault", 100.0)
	assert_true(HoldGate.consume(starts, CLIENT, "vault", 6.0, 107.0))
	assert_false(HoldGate.consume(starts, CLIENT, "vault", 6.0, 107.5), "one hold, one use")


func test_heist_trusts_the_host_and_bots_only() -> void:
	var heist = HeistScript.new()
	add_child_autofree(heist)
	assert_true(heist.hold_ok(multiplayer.get_unique_id(), "vault", 6.0), "the host is the authority anyway")
	Network.bot_ids.append(9101)
	assert_true(heist.hold_ok(9101, "vault", 6.0), "tutorial bots act through the host")
	Network.bot_ids.erase(9101)
	assert_false(heist.hold_ok(CLIENT, "vault", 6.0), "a client that never reported a hold")
	heist._hold_starts[CLIENT] = {"target": "vault", "t": Time.get_ticks_msec() / 1000.0 - 10.0}
	assert_true(heist.hold_ok(CLIENT, "vault", 6.0), "held long enough")
	assert_false(heist.hold_ok(CLIENT, "vault", 6.0), "and only once")
	assert_true(heist.hold_ok(CLIENT, "anything", 0.0), "nothing to hold: nothing to check")


func test_every_client_timed_provider_checks_the_hold() -> void:
	for path in ["res://scripts/gameplay/heist.gd", "res://scripts/gameplay/obstacles/obstacle.gd",
			"res://scripts/gameplay/job.gd", "res://scripts/gameplay/jammer.gd", "res://scripts/gameplay/hostages.gd",
			"res://scripts/gameplay/crowd_read.gd", "res://scripts/npc/npc_talk.gd"]:
		var src: String = load(path).source_code
		var at := src.find("func request_interact(")
		assert_gt(at, -1, path)
		var body := src.substr(at, 1600)
		assert_true(body.contains("hold_ok(") or body.contains("interact_ok("), "%s request_interact checks the host-timed hold" % path)


func test_struggle_taps_are_capped() -> void:
	var r = preload("res://scripts/gameplay/restraints.gd").new()
	add_child_autofree(r)
	r.held_by[CLIENT] = 1
	for i in r.STRUGGLE_TAPS * 2:
		r._struggle_tap(CLIENT, 50.0)  # a script: every tap in the same instant
	assert_true(r.held_by.has(CLIENT), "can't break free in one frame")
	var t := 60.0
	for i in r.STRUGGLE_TAPS + 1:
		r._struggle_tap(CLIENT, t)
		t += 0.1  # a fast human: 10 taps a second
	assert_false(r.held_by.has(CLIENT), "honest tapping still breaks free")


func test_slack_scales_with_long_holds() -> void:
	assert_almost_eq(HoldGate.required(1.0), 1.0 - HoldGate.SLACK, 0.001, "short holds: the flat slack")
	assert_almost_eq(HoldGate.required(8.0), 6.0, 0.001, "long holds: a quarter, for a late start packet")
	var starts := {}
	HoldGate.record(starts, CLIENT, "vault", 100.0)
	assert_true(HoldGate.ok(starts, CLIENT, "vault", 8.0, 106.5), "start arrived 1.5 s late: still fine")
	assert_false(HoldGate.ok(starts, CLIENT, "vault", 8.0, 105.0), "but not 3 s short")


func test_stale_starts_expire() -> void:
	var starts := {}
	HoldGate.record(starts, CLIENT, "vault", 0.0)  # "started" at spawn
	assert_false(HoldGate.ok(starts, CLIENT, "vault", 6.0, 6.0 + HoldGate.MAX_AGE + 1.0), "pre-charged hold")


func test_walking_off_cancels_the_hold() -> void:
	var starts := {}
	HoldGate.record(starts, CLIENT, "vault", 100.0, Vector3(30, 0, 30))
	assert_false(HoldGate.ok(starts, CLIENT, "vault", 6.0, 106.0, Vector3(0, 0, 0)), "started across the map")
	assert_true(HoldGate.ok(starts, CLIENT, "vault", 6.0, 106.0, Vector3(31, 1, 30)), "a step and a look around")


func test_starts_cleared_on_play_again_and_leave() -> void:
	var heist = HeistScript.new()
	add_child_autofree(heist)
	heist._hold_starts[CLIENT] = {"target": "vault", "t": 0.0}
	heist._take_starts[CLIENT] = {"target": "player:7", "t": 0.0}
	heist._forget_starts(CLIENT)
	assert_true(heist._hold_starts.is_empty() and heist._take_starts.is_empty(), "player left")
	heist._hold_starts[CLIENT] = {"target": "vault", "t": 0.0}
	heist.reset_state()
	assert_true(heist._hold_starts.is_empty(), "Play again")


func test_take_is_host_timed_too() -> void:
	var heist = HeistScript.new()
	add_child_autofree(heist)
	var now := Time.get_ticks_msec() / 1000.0
	heist._hold_starts[CLIENT] = {"target": "player:7", "t": now - 10.0}
	assert_false(heist.hold_ok(CLIENT, "player:7", 1.0, true), "an E hold doesn't count for T")
	heist._take_starts[CLIENT] = {"target": "player:7", "t": now - 10.0}
	assert_true(heist.hold_ok(CLIENT, "player:7", 1.0, true))
	var src: String = (HeistScript as Script).source_code
	assert_eq(src.find("func request_take("), -1, "the untimed request_take(from) is gone")
	var body := src.substr(src.find("func request_take_target("), 1600)
	assert_eq(body.count("hold_ok("), 3, "take, drag and a body pick-up (#410) all check the T hold")


func test_lag_bunched_taps_still_count() -> void:
	var r = preload("res://scripts/gameplay/restraints.gd").new()
	add_child_autofree(r)
	r.held_by[CLIENT] = 1
	for i in int(r.TAP_BURST):
		r._struggle_tap(CLIENT, 70.0)  # four honest taps arriving in one packet
	assert_eq(r._tap_bucket[CLIENT][0], 0.0, "all four counted")
	r._struggle_tap(CLIENT, 70.0)
	assert_eq(r._tap_bucket[CLIENT][0], 0.0, "the fifth in the same instant isn't")
