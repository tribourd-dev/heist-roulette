extends "res://tests/unit/gb_room_case.gd"
## CAN (#487, vault-routes spec section 3b): the lunch bell. Its numbers; who
## goes to lunch (and who stays); two errands at once (the later wins); Play
## again puts everyone back.

const Can := preload("res://scripts/levels/grand_bank/roles/can_bell.gd")
const LUNCH: Array[String] = ["GuardTea", "Teller", "Barista", "LoanOfficer", "MailClerk", "Trader"]


func test_numbers() -> void:
	var l := lever("CanBell")
	assert_eq(l.lever_id, "can_bell")
	assert_numbers(l, 1.0, 90.0, 240.0, 2, 15.0, "GuardTea")
	assert_eq(l.get_interaction("can_bell", id()), {"prompt": "Ring the lunch bell", "time": 1.0})


func test_errand_list() -> void:
	var l := lever("CanBell")
	assert_true(l.pull(id()))
	var canteen := lvl._m(Can.TABLE)
	for n in LUNCH:
		var p := person(n)
		assert_not_null(p, n)
		assert_true(lvl.errands.on_errand(p), "%s goes to lunch" % n)
		assert_eq(lvl.errands.errand_of(p), "lunch")
		assert_eq(errand_left(p), 90.0, "%s: 90 s" % n)
		assert_lt(Vector2(errand_to(p).x - canteen.x, errand_to(p).z - canteen.z).length(), 3.0, "%s: in the canteen" % n)
		assert_true(GrandBankRooms.contains("CAN", 0, lvl._m(errand_to(p))), "%s's spot is in the canteen" % n)
	for n in ["HeadTeller", "Manager", "GuardHall", "GuardDesk"]:
		var p := person(n)
		if p != null:
			assert_false(lvl.errands.on_errand(p), "%s stays at his post" % n)
	assert_false(lvl.keyholder != null and lvl.errands.on_errand(lvl.keyholder), "the head teller stays")
	if lvl.population.manager != null:
		assert_false(lvl.errands.on_errand(lvl.population.manager), "the branch manager stays")
	assert_true(lvl.banner_lines(id())[0].begins_with("Lunch is served!"))


func test_twice_240_apart() -> void:
	var l := lever("CanBell")
	assert_true(l.pull(id()))
	at(l, 90.0 + 239.0)
	assert_false(l.pull(id()), "not again yet")
	at(l, 90.0 + 240.0)
	assert_true(l.pull(id()))
	at(l, 1000.0)
	assert_false(l.pull(id()), "twice a heist")


func test_overlapping_errand() -> void:
	var tea := person("GuardTea")
	var route: Array[Vector3] = tea.waypoints.duplicate()
	lever("CanBell").pull(id())
	lvl.errands.send(["GuardTea"] as Array[String], lvl._m(Vector3(0, 0, -13)), 20.0, "chandelier")
	assert_eq(lvl.errands.errand_of(tea), "chandelier", "the later errand wins")
	assert_true(lvl.errands.on_errand(person("Barista")), "the rest still lunch")
	lvl.errands.end(tea)
	assert_eq(tea.waypoints, route, "his own round after, not lunch")


func test_not_in_alarm() -> void:
	heist.state = heist.State.ALARM
	assert_false(lever("CanBell").pull(id()))
	assert_false(lvl.errands.on_errand(person("GuardTea")))


func test_reset() -> void:
	var tea := person("GuardTea")
	var route: Array[Vector3] = tea.waypoints.duplicate()
	var barista := person("Barista") as Civilian
	var wander := barista.wander.duplicate()
	lever("CanBell").pull(id())
	heist.reset_state()
	assert_false(lvl.errands.on_errand(tea))
	assert_eq(tea.waypoints, route)
	assert_eq(barista.wander, wander)
	assert_eq(lever("CanBell").used, 0)


func test_staff_on_lunch_stay_awake() -> void:
	var barista := person("Barista") as Civilian
	barista.set_sleeping(true)
	assert_true(barista.sleeping, "far from the crew, she dozes")
	lever("CanBell").pull(id())
	assert_false(barista.sleeping, "the bell wakes her")
	barista.set_sleeping(true)
	assert_false(barista.sleeping, "and she stays awake for the walk (GBDistricts can't put her to sleep)")
	heist.reset_state()
	barista.set_sleeping(false)
