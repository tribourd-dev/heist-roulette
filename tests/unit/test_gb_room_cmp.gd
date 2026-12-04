extends "res://tests/unit/gb_room_harness.gd"
## The company seal (vault routes #480): with the diary's note, stamp an
## inspection order (4 s), which cycles the man-trap like a badge.


func before_all() -> void:
	await make(0)


func after_all() -> void:
	await unmake()


func before_each() -> void:
	fresh()


func test_needs_the_diary() -> void:
	var info := offer("cmp_seal")
	assert_eq(info.prompt, "Stamp what? You need the president's diary note")
	assert_true(info.get("info_only", false))
	use("cmp_seal")
	assert_false(lvl.keyring.has_key("inspection_order"))


func test_stamp_gives_order() -> void:
	lvl.keyring.give_note("inspection_time", id())
	assert_eq(offer("cmp_seal").prompt, "Stamp an inspection order with the company seal")
	assert_eq(offer("cmp_seal").time, 4.0)
	assert_eq(offer("cmp_seal", 2).prompt, "Stamp an inspection order with the company seal", "a client's prompt agrees")
	use("cmp_seal")
	assert_true(lvl.keyring.has_key("inspection_order"))


func test_order_cycles_man_trap() -> void:
	lvl.keyring.give_note("inspection_time", id())
	use("cmp_seal")
	assert_eq(lvl.keyring.has_pass("man_trap"), "inspection_order")


func test_cmp_placed() -> void:
	assert_true(in_room("cmp_seal", "CMP"), "seed 0")
	await make(1)
	assert_true(in_room("cmp_seal", "CMP"), "seed 1")
