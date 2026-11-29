extends GutTest
## Unit tests for ObjectiveTracker: synthetic heist events in, per-objective
## success out. Covers every crew objective in Objectives.POOL.

const ESCAPED := 3  # heist.gd State.ESCAPED
const FAILED := 4   # heist.gd State.FAILED
const A := 101
const B := 202

var facts: Dictionary


func before_each() -> void:
	facts = ObjectiveTracker.new_facts()


func _rec(kind: String, data: Dictionary) -> void:
	ObjectiveTracker.record(facts, kind, data)


func _ok(objective: String, peer: int, outcome := {"state": ESCAPED, "escaped_ids": [A, B]}, players := [A, B]) -> bool:
	return ObjectiveTracker.evaluate(objective, peer, facts, outcome, players)


func test_every_pool_objective_is_handled() -> void:
	for id in Objectives.POOL:
		assert_true(ObjectiveTracker.HANDLED.has(id), "no rule for objective '%s'" % id)


func test_vault_cracker() -> void:
	_rec("vault_cracked", {"by": A})
	assert_true(_ok("vault_cracker", A))
	assert_false(_ok("vault_cracker", B))


func test_bag_runner_needs_two_secured_bags() -> void:
	_rec("bag_secured", {"by": A, "bag": "Loot0", "kind": "vault", "value": 2500, "max_value": 7500})
	assert_false(_ok("bag_runner", A), "one bag isn't enough")
	_rec("bag_secured", {"by": A, "bag": "Loot1", "kind": "vault", "value": 5000, "max_value": 7500})
	assert_true(_ok("bag_runner", A))
	assert_false(_ok("bag_runner", B))


func test_ghost_needs_escape_without_any_alarm() -> void:
	assert_true(_ok("ghost", A))
	assert_false(_ok("ghost", A, {"state": ESCAPED, "escaped_ids": [B]}), "didn't escape")
	_rec("alarm_raised", {"by": B})
	assert_false(_ok("ghost", A), "the alarm went off")


func test_panel_pro() -> void:
	_rec("cameras_disabled", {"by": B})
	assert_true(_ok("panel_pro", B))
	assert_false(_ok("panel_pro", A))


func test_no_one_left_needs_every_player_escaped() -> void:
	assert_true(_ok("no_one_left", A))
	assert_false(_ok("no_one_left", A, {"state": ESCAPED, "escaped_ids": [A]}), "B was left behind")
	assert_false(_ok("no_one_left", A, {"state": FAILED, "escaped_ids": []}), "heist failed")


func test_alarm_raiser_is_whoever_tripped_it_first() -> void:
	_rec("alarm_raised", {"by": A})
	_rec("alarm_raised", {"by": B})  # can't happen twice in a heist, but only the first counts
	assert_true(_ok("alarm_raiser", A))
	assert_false(_ok("alarm_raiser", B))


func test_alarm_raiser_fails_when_nobody_is_named() -> void:
	_rec("alarm_raised", {"by": 0})
	assert_false(_ok("alarm_raiser", A))


func test_heavy_lifter_needs_the_most_valuable_bag() -> void:
	_rec("bag_secured", {"by": A, "bag": "Loot1", "kind": "vault", "value": 5000, "max_value": 7500})
	assert_false(_ok("heavy_lifter", A))
	_rec("bag_secured", {"by": A, "bag": "Loot2", "kind": "vault", "value": 7500, "max_value": 7500})
	assert_true(_ok("heavy_lifter", A))
	assert_false(_ok("heavy_lifter", B))


func test_drawer_thief_needs_both_distinct_drawers() -> void:
	_rec("bag_grabbed", {"by": A, "bag": "Loot6", "kind": "drawer", "value": 1000})
	_rec("bag_grabbed", {"by": A, "bag": "Loot6", "kind": "drawer", "value": 1000})  # same one again
	assert_false(_ok("drawer_thief", A))
	_rec("bag_grabbed", {"by": A, "bag": "Loot2", "kind": "vault", "value": 7500})
	assert_false(_ok("drawer_thief", A), "vault bags don't count")
	_rec("bag_grabbed", {"by": A, "bag": "Loot7", "kind": "drawer", "value": 1000})
	assert_true(_ok("drawer_thief", A))


func test_jailbreak_needs_caught_then_freed() -> void:
	_rec("freed", {"id": A, "by": B})  # nonsense order: freed before caught
	assert_false(_ok("jailbreak", A))
	_rec("caught", {"id": A})
	assert_false(_ok("jailbreak", A), "caught but never freed")
	_rec("freed", {"id": A, "by": B})
	assert_true(_ok("jailbreak", A))
	assert_false(_ok("jailbreak", B))


func test_unknown_objective_is_false() -> void:
	assert_false(_ok("no_such_objective", A))


## The real bank reports to the tracker: alarm attribution and catches.
func test_tracker_hears_the_real_level() -> void:
	var heist = load("res://scripts/gameplay/heist.gd").new()
	add_child_autofree(heist)
	var tracker := ObjectiveTracker.new()
	add_child_autofree(tracker)
	assert_eq(tracker._level, heist)
	heist.start_heist()
	heist.raise_alarm("A guard spotted the crew!", A)
	heist.cuff(B)
	var r: Dictionary = tracker.results({"state": FAILED, "escaped_ids": []},
		{A: "alarm_raiser", B: "ghost"}, [A, B])
	assert_eq(r, {A: true, B: false})
	assert_false(str(A) in heist.alarm_reason, "the alarm message never names anyone")


func test_new_heist_clears_old_facts() -> void:
	var heist = load("res://scripts/gameplay/heist.gd").new()
	add_child_autofree(heist)
	var tracker := ObjectiveTracker.new()
	add_child_autofree(tracker)
	heist.start_heist()
	heist.raise_alarm("x", A)
	heist._end(FAILED, "busted")
	heist.restart_heist()
	heist.start_heist()
	var r: Dictionary = tracker.results({"state": ESCAPED, "escaped_ids": [A]}, {A: "alarm_raiser"}, [A])
	assert_eq(r, {A: false}, "last heist's alarm doesn't count")


func test_results_cover_every_assigned_peer() -> void:
	var tracker := ObjectiveTracker.new()
	add_child_autofree(tracker)
	tracker.on_heist_event("vault_cracked", {"by": A})
	var r: Dictionary = tracker.results({"state": ESCAPED, "escaped_ids": [A, B]},
		{A: "vault_cracker", B: "panel_pro"}, [A, B])
	assert_eq(r, {A: true, B: false})


func test_jewel_runner_needs_three_jewelry_bags() -> void:
	for i in 2:
		_rec("bag_secured", {"by": A, "bag": "Jewel%d" % i, "kind": "jewelry", "value": 2000, "max_value": 4000})
	_rec("bag_secured", {"by": A, "bag": "Safe0", "kind": "safe", "value": 4000, "max_value": 4000})
	assert_false(_ok("jewel_runner", A), "safe cash isn't jewelry")
	_rec("bag_secured", {"by": A, "bag": "Jewel2", "kind": "jewelry", "value": 3000, "max_value": 4000})
	assert_true(_ok("jewel_runner", A))
	assert_false(_ok("jewel_runner", B))


func test_case_smasher() -> void:
	_rec("case_cut", {"by": B, "case": "case:0"})
	assert_false(_ok("case_smasher", B), "cutting it quietly doesn't count")
	_rec("case_smashed", {"by": A, "case": "case:1"})
	assert_true(_ok("case_smasher", A))
