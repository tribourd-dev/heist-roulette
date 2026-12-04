extends "res://tests/unit/gb_room_harness.gd"
## The plant room's maintenance key (vault routes #482): a hook with
## `maintenance_key`, which opens the control booth's back door from outside.


func before_all() -> void:
	await make(0)


func after_all() -> void:
	await unmake()


func before_each() -> void:
	fresh()


func test_hook_gives_key() -> void:
	assert_eq(offer("plt_key").prompt, "Take the plant room's maintenance key")
	assert_eq(offer("plt_key", 2).prompt, "Take the plant room's maintenance key", "a client's prompt agrees")
	use("plt_key")
	assert_true(lvl.keyring.has_key("maintenance_key"))
	assert_eq(lvl.keyring.has_pass("booth_door"), "maintenance_key")
	fresh()
	assert_false(ob("plt_key").open, "Play again: back on its hook")


func test_opens_booth_door_from_outside() -> void:
	var door: Obstacle = ob("booth_door")
	assert_false(door.open, "seed 0: the booth's back door is shut")
	lvl.keyring.give("maintenance_key", id())
	# Outside the booth, in the corridor to its west.
	me.global_position = door.global_position * Vector3(1, 0, 1) + Vector3(0, -7.4, 0) + lvl._m(Vector3(-1.0, 0, 0))
	var locks: GBKeyLocks = lvl.get_node("KeyLocks")
	assert_eq(locks.get_interaction("booth_door", id()).prompt, "Open with the plant room's maintenance key")
	locks.request_interact("booth_door")
	assert_true(door.open)
	assert_true("key_used" in kinds())


func test_plt_placed() -> void:
	assert_true(in_room("plt_key", "PLT"), "seed 0")
	await make(1)
	assert_true(in_room("plt_key", "PLT"), "seed 1")
