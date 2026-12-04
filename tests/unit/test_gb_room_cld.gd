extends "res://tests/unit/gb_room_case.gd"
## CLD (#491, vault-routes spec section 3b): cold storage. A thrown thing
## landing in the freezer with the rover within 10 m sends him to look; shut
## in, he's out for 120 s, then he bangs out and searches the cold store; too
## far, no lure.

const Cld := preload("res://scripts/levels/grand_bank/roles/cld_cold.gd")
const B1 := -3.7

var item: Node3D


func before_each() -> void:
	super.before_each()
	var fz := lvl.set_pieces.freezer
	fz.latched = false
	fz.reset()
	var rover := person("GuardRover")
	rover.reset()
	rover._investigate_point = null
	item = null
	for it in heist.get_items():
		if it.get("furniture") != null and it.carried_by == 0:
			item = it
			break


func after_each() -> void:
	if item != null:
		item.flying = false
		item.reset()


## `item` thrown and landing at unmirrored `p`.
func _land_at(p: Vector3) -> Node3D:
	var l := lever("CldCold") as GBLever
	item.flying = true
	l.call("step_lure")
	item.global_position = lvl.to_global(lvl._m(p))
	item.flying = false
	return l.call("step_lure")


func test_numbers() -> void:
	var l := lever("CldCold")
	assert_eq(l.lever_id, "cld_cold")
	assert_numbers(l, 0.0, 120.0, 0.0, 1, 0.0, "GuardRover")


func test_lure_by_throw() -> void:
	assert_not_null(item, "something to throw")
	var rover := person("GuardRover")
	rover.global_position = lvl.to_global(lvl._m(Vector3(-14.0, B1, -40.0)))  # in the cold store, 6 m off
	var landed := _land_at(Vector3(-20.0, B1, -42.0) + Vector3(0, 0.25, 0))
	assert_eq(landed, item, "it landed in the freezer")
	assert_true(rover.is_investigating(), "the rover goes to look at it")
	assert_lt(Vector2(rover._investigate_point.x - item.global_position.x, rover._investigate_point.z - item.global_position.z).length(), 1.5)
	assert_true("freezer_lure" in kinds())


func test_too_far() -> void:
	var rover := person("GuardRover")
	rover.global_position = lvl.to_global(lvl._m(Vector3(-5.0, B1, -42.0)))  # 15 m off
	assert_null(_land_at(Vector3(-20.0, B1, -42.0) + Vector3(0, 0.25, 0)))
	assert_false(rover.is_investigating(), "too far to notice")


func test_outside_the_freezer() -> void:
	var rover := person("GuardRover")
	rover.global_position = lvl.to_global(lvl._m(Vector3(-20.0, B1, -33.0)))
	assert_null(_land_at(Vector3(-20.0, B1, -31.0) + Vector3(0, 0.25, 0)), "the stores, not the freezer")
	assert_false(rover.is_investigating())


func test_shut_in_120() -> void:
	var rover := person("GuardRover")
	var fz := lvl.set_pieces.freezer
	rover.global_position = lvl.to_global(lvl._m(Vector3(-20.0, B1, -42.0)))
	fz._use("freezer_latch", id())
	assert_true(fz.latched)
	assert_true(rover.is_out(), "shut in the cold: out of the run")
	var l := lever("CldCold")
	assert_true(l.active(), "the rover's on ice")
	assert_true(lvl.banner_lines(id())[0].begins_with("The rover is on ice"))
	fz._physics_process(WalkInFreezer.GUARD_TIME - 1.0)
	assert_true(fz.latched, "still shut at 119 s")
	assert_true(rover.is_out())
	fz._physics_process(1.0)
	assert_false(fz.latched, "120 s: he bangs it open")
	assert_true("freezer_banged_out" in kinds())
	rover.down_left = 0.0  # he comes round
	rover.limp_body = null
	fz._physics_process(0.1)
	assert_true(rover.is_investigating(), "cross, he searches the cold store")
	var search := lvl.to_global(lvl._m(WalkInFreezer.SEARCH_AT))
	assert_lt(Vector2(rover._investigate_point.x - search.x, rover._investigate_point.z - search.z).length(), 2.0)


func test_let_out_early_ends_it() -> void:
	var rover := person("GuardRover")
	var fz := lvl.set_pieces.freezer
	rover.global_position = lvl.to_global(lvl._m(Vector3(-20.0, B1, -42.0)))
	fz._use("freezer_latch", id())
	var l := lever("CldCold")
	assert_true(l.active())
	fz._use("freezer_latch", id())  # unlatched
	rover.down_left = 0.0
	rover.limp_body = null
	l.tick()
	assert_false(l.active(), "not on ice any more")


func test_not_in_alarm() -> void:
	heist.state = heist.State.ALARM
	var rover := person("GuardRover")
	rover.global_position = lvl.to_global(lvl._m(Vector3(-14.0, B1, -40.0)))
	assert_null(_land_at(Vector3(-20.0, B1, -42.0) + Vector3(0, 0.25, 0)))
