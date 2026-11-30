extends GutTest
## Tools on the van rack (#42): six physical tools sharing the one hand slot with
## loot. Uses the real bank with stand-in players.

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
	heist.reset_state()


func _id() -> int:
	return me.name.to_int()


func _tool(id: String):
	for t in heist.get_tools():
		if t.tool_id == id:
			return t
	return null


func _pick(id: String) -> void:
	var t = _tool(id)
	me.global_position = t.global_position + Vector3(0, -0.85, 0.8)
	heist.request_interact("item:" + t.name)


func test_defs_match_spec() -> void:
	var ids := Tools.DEFS.keys()
	ids.sort()
	assert_eq(ids, ["bolt_cutters", "drill", "emp", "glass_cutter", "jammer", "keycard_cloner", "laptop",
		"lockpicks", "pistol", "smoke", "spreader", "taser", "thermal_charge"], "the 6 van tools + the 4 from the M9 spec + 2 weapons + the thermal charge (#259)")
	assert_eq(Tools.name_of("drill"), "Thermal drill")


func test_bank_van_has_every_tool_on_the_rack() -> void:
	assert_eq(heist.get_tools().size(), 13)
	for t in heist.get_tools():
		assert_eq(t.carried_by, 0)
		assert_true(heist.VAN_ZONE.grow(1.0).has_point(t.global_position), "%s is by the van" % t.tool_id)
		assert_has(heist.get_items(), t, "tools are carryable items")


func test_no_tool_prompts_in_staging() -> void:
	for t in heist.get_tools():
		assert_true(heist.get_interaction("item:" + t.name, _id()).is_empty())


func test_pick_up_tool_after_start() -> void:
	heist.start_heist()
	var drill = _tool("drill")
	assert_eq(heist.get_interaction("item:" + drill.name, _id()).get("prompt"), "Pick up Thermal drill")
	watch_signals(heist)
	_pick("drill")
	assert_eq(heist.carried_tool(_id()), "drill")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["tool_picked", {"by": _id(), "tool": "drill"}])


func test_one_hand_tool_blocks_loot_and_loot_blocks_tool() -> void:
	heist.start_heist()
	_pick("laptop")
	assert_true(heist.get_interaction("item:" + heist._bags[0].name, _id()).is_empty(), "tool blocks loot")
	heist.request_drop()
	assert_eq(heist.carried_tool(_id()), "")
	heist._bags[0].carried_by = _id()
	assert_true(heist.get_interaction("item:" + _tool("drill").name, _id()).is_empty(), "loot blocks tool")


func test_tools_do_not_slow_or_secure() -> void:
	heist.start_heist()
	_pick("drill")
	assert_null(heist.carried_bag(_id()), "a tool is not loot (no slowdown)")
	me.global_position = Vector3(0, 0.1, 5.5)  # green zone
	heist._physics_process(0.016)
	assert_eq(heist.cash, 0)
	assert_eq(heist.carried_tool(_id()), "drill", "still holding it: tools are never secured")


func test_tied_or_caught_drops_tool() -> void:
	heist.start_heist()
	_pick("lockpicks")
	heist.cuff(_id())
	assert_eq(heist.carried_tool(_id()), "")


func test_play_again_returns_every_tool_to_the_rack() -> void:
	heist.start_heist()
	_pick("jammer")
	var home: Vector3 = _tool("jammer").home
	heist._end(HeistScript.State.ESCAPED, "done")
	heist.reset_state()  # what Play again does (restart_heist also respawns real players)
	assert_eq(heist.carried_tool(_id()), "")
	assert_eq(_tool("jammer").position, home)


func test_take_a_tool_from_a_teammate() -> void:
	heist.start_heist()
	var them := Node3D.new()
	them.name = "777"
	heist.players_root.add_child(them)
	them.global_position = me.global_position + Vector3(0, 0, 1)
	_tool("drill").carried_by = 777
	assert_eq(heist.get_take("player:777", _id()).get("prompt"), "Take their thermal drill")
