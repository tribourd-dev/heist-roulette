extends GutTest
## Weapon objectives and sabotage tasks (#198).

const T := preload("res://scripts/gameplay/objective_tracker.gd")


func _ok(id: String, peer: int, events: Array) -> bool:
	var f := T.new_facts()
	for e in events:
		T.record(f, e[0], e[1])
	return T.evaluate(id, peer, f, {"state": T.STATE_ESCAPED, "escaped_ids": [peer]}, [peer])


func _held_up(by: int, n: int) -> Array:
	var out := []
	for i in n:
		out.append(["held_up", {"by": by, "target": "civ:C%d" % i}])
	return out


func test_crowd_control_needs_three_hold_ups() -> void:
	assert_false(_ok("crowd_control", 2, _held_up(2, 2)))
	assert_true(_ok("crowd_control", 2, _held_up(2, 3)))
	assert_false(_ok("crowd_control", 3, _held_up(2, 3)), "someone else's")


func test_zapper_needs_a_chasing_guard() -> void:
	assert_false(_ok("zapper", 2, [["tased", {"by": 2, "target": "guard:G", "chasing": false}]]))
	assert_false(_ok("zapper", 2, [["tased", {"by": 2, "target": "civ:C", "chasing": true}]]))
	assert_true(_ok("zapper", 2, [["tased", {"by": 2, "target": "guard:G", "chasing": true}]]))


func test_trigger_happy() -> void:
	assert_false(_ok("trigger_happy", 2, []))
	assert_true(_ok("trigger_happy", 2, [["warning_shot", {"by": 2}]]))


func test_types_and_tasks() -> void:
	assert_eq(Objectives.get_def("crowd_control").type, Objectives.Type.LOYAL)
	assert_eq(Objectives.get_def("zapper").type, Objectives.Type.LOYAL)
	assert_eq(Objectives.get_def("trigger_happy").type, Objectives.Type.CHAOS)
	# #517: the informant's side tasks no longer include ones that only help the bank (a loud shot).
	assert_false("Fire a warning shot while the crew is sneaking." in SabotageTasks.for_level("casino"))
