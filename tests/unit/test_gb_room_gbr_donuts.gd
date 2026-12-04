extends "res://tests/unit/gb_room_case.gd"
## GBR donuts (#489, vault-routes spec section 3b): the donut box on the break
## room's table (2 s) makes it donut time: the next two guards passing within
## 12 m stop there 30 s each; the third walks on; once a heist; Play again.

const Gbr := preload("res://scripts/levels/grand_bank/roles/gbr_donuts.gd")
const ONE := 3.7


func after_each() -> void:
	lvl.errands.reset()
	for n in ["GuardWing", "GuardOperator", "GuardDesk"]:
		person(n).reset()


func _donuts() -> GBLever:
	return lever("GbrDonuts")


func _box() -> Node3D:
	return _donuts().get("box")


func test_numbers() -> void:
	assert_numbers(_donuts(), 2.0, 30.0, 0.0, 1, 0.0, "")
	assert_eq(_donuts().lever_id, "gbr_donuts")


func test_box_on_table() -> void:
	var l := _donuts()
	var box := _box()
	assert_true(box in heist.get_items())
	assert_true(box.is_pickable(), "on the canteen's shelf")
	assert_true(GrandBankRooms.contains("CAN", 0, lvl._m(lvl.to_local(box.global_position))), "in the canteen")
	assert_eq(l.get_interaction("gbr_table", id()), {}, "nothing to put down")
	box.carried_by = id()
	assert_eq(l.get_interaction("gbr_table", id()), {"prompt": "Put the donuts on the table", "time": 2.0})
	assert_true(l.call("deliver", id()))
	assert_true(l.active())
	assert_eq(box.carried_by, 0)
	assert_lt(box.global_position.distance_to(l.spot()), 0.5, "on the table")
	assert_false(box.is_pickable())


func test_next_two_guards_stop() -> void:
	var l := _donuts()
	_box().carried_by = id()
	l.call("deliver", id())
	var table := lvl.to_global(lvl._m(Gbr.TABLE))
	var names := ["GuardWing", "GuardOperator", "GuardDesk"]
	var i := 0
	for n in names:
		var g := person(n)
		g.global_position = table + Vector3(2.0 + i, 0, 0) * (-1.0 if lvl.mirrored else 1.0)
		g.global_position.y = table.y
		i += 1
	lvl.errands.step(0.2)
	var stopped := 0
	for n in names:
		if lvl.errands.errand_of(person(n)) == "donuts":
			stopped += 1
			assert_eq(errand_left(person(n)), 30.0, "%s: 30 s" % n)
	assert_eq(stopped, 2, "two guards stop; the third walks on")
	lvl.errands.step(0.2)
	stopped = 0
	for n in names:
		if lvl.errands.errand_of(person(n)) == "donuts":
			stopped += 1
	assert_eq(stopped, 2, "still two")


func test_far_guard_walks_on() -> void:
	var l := _donuts()
	_box().carried_by = id()
	l.call("deliver", id())
	var g := person("GuardWing")
	g.global_position = lvl.to_global(lvl._m(Vector3(14, ONE, -18)))  # 26 m off
	lvl.errands.step(0.2)
	assert_false(lvl.errands.on_errand(g))


func test_once() -> void:
	var l := _donuts()
	_box().carried_by = id()
	l.call("deliver", id())
	_box().carried_by = id()
	at(l, 500.0)
	assert_false(l.call("deliver", id()), "once a heist")
	_box().carried_by = 0


func test_reset() -> void:
	var l := _donuts()
	_box().carried_by = id()
	l.call("deliver", id())
	heist.reset_state()
	assert_eq(l.used, 0)
	assert_true(_box().is_pickable(), "back on the shelf")
	assert_lt(_box().global_position.distance_to(lvl.to_global(lvl._m(Gbr.SHELF))), 1.5)
