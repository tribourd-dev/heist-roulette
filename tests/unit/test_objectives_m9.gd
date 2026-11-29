extends GutTest
## The M9 objectives (#84): one test per new rule, judged from heist events.
## Rules: docs/superpowers/specs/2026-11-29-content-complete-design.md

const ESCAPED := 3
const FAILED := 4
const A := 101
const B := 202

var f: Dictionary


func before_each() -> void:
	f = ObjectiveTracker.new_facts()


func _rec(kind: String, data: Dictionary) -> void:
	ObjectiveTracker.record(f, kind, data)


func _ok(id: String, peer: int, outcome := {"state": ESCAPED, "escaped_ids": [A, B]}) -> bool:
	return ObjectiveTracker.evaluate(id, peer, f, outcome, [A, B])


func test_pool_is_about_thirty_and_all_judged() -> void:
	assert_between(Objectives.POOL.size(), 28, 40)
	for id in Objectives.POOL:
		assert_has(ObjectiveTracker.HANDLED, id)


func test_quiet_entry() -> void:
	_rec("door_broken", {"by": A})
	assert_false(_ok("quiet_entry", A), "breaking it isn't quiet")
	_rec("gate_cut", {"by": A})
	assert_true(_ok("quiet_entry", A))
	assert_false(_ok("quiet_entry", B))


func test_tool_master() -> void:
	_rec("door_picked", {"by": A})
	_rec("cameras_disabled", {"by": A})
	_rec("cameras_enabled", {"by": A})  # same tool again
	assert_false(_ok("tool_master", A))
	_rec("truck_opened", {"by": A, "truck": "truck:A", "empty": false, "tool": "spreader"})
	assert_true(_ok("tool_master", A))


func test_hostage_taker_and_negotiator() -> void:
	_rec("hostage_tied", {"by": A, "civilian": "Clerk1"})
	assert_false(_ok("hostage_taker", A))
	_rec("hostage_tied", {"by": A, "civilian": "Clerk2"})
	assert_true(_ok("hostage_taker", A))
	_rec("hostage_bonus", {"seconds": 10.0, "civilian": "Clerk2"})
	assert_true(_ok("negotiator", A))
	assert_false(_ok("negotiator", B))
	_rec("hostage_tied", {"by": B, "civilian": "Clerk3"})
	_rec("hostage_bonus", {"seconds": 0.0, "civilian": "Clerk3"})
	assert_false(_ok("negotiator", B), "past the cap it bought nothing")


func test_packer_and_big_score() -> void:
	for i in 3:
		_rec("bag_secured", {"by": A, "bag": "L%d" % i, "kind": "vault", "value": 7500, "max_value": 7500})
	assert_true(_ok("packer", A))
	assert_false(_ok("big_score", A), "$22,500 isn't enough")
	_rec("bag_secured", {"by": B, "bag": "L9", "kind": "vault", "value": 7500, "max_value": 7500})
	assert_true(_ok("big_score", B), "a crew goal: anyone dealt it wins it")


func test_safecracker_and_wrong_truck() -> void:
	_rec("truck_opened", {"by": A, "truck": "truck:B", "empty": true, "tool": "drill"})
	assert_false(_ok("safecracker", A))
	assert_true(_ok("wrong_truck", A))
	assert_true(_ok("loudmouth", A), "drilling a lock is loud")
	_rec("safe_drilled", {"by": B})
	assert_true(_ok("safecracker", B))


func test_card_shark() -> void:
	_rec("keycard_cloned", {"by": A, "civilian": "Dealer1"})
	assert_false(_ok("card_shark", A))
	_rec("keycard_door_opened", {"by": B, "door": "cage_door"})
	assert_false(_ok("card_shark", A), "a teammate used it")
	_rec("keycard_door_opened", {"by": A, "door": "count_door"})
	assert_true(_ok("card_shark", A))


func test_dispatcher() -> void:
	_rec("dispatch_read", {"by": B})
	assert_true(_ok("dispatcher", B))


func test_loudmouth_events() -> void:
	for kind in ["door_broken", "gate_forced", "case_smashed", "keycard_door_forced"]:
		f = ObjectiveTracker.new_facts()
		_rec(kind, {"by": A, "case": "case:0", "door": "x"})
		assert_true(_ok("loudmouth", A), kind)


func test_small_chaos() -> void:
	_rec("bag_thrown", {"by": A, "bag": "L0", "kind": "vault", "value": 1})
	_rec("smoke_used", {"by": A})
	_rec("hostage_untied", {"by": A, "civilian": "C"})
	_rec("tool_taken", {"by": A, "from": B, "tool": "drill"})
	_rec("emp_hit_camera", {"by": A, "camera": "CamHall"})
	for id in ["butterfingers", "smoke_show", "freed_hostage", "hands_full", "lights_out"]:
		assert_true(_ok(id, A), id)
		assert_false(_ok(id, B), id)


func test_getaway_driver_only_on_escape() -> void:
	_rec("van_left", {"by": A})
	assert_true(_ok("getaway_driver", A))
	assert_false(_ok("getaway_driver", A, {"state": FAILED, "escaped_ids": []}))


func test_crowd_pleaser() -> void:
	_rec("witnessed", {"civilian": "Gambler1", "on": A})
	assert_true(_ok("crowd_pleaser", A))
	_rec("civilian_reported", {"civilian": "Gambler1", "on": A})
	assert_false(_ok("crowd_pleaser", A), "reported after all")


func test_every_level_deals_a_full_crew() -> void:
	for id in Levels.ORDER:
		var lvl: Level = Levels.create(id)
		var ids: Array[String] = lvl.objective_ids()
		lvl.free()
		assert_gte(Objectives.ids_of_type(Objectives.Type.LOYAL, ids).size(), 4, id)
		assert_gte(Objectives.ids_of_type(Objectives.Type.CHAOS, ids).size(), 4, id)
