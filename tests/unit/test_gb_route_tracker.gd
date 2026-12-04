extends GutTest
## The chosen route as the main objective (#467, vault-routes spec section 5,
## A7 and A8): every kind of step condition; out of order counts; passing a
## layer another way skips its steps; the HUD line shows exactly one step and
## hides at the van; following every step pays "Stuck to the plan".

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func _f(over := {}) -> Dictionary:
	var f := {"keys": [], "notes": [], "events": [], "open_gates": [], "crew_rooms": [], "passed": [], "secured": 0,
		"escaped": false, "levers": []}
	f.merge(over, true)
	return f


func _step(done: Dictionary, layer := 1) -> Dictionary:
	return {"id": "s", "short": "A step", "room": "HAL", "layer": layer, "done": done}


func test_done_key() -> void:
	assert_false(GBRouteTracker.step_done(_step({"kind": "key", "id": "badge"}), _f()))
	assert_true(GBRouteTracker.step_done(_step({"kind": "key", "id": "badge"}), _f({"keys": ["badge"]})))


func test_done_note() -> void:
	assert_true(GBRouteTracker.step_done(_step({"kind": "note", "id": "digit_1"}), _f({"notes": ["digit_1"]})))


func test_done_event() -> void:
	var s := _step({"kind": "event", "id": "mantrap_cycled", "data": {"from": "out"}})
	assert_false(GBRouteTracker.step_done(s, _f({"events": [{"kind": "mantrap_cycled", "data": {"from": "in"}}]})), "the data must match")
	assert_true(GBRouteTracker.step_done(s, _f({"events": [{"kind": "mantrap_cycled", "data": {"from": "out", "by": 2}}]})))


func test_done_gate() -> void:
	assert_true(GBRouteTracker.step_done(_step({"kind": "gate", "id": "day_gate"}), _f({"open_gates": ["day_gate"]})))


func test_done_zone() -> void:
	assert_true(GBRouteTracker.step_done(_step({"kind": "zone", "room": "CEL"}), _f({"crew_rooms": ["HAL", "CEL"]})))


func test_done_layer() -> void:
	assert_true(GBRouteTracker.step_done(_step({"kind": "layer", "layer": 4}), _f({"passed": [1, 2, 3, 4]})))


func test_done_lever() -> void:
	assert_true(GBRouteTracker.step_done(_step({"kind": "lever", "id": "pln_breaker"}), _f({"levers": ["pln_breaker"]})))


func test_done_loot() -> void:
	assert_false(GBRouteTracker.step_done(_step({"kind": "loot", "count": 2}), _f({"secured": 1})))
	assert_true(GBRouteTracker.step_done(_step({"kind": "loot", "count": 2}), _f({"secured": 2})))


func test_done_escaped() -> void:
	assert_true(GBRouteTracker.step_done(_step({"kind": "escaped"}), _f({"escaped": true})))


func test_out_of_order() -> void:
	var steps := [_step({"kind": "key", "id": "a"}), _step({"kind": "key", "id": "b"}), _step({"kind": "key", "id": "c"}),
		_step({"kind": "key", "id": "d"})]
	var out := GBRouteTracker.evaluate(steps, _f({"keys": ["d"]}), PackedInt32Array(), PackedInt32Array())
	assert_eq(out.done, PackedInt32Array([3]), "step 4 done first")
	assert_eq(out.current, 0, "the first undone step is still the one shown")
	out = GBRouteTracker.evaluate(steps, _f({"keys": ["a", "b", "c"]}), out.done, out.skipped)
	assert_eq(out.current, 4, "all done")


func test_layer_pass_skips() -> void:
	var steps := [_step({"kind": "zone", "room": "HAL"}, 0), _step({"kind": "key", "id": "badge"}, 4),
		_step({"kind": "layer", "layer": 4}, 4), _step({"kind": "gate", "id": "vault_door"}, 5)]
	steps[1]["prep"] = true
	var out := GBRouteTracker.evaluate(steps, _f({"crew_rooms": ["HAL"]}), PackedInt32Array(), PackedInt32Array())
	assert_eq(out.current, 1)
	# Past the man-trap by the cart hatch: the badge is skipped; the layer step is done (it was the condition).
	out = GBRouteTracker.evaluate(steps, _f({"passed": [1, 2, 3, 4]}), out.done, out.skipped)
	assert_eq(out.skipped, PackedInt32Array([1]))
	assert_eq(out.done, PackedInt32Array([0, 2]))
	assert_eq(out.current, 3, "on to the vault door")


func test_route_on_a_real_heist() -> void:
	var heist = _heist()
	var lvl: GrandBankLevel = heist.level
	var board: RouteBoard = heist.get_node("RouteBoard")
	var line := RouteLine.new()
	add_child(line)
	line.refresh()
	assert_false(line.visible, "at the van: no line, the board is there")
	board.lock(0)
	heist.start_heist()
	var t := lvl.route_tracker
	t.check()
	assert_eq(t.route_id, "smooth_talk")
	line.refresh()
	assert_true(line.visible)
	assert_eq(line.text, "Next: Walk in the front door as customers", "one step, nothing else")
	var me: Node3D = heist.players_root.get_child(0)
	me.global_position = lvl.to_global(lvl._m(Vector3(0, 0, -10)))  # the grand hall
	t.check()
	assert_eq(t.current, 1)
	assert_true(t.current_step().short.length() <= GBVaultRoutes.SHORT_MAX)
	line.refresh()
	assert_eq(line.text, "Next: " + t.current_step().short)
	assert_eq(GBRouteTracker.bonus_for(heist), 0, "nothing for half a plan")
	heist.reset_state()
	assert_eq(t.done.size(), 0, "Play again: from the top")
	line.free()
	await _free(heist)


func test_stuck_to_the_plan() -> void:
	var heist = _heist()
	var lvl: GrandBankLevel = heist.level
	heist.get_node("RouteBoard").lock(2)
	heist.start_heist()
	var t := lvl.route_tracker
	t.check()
	var n: int = t.route().steps.size()
	var all := PackedInt32Array()
	for i in n:
		all.append(i)
	t.done = all
	heist.state = heist.State.ESCAPED
	assert_true(t.followed_all())
	assert_eq(GBRouteTracker.bonus_for(heist), GBRouteTracker.ROUTE_BONUS)
	t.skipped = PackedInt32Array([1])
	t.done = all.slice(0, n - 1)
	assert_false(t.followed_all(), "one skipped: no bonus")
	var pay := Progression.payout(5, {"state": Progression.STATE_ESCAPED, "cash": 40000, "crew_ids": [5], "escaped_ids": [5], "route_bonus": 1000})
	assert_true(pay.lines.any(func(l: Array) -> bool: return I18n.show(l[0]) == "Stuck to the plan" and l[1] == 1000), "the results line")
	await _free(heist)


func _heist():
	var heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	var me := Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	me.global_position = Vector3(40, 0, 40)
	heist._swap_level("grand_bank")
	return heist


func _free(heist) -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)
