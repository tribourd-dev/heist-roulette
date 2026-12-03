extends GutTest
## The on-foot plans for every way into the bank (#385): which tools a solo
## player carries in, one at a time (one carry slot), where they stand to open
## each gate, and how they haul the loot home.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func _build(layout_seed: int) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("bank")
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h.level


func _free(lvl: Level) -> void:
	lvl.heist.get_parent().remove_child(lvl.heist)
	lvl.heist.free()


func _way(lvl: Level, id: String) -> Dictionary:
	for w in lvl.approaches():
		if w.id == id:
			return w
	return {}


func _plan(lvl: Level, id: String) -> Array:
	var w := _way(lvl, id)
	return WayInRuns.plan(w, WayInRuns.gate_floor_points(lvl, w))


func _kinds(plan: Array) -> Array:
	return plan.map(func(s: Dictionary) -> String:
		return s.do + (":" + str(s.gate) if s.do == "gate" else (":" + str(s.tool) if s.do == "tool" else "")))


func test_the_stand_point_is_just_before_the_leg_through_the_gate() -> void:
	var path := [Vector3(0, 0, 0), Vector3(0, 0, -5), [Vector3(0, 0, -6), "crouch"], Vector3(0, 0, -12)]
	assert_eq(WayInRuns.stand_index(path, Vector3(0, 0, -9)), 2, "the gate is on the leg 2 -> 3")
	assert_eq(WayInRuns.stand_index(path, Vector3(0.2, 0, -2)), 0, "on the first leg: stand at the start")
	var stairs := [Vector3(0, 0, 0), Vector3(0, 0, -5), Vector3(5, 3.7, -5), Vector3(5, 3.7, -10)]
	assert_eq(WayInRuns.stand_index(stairs, Vector3(5, 3.7, -8)), 2, "a gate upstairs is on the upstairs leg")
	assert_eq(WayInRuns.stand_index(stairs, Vector3(0, 0, -3)), 0, "one downstairs is on the downstairs leg")


func test_every_way_in_has_a_plan_that_opens_its_gates_and_leaves() -> void:
	for layout_seed in [0, 1, 2]:
		var lvl := _build(layout_seed)
		for w in lvl.approaches():
			var plan: Array = _plan(lvl, w.id)
			var gates: Array = plan.filter(func(s: Dictionary) -> bool: return s.do == "gate").map(func(s: Dictionary) -> String: return s.gate)
			assert_eq(gates, w.gates, "%s@%d opens its gates in order" % [w.id, layout_seed])
			var first_act: int = plan.map(func(s: Dictionary) -> String: return s.do).find_custom(func(d: String) -> bool: return d in ["tool", "gate", "haul"])
			assert_eq(plan[first_act - 1].do, "mask", "%s: masks just before its first act" % w.id)
			assert_eq(plan.filter(func(s: Dictionary) -> bool: return s.do == "mask").size(), 1, "%s: masks once" % w.id)
			assert_eq(plan[-2].do, "haul", "%s: hauls the loot" % w.id)
			assert_eq(plan[-1].do, "leave", "%s: leaves in the van" % w.id)
		_free(lvl)


func test_one_tool_at_a_time_fetched_from_the_van() -> void:
	# A tool is taken only at the street (path point 0) with empty hands, and
	# dropped once its gate is open.
	var lvl := _build(0)
	for w in lvl.approaches():
		var at := 0
		var carrying := ""
		for s: Dictionary in _plan(lvl, w.id):
			match s.do:
				"tool":
					assert_eq(at, 0, "%s: %s taken at the van" % [w.id, s.tool])
					assert_eq(carrying, "", "%s: hands empty before taking %s" % [w.id, s.tool])
					carrying = s.tool
				"drop":
					carrying = ""
				"walk":
					assert_eq(s.from, at, "%s: walks on from where it stands" % w.id)
					at = s.to
				"gate":
					assert_eq(s.stand, at, "%s: opens %s from its stand point" % [w.id, s.gate])
					if s.tool != "":
						assert_eq(carrying, s.tool if s.tool != "teller" else "", "%s: carries what %s needs" % [w.id, s.gate])
					at = s.get("to", at)  # the teller walks us on to the vault
				"clone":
					assert_eq(at, 0, "%s: off to the cafe from the street" % w.id)
					assert_eq(carrying, "keycard_cloner", "%s: clones with the cloner" % w.id)
				"haul":
					assert_eq(s.from, at, "%s: hauls from where it stands" % w.id)
					assert_eq(carrying, "", "%s: hands free for the loot" % w.id)
	_free(lvl)


func test_the_roof_takes_two_trips_and_comes_home_through_the_bank() -> void:
	var lvl := _build(0)
	var k := _kinds(_plan(lvl, "roof"))
	assert_eq(k, ["mask", "tool:glass_cutter", "walk", "gate:skylight", "drop", "walk", "tool:drill", "walk", "gate:vault", "drop", "haul", "leave"])
	var haul: Dictionary = _plan(lvl, "roof")[-2]
	assert_eq(haul.home, "inside", "no climbing back up through the skylight: home through the hall")
	_free(lvl)


