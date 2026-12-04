extends "res://tests/unit/gb_room_harness.gd"
## Mr Fennimore's bowler hat (vault routes #481): he replaces Customer5 (the
## budget stays 30), dozes in the private lounge, his hat (3 s, masked or not)
## is `vip_pass`, a loud noise within 6 m wakes him, and if his hat's gone he
## goes to tell a guard on whoever took it.


func before_all() -> void:
	await make(0)


func after_all() -> void:
	await unmake()


func before_each() -> void:
	fresh()


func _vip() -> Civilian:
	for c in lvl.civilians:
		if str(c.name) == "MrFennimore":
			return c
	return null


func _hat() -> Node:
	return ob("pvt_hat")


func test_budget_unchanged() -> void:
	assert_eq(GBPopulation.planned_count(lvl, "normal", 4), 30)
	assert_not_null(_vip(), "Mr Fennimore is in")
	for c in lvl.civilians:
		assert_ne(str(c.name), "Customer5", "he replaced Customer5")
	var p := _vip().global_position - lvl.global_position
	if lvl.mirrored:
		p.x = -p.x
	assert_true(GrandBankRooms.contains("PVT", 1, p), "dozing in the private banking lounge")


func test_take_hat() -> void:
	assert_true(_vip().inert, "asleep")
	assert_eq(offer("pvt_hat").prompt, "Borrow Mr Fennimore's bowler hat (don't wake him)")
	assert_eq(offer("pvt_hat").time, 3.0)
	use("pvt_hat")
	assert_true(lvl.keyring.has_key("vip_pass"))
	assert_true(_hat().asleep and _vip().inert, "he keeps sleeping")
	assert_eq(noises, [], "quietly")


func test_unmasked_can_take_it() -> void:
	heist.unmasked_ids = PackedInt32Array([id()])
	assert_false(offer("pvt_hat").is_empty(), "a customer can lift it too")
	use("pvt_hat")
	assert_true(lvl.keyring.has_key("vip_pass"))


func test_noise_wakes_him() -> void:
	use("pvt_hat")
	heist.make_noise(_vip().global_position + Vector3(10, 0, 0), 4.0)
	assert_true(_hat().asleep, "10 m away: he sleeps on")
	heist.make_noise(_vip().global_position + Vector3(1, 0, 0), 1.0)
	assert_true(_hat().asleep, "a whisper: he sleeps on")
	heist.make_noise(_vip().global_position + Vector3(3, 0, 0), 4.0)
	assert_false(_hat().asleep, "woken")
	assert_false(_vip().inert)
	assert_true("vip_woke" in kinds())
	assert_eq(_vip().cstate, Civilian.CState.RUN, "off to tell a guard")
	assert_eq(_vip().reporting_on, id(), "on whoever took his hat")
	assert_eq(offer("pvt_hat"), {}, "awake and hatless: nothing to take")


func test_woken_with_hat_on() -> void:
	heist.make_noise(_vip().global_position + Vector3(2, 0, 0), 5.0)
	assert_false(_hat().asleep)
	assert_ne(_vip().cstate, Civilian.CState.RUN, "his hat's on: nothing to report")
	assert_eq(offer("pvt_hat").prompt, "Mr Fennimore is awake. Keep your hands to yourself.")
	fresh()
	assert_true(_hat().asleep and _vip().inert, "Play again: asleep again")


func test_hat_cycles_man_trap() -> void:
	use("pvt_hat")
	assert_eq(lvl.keyring.has_pass("man_trap"), "vip_pass")


func test_pvt_placed() -> void:
	assert_true(in_room("pvt_hat", "PVT"), "seed 0")
	await make(1)
	assert_true(in_room("pvt_hat", "PVT"), "seed 1")
