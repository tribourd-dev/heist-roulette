extends "res://tests/unit/gb_room_case.gd"
## CAF (#486, vault-routes spec section 3b): the decaf swap. The order is up
## only between bank seconds 240 and 300 (2 s); the tray is a one-hand item;
## on the control room's desk (2 s) the operator dozes: cameras dark and
## unwatched 60 s; a masked player carrying it is spotted like one with loot;
## once a heist.

const Caf := preload("res://scripts/levels/grand_bank/roles/caf_decaf.gd")


func after_each() -> void:
	for c in lvl.cameras:
		c.jammed_left = 0.0
	var l := lever("CafDecaf")
	l.tray.carried_by = 0


func _decaf() -> GBLever:
	return lever("CafDecaf")


func test_numbers() -> void:
	assert_numbers(_decaf(), 2.0, 60.0, 0.0, 1, 0.0, "GuardOperator")
	assert_eq(_decaf().lever_id, "caf_decaf")


func test_order_window() -> void:
	var l := _decaf()
	lvl.clock.elapsed = 239.0
	assert_true(l.get_interaction("caf_order", id()).get("info_only", false), "not up yet")
	assert_false(l.call("swap", id()))
	lvl.clock.elapsed = 240.0
	assert_eq(l.get_interaction("caf_order", id()), {"prompt": "Swap the control room's order for decaf", "time": 2.0})
	lvl.clock.elapsed = 300.0
	assert_eq(l.get_interaction("caf_order", id()).time, 2.0, "still up at 300")
	lvl.clock.elapsed = 300.5
	assert_true(l.get_interaction("caf_order", id()).get("info_only", false), "gone up")
	assert_false(l.call("swap", id()))
	assert_false(l.get("tray").is_pickable(), "no tray without a swap")


func test_tray_is_one_hand() -> void:
	var l := _decaf()
	lvl.clock.elapsed = 250.0
	assert_true(l.call("swap", id()))
	var tray: Node3D = l.get("tray")
	assert_true(tray in heist.get_items(), "an item like any other")
	assert_true(tray.is_pickable())
	tray.carried_by = id()
	assert_eq(heist.carried_item(id()), tray, "it takes the hand")
	assert_eq(l.get_interaction("caf_desk", id()), {"prompt": "Put the decaf on the monitor desk", "time": 2.0})
	tray.carried_by = 0
	assert_eq(l.get_interaction("caf_desk", id()), {}, "nothing to put down")


func test_delivered_tray() -> void:
	var l := _decaf()
	lvl.clock.elapsed = 250.0
	l.call("swap", id())
	var tray: Node3D = l.get("tray")
	tray.carried_by = id()
	assert_true(lvl.cameras_watched())
	assert_true(l.call("deliver", id()))
	assert_eq(tray.carried_by, 0, "on the desk")
	assert_lt(tray.global_position.distance_to(l.spot()), 0.5)
	assert_false(tray.is_pickable())
	assert_true(l.active())
	for c in lvl.cameras:
		assert_eq(c.jammed_left, 60.0, "%s dark" % c.name)
	assert_false(lvl.cameras_watched(), "the operator dozes")
	assert_true(lvl.errands.on_errand(person("GuardOperator")), "standing at his post")
	at(l, 250.0 + 60.0)
	assert_true(lvl.cameras_watched(), "awake after 60 s")


func test_masked_tray_is_suspicious() -> void:
	var l := _decaf()
	lvl.clock.elapsed = 250.0
	l.call("swap", id())
	var tray: Node3D = l.get("tray")
	tray.carried_by = id()
	heist.unmasked_ids = PackedInt32Array([id()])
	me.global_position = lvl.to_global(lvl._m(Vector3(-20, 0, -4)))  # the public cafe
	assert_eq(heist.spot_factor(me), 0.0, "unmasked in the cafe: a waiter")
	heist.unmasked_ids = PackedInt32Array()
	assert_gt(heist.spot_factor(me), 0.0, "masked, tray or not: spotted like loot")


func test_once() -> void:
	var l := _decaf()
	lvl.clock.elapsed = 250.0
	l.call("swap", id())
	var tray: Node3D = l.get("tray")
	tray.carried_by = id()
	l.call("deliver", id())
	tray.carried_by = id()
	at(l, 400.0)
	assert_false(l.call("deliver", id()), "once a heist")
	assert_false(l.call("swap", id()))


func test_reset() -> void:
	var l := _decaf()
	lvl.clock.elapsed = 250.0
	l.call("swap", id())
	heist.reset_state()
	assert_false(l.get("swapped"))
	assert_eq(l.used, 0)
