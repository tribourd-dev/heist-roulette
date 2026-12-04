extends "res://tests/unit/gb_room_harness.gd"
## The guards' key cabinet (vault routes #483): `override_key` (2 s); with it
## the booth's override holds both man-trap doors 30 s with nobody on the
## button, then needs 90 s to reset; without it the override is unchanged.


func before_all() -> void:
	await make(0)


func after_all() -> void:
	await unmake()


func before_each() -> void:
	fresh()


func _run(seconds: float) -> void:
	var t := 0.0
	var ov := ob("mantrap_override")
	while t < seconds:
		lvl.man_trap._physics_process(0.1)
		ov._physics_process(0.1)
		t += 0.1


func _both_open() -> bool:
	return lvl.man_trap.door_out.open and lvl.man_trap.door_in.open


func test_cabinet_gives_override_key() -> void:
	assert_eq(offer("gbr_cabinet").prompt, "Take the override key from the key cabinet")
	assert_eq(offer("gbr_cabinet").time, 2.0)
	use("gbr_cabinet")
	assert_true(lvl.keyring.has_key("override_key"))


func test_override_with_key() -> void:
	lvl.keyring.give("override_key", id())
	stand_by("mantrap_override", Vector3(0, 0, 0))
	var info := offer("mantrap_override")
	assert_eq(info.prompt, "Turn the override key: both doors open for 30 s")
	assert_eq(info.time, 1.0)
	assert_false(info.has("hold_action"), "turn it and walk away")
	ob("mantrap_override").request_interact("mantrap_override")
	assert_true(_both_open())
	me.global_position = FAR
	_run(29.0)
	assert_true(_both_open(), "still held with nobody at the button")
	_run(2.0)
	assert_false(_both_open(), "30 s later they shut")
	stand_by("mantrap_override", Vector3(0, 0, 0))
	assert_true(offer("mantrap_override").has("hold_action"), "resetting: just the button")
	assert_string_contains(offer("mantrap_override").hint, "The key resets in")
	_run(89.5)
	assert_eq(offer("mantrap_override").prompt, "Turn the override key: both doors open for 30 s", "90 s later it turns again")


func test_override_without_key_unchanged() -> void:
	stand_by("mantrap_override", Vector3(0, 0, 0))
	var info := offer("mantrap_override")
	assert_eq(info.prompt, "Hold the override: both doors open")
	assert_eq(info.hold_action, "override:mantrap_override")
	ob("mantrap_override").request_interact("mantrap_override")
	assert_false(_both_open(), "no key: a plain use does nothing")


func test_gbr_placed() -> void:
	assert_true(in_room("gbr_cabinet", "GBR"), "seed 0")
	await make(1)
	assert_true(in_room("gbr_cabinet", "GBR"), "seed 1")
