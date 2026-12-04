extends "res://tests/unit/gb_room_case.gd"
## The helipad's news chopper (#502, vault routes plan "routes and tools",
## Task 7): the flare (3 s) calls it; it comes 60 s later, hovers 45 s and
## leaves; its winch takes up to 4 bags (2 s each), each secured with a +10%
## bonus; bags only; no flare in the alarm's last 60 s; Play again resets it.


func _flare():
	return lvl.obstacles["hel_flare"]


func _winch():
	return lvl.obstacles["hel_winch"]


func _run(seconds: float) -> void:
	var f = _flare()
	var t := 0.0
	while t < seconds:
		f._physics_process(0.25)
		t += 0.25


func _bags(n: int) -> Array:
	var out: Array = []
	for b in lvl.bags:
		if out.size() >= n:
			break
		if is_instance_valid(b) and not b.secured and not b.locked and int(b.value) > 0 and not b.get("bonus") and not b.has_meta("bonus"):
			out.append(b)
	return out


func test_flare_calls_chopper() -> void:
	var f = _flare()
	assert_eq(float(f.get_interaction("hel_flare", id()).get("time", 0)), 3.0, "a 3 s hold")
	f._use(id())
	assert_eq(f.stage, GBHelChopper.Stage.COMING)
	_run(59.0)
	assert_eq(f.stage, GBHelChopper.Stage.COMING, "not yet at 59 s")
	_run(1.5)
	assert_eq(f.stage, GBHelChopper.Stage.HOVERING, "here after 60 s")
	_run(44.0)
	assert_eq(f.stage, GBHelChopper.Stage.HOVERING, "hovers 45 s")
	_run(1.5)
	assert_eq(f.stage, GBHelChopper.Stage.GONE, "then leaves")
	assert_false(f.call_chopper(id()), "once a heist")


func test_winch() -> void:
	var f = _flare()
	f.call_chopper(id())
	_run(61.0)
	var bags := _bags(5)
	assert_eq(bags.size(), 5)
	var cash0: int = heist.cash
	var expect := 0
	for i in 4:
		var b = bags[i]
		b.carried_by = id()
		assert_eq(float(_winch().get_interaction("hel_winch", id()).get("time", 0)), 2.0, "2 s a bag")
		_winch()._use(id())
		assert_true(b.secured, "bag %d secured" % i)
		expect += int(b.value) + roundi(float(b.value) * 0.1)
	assert_eq(heist.cash - cash0, expect, "each with a +10% bonus")
	bags[4].carried_by = id()
	_winch()._use(id())
	assert_false(bags[4].secured, "at most 4")
	assert_eq(bags[4].carried_by, id(), "the fifth stays in hand")
	bags[4].carried_by = 0


func test_bags_only() -> void:
	var f = _flare()
	f.call_chopper(id())
	_run(61.0)
	var offer: Dictionary = _winch().get_interaction("hel_winch", id())
	assert_true(offer.get("info_only", false), "empty-handed: nothing to board, nothing to hook")
	assert_false(f.winch_bag(null, id()))


func test_not_late_in_alarm() -> void:
	heist.raise_alarm("test")
	heist.time_left = 59.0
	assert_true(_flare().get_interaction("hel_flare", id()).get("info_only", false), "too late: info only")
	assert_false(_flare().call_chopper(id()))
	heist.time_left = 120.0
	assert_true(_flare().call_chopper(id()), "with time left it comes, alarm or not")


func test_missed_item_reachable() -> void:
	# Winched loot ends up on the van with the rest; a bag refused (no chopper)
	# stays in its carrier's hand.
	var b = _bags(1)[0]
	b.carried_by = id()
	_winch()._use(id())
	assert_eq(b.carried_by, id(), "no chopper: still in hand")
	assert_false(b.secured)
	b.carried_by = 0
	_flare().call_chopper(id())
	_run(61.0)
	b.carried_by = id()
	_winch()._use(id())
	assert_true(b.secured)
	assert_true(b.global_position.y > 2.0 and b.global_position.z > 7.0, "on the van's roof like any secured bag: %s" % b.global_position)


func test_reset() -> void:
	var f = _flare()
	f.call_chopper(id())
	_run(61.0)
	heist.reset_state()
	assert_eq(f.stage, GBHelChopper.Stage.IDLE)
	assert_eq(f.taken, 0)
	assert_true(f.call_chopper(id()), "it can come again")
