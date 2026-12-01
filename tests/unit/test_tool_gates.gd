extends GutTest
## Tool requirements (#43): the drill opens the vault, the laptop works the panel.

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
	heist.start_heist()


func _id() -> int:
	return me.name.to_int()


func _hold(tool_id: String) -> void:
	for t in heist.get_tools():
		if t.carried_by == _id():
			t.carried_by = 0
	for t in heist.get_tools():
		if t.tool_id == tool_id:
			t.carried_by = _id()


func test_vault_needs_drill() -> void:
	me.global_position = Vector3(8, 0.1, -12.8)
	var info: Dictionary = heist.get_interaction("vault", _id())
	assert_eq(info.get("prompt"), "Needs a thermal drill")
	assert_true(info.get("info_only", false))
	heist.request_interact("vault")
	assert_false(heist.vault_open, "the host refuses without the drill")
	_hold("drill")
	assert_eq(heist.get_interaction("vault", _id()).get("prompt"), "Drill the vault door")
	heist.request_interact("vault")
	assert_false(heist.vault_open, "a finished hold opens nothing: the drill runs on the host (DrillHeat)")
	_drill_carefully()
	assert_true(heist.vault_open)


func test_other_tools_do_not_open_the_vault() -> void:
	me.global_position = Vector3(8, 0.1, -12.8)
	for id in ["laptop", "lockpicks", "bolt_cutters", "glass_cutter", "jammer"]:
		_hold(id)
		assert_eq(heist.get_interaction("vault", _id()).get("prompt"), "Needs a thermal drill", id)
		heist.request_interact("vault")
	assert_false(heist.vault_open)


func test_loot_in_hand_is_not_a_drill() -> void:
	me.global_position = Vector3(8, 0.1, -12.8)
	heist._bags[6].carried_by = _id()
	assert_eq(heist.get_interaction("vault", _id()).get("prompt"), "Needs a thermal drill")


func test_panel_needs_laptop_both_ways() -> void:
	me.global_position = Vector3(-8, 0.1, -20.5)
	assert_eq(heist.get_interaction("panel", _id()).get("prompt"), "Needs a laptop")
	heist.request_interact("panel")
	assert_true(heist.cameras_on, "refused without the laptop")
	_hold("laptop")
	assert_eq(heist.get_interaction("panel", _id()).get("prompt"), "Disable security cameras")
	heist.request_interact("panel")
	assert_false(heist.cameras_on)
	assert_eq(heist.get_interaction("panel", _id()).get("prompt"), "Turn security cameras back on")
	_hold("drill")
	assert_eq(heist.get_interaction("panel", _id()).get("prompt"), "Needs a laptop", "back on also needs it")


func test_vault_cracked_event_only_on_drill_route() -> void:
	me.global_position = Vector3(8, 0.1, -12.8)
	_hold("drill")
	watch_signals(heist)
	_drill_carefully()
	assert_signal_emitted_with_parameters(heist, "heist_event", ["vault_cracked", {"by": _id()}])


## Drill the vault like a careful player (tools with personality): 2 s on, ease
## off 0.6 s, until it opens; the host's heat meter does the work.
func _drill_carefully() -> void:
	var heat: DrillHeat = heist.get_drill_heat()
	for cycle in 20:
		if heist.vault_open:
			return
		heist.request_action_start("drill:vault", 0)
		for i in 40:
			heat.host_step(0.05)
		heist.request_action_end()
		for i in 12:
			heat.host_step(0.05)
