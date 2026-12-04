extends "res://tests/unit/gb_room_case.gd"
## TRD (#488, vault-routes spec section 3b): the SELL! bell's stampede draws
## every eye: every camera but the trading floor's and the mezzanine's jammed
## 20 s, GuardTea to the trading floor 20 s; nothing in the alarm.

const Trd := preload("res://scripts/levels/grand_bank/roles/trd_rush.gd")


func _ring() -> void:
	heist.heist_event.emit("sell_bell", {"by": id()})


func after_each() -> void:
	for c in lvl.cameras:
		c.jammed_left = 0.0


func test_numbers() -> void:
	var l := lever("TrdRush")
	assert_eq(l.lever_id, "trd_rush")
	assert_numbers(l, 0.0, 20.0, 0.0, 0, 0.0, "GuardTea")


func test_bell_blinds_other_cameras() -> void:
	_ring()
	assert_true(lever("TrdRush").active())
	var watching := 0
	for c in lvl.cameras:
		if str(c.name) in ["CamTrading", "CamMezzanine"]:
			assert_false(c.is_jammed(), "%s watches the floor" % c.name)
			watching += 1
		else:
			assert_eq(c.jammed_left, 20.0, "%s unwatched for 20 s" % c.name)
	assert_eq(watching, 2)


func test_tea_guard_to_floor() -> void:
	_ring()
	var tea := person("GuardTea")
	assert_true(lvl.errands.on_errand(tea))
	assert_eq(lvl.errands.errand_of(tea), "stampede")
	assert_eq(errand_left(tea), 20.0)
	assert_true(GrandBankRooms.contains("TRD", 1, lvl._m(errand_to(tea))), "on the trading floor")


func test_rings_again() -> void:
	var l := lever("TrdRush")
	_ring()
	at(l, 45.0)  # the bell's own cooldown
	_ring()
	assert_true(l.active(), "every time the bell rings")
	assert_eq(l.used, 2)


func test_not_in_alarm() -> void:
	heist.state = heist.State.ALARM
	_ring()
	assert_false(lever("TrdRush").active())
	for c in lvl.cameras:
		assert_false(c.is_jammed(), "%s still watched" % c.name)
	assert_false(lvl.errands.on_errand(person("GuardTea")))


func test_reset() -> void:
	_ring()
	heist.reset_state()
	assert_false(lvl.errands.on_errand(person("GuardTea")))
	assert_false(lever("TrdRush").active())
