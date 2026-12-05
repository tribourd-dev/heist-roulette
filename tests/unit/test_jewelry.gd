extends GutTest
## The Jewelry Store (#56): the chained gate, the display cases, light jewelry
## bags, the safe and the manager. Rules: docs/superpowers/specs/2026-11-28-levels-hostages-design.md

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var me: Node3D


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	var players := Node3D.new()
	add_child_autofree(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	heist._swap_level("jewelry")  # set_level() also respawns players; these are stand-ins
	heist.reset_state()
	heist.start_heist()


func _id() -> int:
	return me.name.to_int()


func _hold(tool_id: String) -> void:
	for t in heist.get_tools():
		t.carried_by = _id() if t.tool_id == tool_id else (0 if t.carried_by == _id() else t.carried_by)


func _obstacle(id: String) -> Node3D:
	return heist.level.obstacles[id]


func _stand_at(id: String) -> void:
	var o := _obstacle(id)
	me.global_position = Vector3(o.global_position.x, 0.1, o.global_position.z + 1.2)


func _bag(n: String):
	for b in heist.level.bags:
		if b.name == n:
			return b
	return null


func _investigating() -> Array:
	var out := []
	for g in heist._guards:
		if g.is_investigating():
			out.append(g.name)
	return out


# --- The level --------------------------------------------------------------------

func test_jewelry_is_registered_after_the_bank() -> void:
	assert_eq(Levels.ORDER.slice(0, 4), ["grand_bank", "high_street", "bank", "jewelry"] as Array[String])
	assert_eq(heist.level_id, "jewelry")
	assert_eq(heist.level.display_name(), "Lumière Jewellers")


func test_jewelry_brief_and_tasks() -> void:
	assert_eq(heist.brief().slice(2, 2 + JewelryLevel.BRIEF.size()), JewelryLevel.BRIEF, "after the job's line (#227) and the score line")
	assert_eq(heist.brief().slice(2 + JewelryLevel.BRIEF.size()), heist.level.ways_in(), "then the ways in (#259)")
	for line in JewelryLevel.BRIEF:
		for id in Tools.DEFS:
			assert_false(Tools.name_of(id).to_lower() in line.to_lower(), "'%s' names a tool" % line)
	assert_gt(SabotageTasks.for_level("jewelry").size(), 4)


func test_cases_safe_and_bags() -> void:
	var cases := 0
	for id in heist.level.obstacles:
		if id.begins_with("case:"):
			cases += 1
	assert_eq(cases, 6)
	assert_true(heist.level.obstacles.has("gate"))
	assert_true(heist.level.obstacles.has("safe"))
	assert_true(heist.level.obstacles.has("panel"), "the generic laptop panel")
	assert_true(heist.level.obstacles.has("office_door"), "the generic locked door")
	assert_eq(heist.level.bags.filter(func(b): return b.name != "JobItem").size(), 13,
		"6 case bags + 2 in the safe + 2 in the workshop + 3 in the strongroom (plus the job's item, #227)")


# --- The gate ---------------------------------------------------------------------

func test_gate_cutters_quiet() -> void:
	_stand_at("gate")
	_hold("bolt_cutters")
	var info: Dictionary = heist.get_interaction("gate", _id())
	assert_true(info.is_empty(), "the rules don't handle the gate")
	var gate := _obstacle("gate")
	info = gate.get_interaction("gate", _id())
	assert_eq(info.prompt, "Cut the chain")
	assert_eq(info.time, ChainedGate.CUT_TIME)
	watch_signals(heist)
	gate.request_interact("gate")
	assert_true(gate.open)
	assert_eq(_investigating(), [])
	assert_signal_emitted_with_parameters(heist, "heist_event", ["gate_cut", {"by": _id(), "gate": "gate"}])


func test_gate_force_makes_noise() -> void:
	_stand_at("gate")
	var gate := _obstacle("gate")
	var info: Dictionary = gate.get_interaction("gate", _id())
	assert_eq(info.prompt, "Force the gate (loud)")
	assert_eq(info.time, ChainedGate.FORCE_TIME)
	assert_eq(info.hint, "Bolt cutters open it quietly")
	# Bring the guard within earshot.
	heist._guards[0].global_position = gate.global_position + Vector3(0, 0, -6)
	watch_signals(heist)
	gate.request_interact("gate")
	assert_true(gate.open)
	assert_eq(_investigating().size(), 1)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["gate_forced", {"by": _id(), "gate": "gate"}])
	assert_false(heist.is_alarm(), "noise, not the alarm")


func test_gate_out_of_range_does_nothing() -> void:
	me.global_position = Vector3(20, 0.1, 20)
	var gate := _obstacle("gate")
	gate.request_interact("gate")
	assert_false(gate.open)


func test_gate_resets_on_play_again() -> void:
	_stand_at("gate")
	var gate := _obstacle("gate")
	gate.request_interact("gate")
	assert_true(gate.open)
	heist.reset_state()
	assert_false(gate.open)


# --- Display cases ----------------------------------------------------------------

func test_case_bag_locked_until_opened() -> void:
	var bag = _bag("Jewel0")
	assert_false(bag.is_pickable(), "behind the glass")
	assert_true(heist.get_interaction("item:Jewel0", _id()).is_empty())


