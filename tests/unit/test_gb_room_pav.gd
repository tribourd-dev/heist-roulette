extends "res://tests/unit/gb_room_harness.gd"
## The pavilion lookout (vault routes #484): a crew member at the window is the
## lookout; in the alarm the crew's banner says when the police come, 30 s
## before anyone else would know; on the delivery night it says when the
## armoured car's door goes up, 30 s ahead.

const PavLookout := preload("res://scripts/levels/grand_bank/roles/pav_lookout.gd")


func before_all() -> void:
	await make(0)


func after_all() -> void:
	await unmake()


func before_each() -> void:
	fresh()


func _node() -> Node:
	return lvl.get_node("PavLookout")


func _lines() -> PackedStringArray:
	return lvl.banner_lines(id())


func test_lookout_spot() -> void:
	var spot := GBRoomRoles.spot(lvl, "PAV")
	me.global_position = spot + Vector3(0.5, 0, 0.5)
	_node().step()
	assert_eq(_node().lookout_by, id(), "at the window")
	me.global_position = spot + Vector3(3.0, 0, 0)
	_node().step()
	assert_eq(_node().lookout_by, 0, "walked off")


func test_police_early() -> void:
	assert_eq(PavLookout.police_warn_at(true) - PavLookout.POLICE_WARN, 30.0, "30 s more than the plain warning")
	assert_eq(PavLookout.police_warn_at(false), 0.0)
	heist.raise_alarm("test")
	heist.time_left = 55.0
	_node().step()
	assert_eq(_lines(), PackedStringArray(), "nobody at the window")
	me.global_position = GBRoomRoles.spot(lvl, "PAV")
	_node().step()
	assert_has(_lines(), "Lookout: police in 55 s!")
	heist.time_left = 75.0
	assert_false("Lookout: police in 75 s!" in _lines(), "not that far out")


func test_pav_placed() -> void:
	var spot := GBRoomRoles.spot(lvl, "PAV")
	assert_true(GrandBankRooms.contains("PAV", 1, spot), "seed 0")
	await make(1)
	var s1 := GBRoomRoles.spot(lvl, "PAV")
	assert_true(GrandBankRooms.contains("PAV", 1, Vector3(-s1.x, s1.y, s1.z)), "seed 1")
	assert_eq(_node().spot, s1)


func test_car_approach() -> void:
	await make(0, "armoured_car")
	var nights: BankNights = heist.get_nights()
	assert_eq(nights.night_id(), "armoured_car")
	me.global_position = GBRoomRoles.spot(lvl, "PAV")
	heist.heist_seconds = nights.night.fire_at - 50.0
	_node().step()
	assert_eq(_lines(), PackedStringArray(), "50 s out: not yet")
	heist.heist_seconds = nights.night.fire_at - 20.0
	_node().step()
	assert_has(_lines(), "Lookout: the armoured car is coming, the bay door opens in 20 s")
	me.global_position = FAR
	_node().step()
	assert_eq(_lines(), PackedStringArray(), "no lookout: no line")
