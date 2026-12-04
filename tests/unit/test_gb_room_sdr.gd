extends "res://tests/unit/gb_room_case.gd"
## SDR (#499, vault routes plan "routes and tools", Task 4): the appointment
## desk. Book a viewing unmasked (6 s, the clerk at work); the vault clerk walks
## the booker (within 4 m) to the day gate and opens it; masking up or straying
## 8 m ends it; grabbing her raises the alarm, as with the head teller.


func _desk() -> GBSdrDesk.Desk:
	return lvl.obstacles["sdr_desk"] as GBSdrDesk.Desk


func _clerk() -> Civilian:
	return person(GBSdrDesk.CLERK) as Civilian


func _unmask() -> void:
	heist.unmasked_ids = PackedInt32Array([id()])


func _stand() -> Vector3:
	return lvl.to_global(lvl._m(GBSdrDesk.GATE_STAND))


## Book, then stand by the clerk so the escort starts.
func _booked_and_walking() -> void:
	_unmask()
	assert_true(_desk().book(id()))
	me.global_position = _clerk().global_position + Vector3(1.5, 0, 0)
	_desk().tick()


func before_each() -> void:
	super.before_each()
	_clerk().reset()
	lvl.obstacles["day_gate"].reset()
	_desk().reset()
	lvl.errands.reset()


func test_book_unmasked() -> void:
	var d := _desk()
	assert_eq(d.get_interaction("sdr_desk", id()).get("info_only"), true, "masked: customers only")
	assert_false(d.book(id()), "masked can't book")
	_unmask()
	assert_eq(d.get_interaction("sdr_desk", id()), {"prompt": GBSdrDesk.BOOK_TEXT, "time": 6.0}, "unmasked: a 6 s hold")
	_clerk().cstate = Civilian.CState.PANIC
	assert_false(d.book(id()), "not while the clerk isn't at work")
	assert_true(d.get_interaction("sdr_desk", id()).get("info_only", false))
	_clerk().cstate = Civilian.CState.IDLE
	assert_true(d.book(id()))
	assert_eq(d.stage, GBSdrDesk.Stage.BOOKED)
	assert_has(kinds(), "viewing_booked")
	assert_true(d.get_interaction("sdr_desk", id()).get("info_only", false), "booked: says where to go")


func test_escort_opens_day_gate() -> void:
	var c := _clerk()
	_unmask()
	_desk().book(id())
	_desk().tick()
	assert_eq(_desk().stage, GBSdrDesk.Stage.BOOKED, "she waits until the booker finds her")
	me.global_position = c.global_position + Vector3(1.5, 0, 0)
	_desk().tick()
	assert_eq(_desk().stage, GBSdrDesk.Stage.ESCORT)
	assert_eq(lvl.errands.errand_of(c), "viewing", "she walks off on an errand")
	var to := lvl._m(GBSdrDesk.GATE_STAND)
	assert_eq(c.wander, [to] as Array[Vector3], "towards the day gate")
	# The booker lags 6 m behind: she waits.
	me.global_position = c.global_position + Vector3(6, 0, 0)
	_desk().tick()
	assert_eq(c.wander.size(), 1)
	assert_ne(c.wander[0], to, "she waits for them")
	assert_eq(_desk().stage, GBSdrDesk.Stage.ESCORT, "6 m isn't straying")
	# At the gate with the booker beside her: it opens.
	c.global_position = _stand()
	me.global_position = _stand() + Vector3(2, 0, 0)
	_desk().tick()
	assert_true(lvl.obstacles["day_gate"].open, "the day gate opens")
	assert_eq(lvl.obstacles["day_gate"].how, "keyholder")
	assert_has(kinds(), "keyholder_opened")
	assert_eq(_desk().stage, GBSdrDesk.Stage.DONE)
	assert_false(lvl.errands.on_errand(c), "then back to her desk")
	assert_false(heist.is_alarm())


func test_no_open_without_booker() -> void:
	var c := _clerk()
	_booked_and_walking()
	c.global_position = _stand()
	me.global_position = _stand() + Vector3(6, 0, 0)
	_desk().tick()
	assert_false(lvl.obstacles["day_gate"].open, "not with the booker 6 m back")


func test_escort_breaks_masked() -> void:
	var c := _clerk()
	_booked_and_walking()
	heist.unmasked_ids = PackedInt32Array()
	_desk().tick()
	assert_eq(_desk().stage, GBSdrDesk.Stage.IDLE, "masking up ends it")
	assert_false(lvl.errands.on_errand(c), "she goes back")
	assert_false(lvl.obstacles["day_gate"].open)
	assert_false(heist.is_alarm())


func test_escort_breaks_strayed() -> void:
	var c := _clerk()
	_booked_and_walking()
	me.global_position = c.global_position + Vector3(8.5, 0, 0)
	_desk().tick()
	assert_eq(_desk().stage, GBSdrDesk.Stage.IDLE, "more than 8 m away ends it")
	assert_false(lvl.errands.on_errand(c))
	_unmask()
	assert_true(_desk().book(id()), "and they can book again")


func test_grabbing_clerk_alarms() -> void:
	var c := _clerk()
	_booked_and_walking()
	c.set_held(id())
	_desk().tick()
	assert_true(heist.is_alarm(), "she hits the panic button")
	assert_eq(_desk().stage, GBSdrDesk.Stage.IDLE)
	assert_false(lvl.obstacles["day_gate"].open)


func test_reset() -> void:
	_booked_and_walking()
	heist.reset_state()
	assert_eq(_desk().stage, GBSdrDesk.Stage.IDLE, "Play again: no booking")
	assert_eq(_desk().booker, 0)
