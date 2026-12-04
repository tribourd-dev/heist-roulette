extends "res://tests/unit/gb_room_harness.gd"
## The boardroom's ceremonial box (vault routes #478): on a keys night with
## `second_key` option 2 it holds the cabinet's key (3 s, a 6 m chime);
## otherwise a ribbon. With this script there's no fallback hook for option 2.


func before_all() -> void:
	await make(0)


func after_all() -> void:
	await unmake()


func before_each() -> void:
	fresh()


func test_box_empty_otherwise() -> void:
	assert_eq(lvl.vault_door.lock, "dial", "seed 0: no keys tonight")
	assert_eq(offer("brd_box").prompt, "Open the ceremonial box")
	use("brd_box")
	assert_eq(offer("brd_box").prompt, "A ceremonial ribbon. Very ceremonial.")
	assert_false(lvl.keyring.has_key("cabinet_key"))
	assert_eq(noises.size(), 1)
	assert_eq(noises[0][1], 6.0, "a chime")


func test_brd_placed() -> void:
	assert_true(in_room("brd_box", "BRD"), "seed 0")
	await make(1)
	assert_true(in_room("brd_box", "BRD"), "seed 1")


func test_box_holds_key_on_option_2() -> void:
	var s := _seed_for_box()
	assert_gt(s, 0, "a keys seed with the second key in the box")
	await make(s)
	assert_eq(lvl.vault_door.lock, "keys")
	assert_null(ob("key_cabinet"), "no fallback hook")
	assert_eq(offer("brd_box").time, 3.0)
	use("brd_box")
	assert_true(lvl.keyring.has_key("cabinet_key"))
	assert_eq(offer("brd_box").prompt, "Empty but for the ribbon")


## A layout seed on a keys night whose `second_key` is option 2 (odd: mirrored too).
func _seed_for_box() -> int:
	for s in range(3, 2000, 2):
		var ch := GBRoomRoles.choices_for_seed(s)
		if ch.lock == "keys" and ch.second_key == 2:
			return s
	return -1