func test_case_cutter_quiet() -> void:
	_stand_at("case:0")
	_hold("glass_cutter")
	var case := _obstacle("case:0")
	var info: Dictionary = case.get_interaction("case:0", _id())
	assert_eq(info.prompt, "Cut the glass")
	assert_eq(info.time, DisplayCase.CUT_TIME)
	watch_signals(heist)
	case.request_interact("case:0")
	assert_true(case.open)
	assert_true(_bag("Jewel0").is_pickable())
	assert_false(heist.is_alarm())
	assert_signal_emitted_with_parameters(heist, "heist_event", ["case_cut", {"by": _id(), "case": "case:0"}])


func test_case_smash_trips_alarm() -> void:
	_stand_at("case:1")
	var case := _obstacle("case:1")
	var info: Dictionary = case.get_interaction("case:1", _id())
	assert_eq(info.prompt, "Smash the case (alarm!)")
	assert_eq(info.time, DisplayCase.SMASH_TIME)
	assert_eq(info.hint, "A glass cutter opens it quietly")
	watch_signals(heist)
	case.request_interact("case:1")
	assert_true(case.open)
	assert_true(heist.is_alarm())
	assert_signal_emitted_with_parameters(heist, "heist_event", ["case_smashed", {"by": _id(), "case": "case:1"}], 0)


func test_open_case_offers_nothing_and_resets() -> void:
	_stand_at("case:2")
	var case := _obstacle("case:2")
	case.request_interact("case:2")
	assert_true(case.get_interaction("case:2", _id()).is_empty())
	heist.reset_state()
	assert_false(case.open)
	assert_false(_bag("Jewel2").is_pickable(), "locked again")


func test_light_bags_dont_slow() -> void:
	assert_true(_bag("Jewel0").light)
	assert_false(_bag("Safe0").light, "safe cash is heavy")
	assert_false(heist.carrying_heavy(_id()))
	_bag("Jewel0").carried_by = _id()
	assert_false(heist.carrying_heavy(_id()), "jewelry is light")
	_bag("Jewel0").carried_by = 0
	_bag("Safe0").carried_by = _id()
	assert_true(heist.carrying_heavy(_id()))


# --- The safe and the manager -------------------------------------------------------

func test_safe_is_cracked_by_ear_not_drilled() -> void:
	_stand_at("safe")
	var safe := _obstacle("safe")
	var info: Dictionary = safe.get_interaction("safe", _id())
	assert_eq(info.prompt, "Put your ear to the dial")
	assert_eq(info.hold_action, "listen:safe", "no tool needed")
	_hold("drill")
	assert_eq(safe.get_interaction("safe", _id()).hint, "Too thick to drill. Listen to it.")
	safe.request_interact("safe")
	assert_false(safe.open, "the drill opens nothing")
	watch_signals(heist)
	var ear: SafeEar = heist.get_safe_ear()
	safe.request_action_start("listen:safe", 0)
	for i in SafeEar.TUMBLERS:
		for f in int((SafeEar.TURN_TIME + 0.1) * 60):
			ear.host_step(1.0 / 60.0)
		safe.request_knot(true)
	assert_true(safe.open)
	assert_true(_bag("Safe0").is_pickable())
	assert_signal_emitted_with_parameters(heist, "heist_event", ["safe_cracked", {"by": _id()}])


func test_manager_opens_safe_in_15s() -> void:
	var manager = heist.get_teller()
	assert_not_null(manager, "the manager is this level's keyholder")
	assert_eq(manager.interact_id, "manager")
	assert_eq(manager.open_time, 15.0)
	var safe := _obstacle("safe")
	# Escort and manager both by the safe.
	me.global_position = safe.global_position + Vector3(0, 0, 1.2)
	me.global_position.y = 0.1
	manager.global_position = safe.global_position + Vector3(0.8, 0, 1.6)
	manager.global_position.y = 0.0
	manager.escorted_by = _id()
	watch_signals(heist)
	for i in 14 * 10:
		manager._step_escort(0.1)
	assert_false(safe.open, "not yet at 14 s")
	for i in 12:
		manager._step_escort(0.1)
	assert_true(safe.open)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["safe_opened_by_keyholder", {"by": _id()}])


func test_grabbing_the_manager_trips_the_alarm() -> void:
	var manager = heist.get_teller()
	me.global_position = manager.global_position + Vector3(0, 0, 1.0)
	manager._start(_id(), "grab")
	manager._step_grab(1.0)
	assert_eq(manager.escorted_by, _id())
	assert_true(heist.is_alarm())
	assert_eq(heist.alarm_reason, "The manager hit the panic button!")


# --- Objectives -------------------------------------------------------------------

func test_objectives_fit_the_level() -> void:
	var ids: Array[String] = heist.level.objective_ids()
	assert_true("case_smasher" in ids)
	assert_true("jewel_runner" in ids)
	assert_false("vault_cracker" in ids, "no vault here")
	assert_false("drawer_thief" in ids, "no cash drawers here")
	for id in ids:
		assert_false(Objectives.get_def(id).is_empty(), id)
