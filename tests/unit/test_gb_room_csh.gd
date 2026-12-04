extends "res://tests/unit/gb_room_harness.gd"
## The cash office's desk diary (vault routes #473): note `timelock_code`; with
## it the time-lock controller opens the gate with no laptop, in 6 s, silently.
## Without it the controller still wants the laptop.


func before_all() -> void:
	await make(0)


func after_all() -> void:
	await unmake()


func before_each() -> void:
	fresh()


func test_diary_gives_code() -> void:
	assert_eq(offer("csh_diary").prompt, "Read the cash officer's desk diary")
	assert_eq(offer("csh_diary").time, 2.0)
	use("csh_diary")
	assert_true(lvl.keyring.has_note("timelock_code"))
	assert_eq(kinds().count("note_taken"), 1)
	use("csh_diary")
	assert_eq(kinds().count("note_taken"), 1, "once")


func test_controller_without_code() -> void:
	stand_by("timelock_controller", Vector3(0, 0, 1.0))
	var info := offer("timelock_controller")
	assert_eq(info.prompt, "Needs a laptop")
	assert_true(info.get("info_only", false))
	ob("timelock_controller").request_interact("timelock_controller")
	assert_false(ob("timelock_gate").open)


func test_controller_with_code() -> void:
	use("csh_diary")
	noises.clear()
	stand_by("timelock_controller", Vector3(0, 0, 1.0))
	var info := offer("timelock_controller")
	assert_eq(info.prompt, "Key in the override code: open the gate")
	assert_eq(info.time, 6.0)
	assert_eq(offer("timelock_controller", 2).prompt, info.prompt, "a client's prompt agrees")
	ob("timelock_controller").request_interact("timelock_controller")
	assert_true(ob("timelock_gate").open, "the gate opens for good")
	assert_true("timelock_forced" in kinds())
	assert_eq(events[kinds().find("timelock_forced")][1].how, "code")
	assert_eq(noises, [], "silent")


func test_csh_placed() -> void:
	assert_true(in_room("csh_diary", "CSH"), "seed 0")
	await make(1)
	assert_true(in_room("csh_diary", "CSH"), "seed 1")