func test_the_vent_needs_no_tools_and_the_inside_job_uses_the_teller() -> void:
	var lvl := _build(0)
	assert_eq(_kinds(_plan(lvl, "vent")), ["walk", "mask", "gate:vent_hall", "walk", "gate:vent_office", "haul", "leave"],
		"a customer to the janitor's closet, then the mask")
	var inside := _plan(lvl, "inside")
	assert_eq(_kinds(inside), ["walk", "mask", "gate:vault", "haul", "leave"])
	assert_eq(inside[2].tool, "teller", "the teller opens the vault")
	assert_eq(_plan(lvl, "utility").filter(func(s: Dictionary) -> bool: return s.do == "tool").map(func(s: Dictionary) -> String: return s.tool),
		["bolt_cutters", "thermal_charge"], "the utility way: cutters for the gate, then the charge")
	_free(lvl)


func test_goals_by_kind() -> void:
	var lvl := _build(0)
	for w in lvl.approaches():
		var goal: String = _plan(lvl, w.id)[-2].goal
		var want := "score" if w.kind == "loud" or w.id == "inside" else "quiet"
		assert_eq(goal, want, "%s (%s) aims for %s" % [w.id, w.kind, want])
	_free(lvl)


func test_the_dock_carries_the_drill_in_and_forces_the_door_with_it() -> void:
	# One trip (#385 review): no round trip to the van after a loud forced door.
	var lvl := _build(0)
	assert_eq(_kinds(_plan(lvl, "dock")), ["mask", "tool:drill", "walk", "gate:dock_door", "walk", "gate:vault", "drop", "haul", "leave"])
	assert_eq(_kinds(_plan(lvl, "utility")), ["mask", "tool:bolt_cutters", "walk", "gate:utility_gate", "drop", "walk", "tool:thermal_charge",
		"walk", "gate:vault_floor", "drop", "haul", "leave"])
	_free(lvl)


func test_the_mezzanine_clones_a_keycard_when_the_staff_door_is_there() -> void:
	for layout_seed in [0, 1, 2, 3, 4]:
		var lvl := _build(layout_seed)
		var k := _kinds(_plan(lvl, "mezzanine"))
		if lvl.obstacles.has("exec_door"):
			assert_eq(k, ["mask", "tool:keycard_cloner", "clone", "walk", "gate:exec_door", "drop", "walk", "tool:drill", "walk", "gate:vault", "drop", "haul", "leave"],
				"seed %d: the barista's card for the staff door, then the drill" % layout_seed)
		else:
			assert_eq(k, ["mask", "tool:drill", "walk", "gate:vault", "drop", "haul", "leave"], "seed %d: no staff door" % layout_seed)
		_free(lvl)


func test_every_way_in_has_a_crew_tactics_run() -> void:
	# #393: the naive run, the calm run and the crew-tactics run for each way in.
	var lvl := _build(0)
	for w in lvl.approaches():
		for suffix in ["", "_calm", "_crew"]:
			assert_true(Scenarios.has("way_in_%s%s" % [w.id, suffix]), "way_in_%s%s is a scenario" % [w.id, suffix])
	_free(lvl)


func test_the_crew_swipes_a_cloned_card_at_the_dock_door() -> void:
	# #393: a careful crew clones the barista's card for the dock door (quiet)
	# instead of forcing it (loud, the guards come to look).
	var lvl := _build(0)
	var w := _way(lvl, "dock")
	var k := _kinds(WayInRuns.plan(w, WayInRuns.gate_floor_points(lvl, w), true))
	assert_eq(k, ["mask", "tool:keycard_cloner", "clone", "walk", "gate:dock_door", "drop", "walk", "tool:drill", "walk", "gate:vault", "drop", "haul", "leave"])
	assert_eq(_kinds(_plan(lvl, "dock"))[1], "tool:drill", "the naive plan still forces it with the drill in hand")
	_free(lvl)


func test_a_leg_is_checked_every_two_metres() -> void:
	var pts := CrewTactics.leg_points(Vector3.ZERO, Vector3(0, 0, -7))
	assert_eq(pts.size(), 4, "7 m: four points, about 1.75 m apart")
	assert_eq(pts[-1], Vector3(0, 0, -7), "ends where we stop")
	assert_eq(CrewTactics.leg_points(Vector3.ZERO, Vector3.ZERO).size(), 1, "a leg of nothing: the point itself")


func test_crew_plans_differ_only_at_keycard_doors() -> void:
	# #393 review: the naive plans are untouched; crew tactics change the plan
	# only where CREW_GATE_TOOLS swaps a tool (the dock door).
	for layout_seed in [0, 1, 2, 3, 4]:
		var lvl := _build(layout_seed)
		for w in lvl.approaches():
			var gp := WayInRuns.gate_floor_points(lvl, w)
			var naive := WayInRuns.plan(w, gp)
			var crew := WayInRuns.plan(w, gp, true)
			var swapped: bool = w.gates.any(func(g: String) -> bool: return WayInRuns.CREW_GATE_TOOLS.has(g))
			assert_eq(naive == crew, not swapped, "%s@%d: the crew plan differs only at a keycard door" % [w.id, layout_seed])
		_free(lvl)


func test_back_to_and_catchable_read_his_facing() -> void:
	var g := Node3D.new()
	add_child_autofree(g)
	g.global_position = Vector3.ZERO  # facing -z (north)
	assert_true(CrewTactics.back_to(g, Vector3(0, 0, 4)), "behind him (south): his back is to us")
	assert_false(CrewTactics.back_to(g, Vector3(0, 0, -4)), "in front of him: not")
	assert_false(CrewTactics.back_to(g, Vector3(4, 0, 0)), "at his side (90 degrees): not his back")
	assert_true(CrewTactics.catchable(g, Vector3(0, 0, 5)), "a standing man (no route) with his back to us: catchable")
	assert_false(CrewTactics.catchable(g, Vector3(0, 0, -5)), "facing us: never")
