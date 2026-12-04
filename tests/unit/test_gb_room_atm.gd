extends "res://tests/unit/gb_room_harness.gd"
## The ATM's engineer card (vault routes #475): three thumps within 20 s (bank
## clock) give `engineer_card` once, the ATM goes out of order, and the card
## opens the hoist gates.


func before_all() -> void:
	await make(0)


func after_all() -> void:
	await unmake()


func before_each() -> void:
	fresh()


func _card() -> Node:
	return lvl.get_node("ATMCard")


func _thump(at: float) -> void:
	lvl.clock.elapsed = at
	heist.heist_event.emit("atm_thumped", {"by": id(), "paid": false})


func test_three_thumps_give_card() -> void:
	_thump(100.0)
	_thump(106.0)
	assert_false(lvl.keyring.has_key("engineer_card"), "two thumps: not yet")
	_thump(119.0)
	assert_true(lvl.keyring.has_key("engineer_card"))
	assert_true("atm_card" in kinds())
	assert_eq(events[kinds().find("atm_card")][1], {"by": id()})


func test_slow_thumps_dont() -> void:
	_thump(100.0)
	_thump(111.0)
	_thump(122.0)
	assert_false(lvl.keyring.has_key("engineer_card"), "11 s apart: never three in 20 s")
	assert_false("atm_card" in kinds())


func test_real_thumps() -> void:
	var gags: GBSetPiece
	for p in get_tree().get_nodes_in_group("interaction_providers"):
		if p is GBGags:
			gags = p
	assert_not_null(gags)
	me.global_position = lvl.to_global(lvl._m(GBGags.ATM + Vector3(0.9, 0, 0)))
	for i in 3:
		gags.request_interact("atm")
	assert_eq(kinds().count("atm_thumped"), 3)
	assert_true(lvl.keyring.has_key("engineer_card"), "the gag's own thumps count")


func test_out_of_order_after() -> void:
	for t in [10.0, 11.0, 12.0]:
		_thump(t)
	assert_true(_card().out_of_order)
	_card()._process(0.0)
	assert_true(_card().notice.visible, "OUT OF ORDER")
	assert_eq(_card().notice.text, "OUT OF\nORDER")  # taped on the screen, two lines (#574)
	for t in [13.0, 14.0, 15.0]:
		_thump(t)
	assert_eq(kinds().count("atm_card"), 1, "the card is given once")
	fresh()
	assert_false(_card().out_of_order, "Play again: back in order")


func test_card_opens_hoist_gate() -> void:
	for t in [10.0, 11.0, 12.0]:
		_thump(t)
	var gate: Obstacle = ob("hoist_gate")
	me.global_position = gate.global_position + Vector3(0, -1.2, 0) + lvl._m(Vector3(1.0, 0, 0))
	var locks: GBKeyLocks = lvl.get_node("KeyLocks")
	assert_eq(locks.get_interaction("hoist_gate", id()).prompt, "Open with the engineer's maintenance card")
	locks.request_interact("hoist_gate")
	assert_true(gate.open)
