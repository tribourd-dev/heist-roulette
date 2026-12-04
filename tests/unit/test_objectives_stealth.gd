extends GutTest
## Objectives and sabotage tasks for takedowns, pay phones (#193).

const T := preload("res://scripts/gameplay/objective_tracker.gd")


func _facts(events: Array) -> Dictionary:
	var f := T.new_facts()
	for e in events:
		T.record(f, e[0], e[1])
	return f


func _ok(id: String, peer: int, events: Array) -> bool:
	return T.evaluate(id, peer, _facts(events), {"state": T.STATE_ESCAPED, "escaped_ids": [peer]}, [peer])


func test_the_new_objectives_exist() -> void:
	for id in ["silent_pro", "line_cutter"]:
		assert_eq(Objectives.get_def(id).type, Objectives.Type.LOYAL, id)
	for id in ["brawler"]:
		assert_eq(Objectives.get_def(id).type, Objectives.Type.CHAOS, id)


func test_silent_pro_needs_two_silent_takedowns() -> void:
	var one := [["takedown", {"by": 2, "target": "guard:A", "silent": true}]]
	assert_false(_ok("silent_pro", 2, one))
	var loud := one + [["takedown", {"by": 2, "target": "civ:B", "silent": false}]]
	assert_false(_ok("silent_pro", 2, loud), "the loud one doesn't count")
	var two := one + [["takedown", {"by": 2, "target": "civ:B", "silent": true}]]
	assert_true(_ok("silent_pro", 2, two))
	assert_false(_ok("silent_pro", 3, two), "someone else's")


func test_brawler_needs_a_loud_takedown() -> void:
	assert_false(_ok("brawler", 2, [["takedown", {"by": 2, "target": "guard:A", "silent": true}]]))
	assert_true(_ok("brawler", 2, [["takedown", {"by": 2, "target": "guard:A", "silent": false}]]))


func test_line_cutter_only_before_a_call() -> void:
	assert_true(_ok("line_cutter", 2, [["phone_cut", {"by": 2, "loud": false}]]))
	assert_false(_ok("line_cutter", 2, [["police_called", {"civilian": "C", "on": 0}], ["phone_cut", {"by": 2, "loud": true}]]),
		"too late")


func test_every_target_offers_them_training_doesnt() -> void:
	for id in ["bank", "jewelry", "casino", "depot", "chemical", "museum", "mansion", "marina"]:
		var lvl := Levels.create(id)
		assert_true("brawler" in lvl.objective_ids() and "line_cutter" in lvl.objective_ids(), id)
		lvl.free()
	var tasks := SabotageTasks.for_level("bank")
	var phone_line := "Keep a pay phone working: you'll need it. Repair a cut line when nobody's looking."
	assert_true(phone_line in tasks, "the informant needs a phone (#517)")
	assert_false(phone_line in SabotageTasks.for_level("training"))
	assert_eq(SabotageTasks.for_level("nowhere").size(), 0)


func test_line_cutter_lost_when_the_line_is_repaired_and_used() -> void:
	assert_false(_ok("line_cutter", 2, [["phone_cut", {"by": 2, "loud": false}], ["phone_repaired", {"by": 3, "how": "spliced"}],
		["police_called", {"civilian": "C", "on": 0}]]), "the repaired line carried the call (#512)")
	assert_true(_ok("line_cutter", 2, [["phone_cut", {"by": 2, "loud": false}], ["phone_repaired", {"by": 3, "how": "spliced"}],
		["phone_cut", {"by": 3, "loud": true}], ["police_called", {"civilian": "C", "on": 0}]]), "cut again before the call")
	assert_true(_ok("line_cutter", 2, [["phone_cut", {"by": 2, "loud": false}], ["phone_repaired", {"by": 3, "how": "spliced"}]]),
		"repaired but nobody called")
