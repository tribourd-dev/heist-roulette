extends GutTest
## Unit tests for how player.gd routes "Hold E" between interaction providers
## (Restraints first, then the level).

const PlayerScript := preload("res://scripts/gameplay/player.gd")


func test_first_non_empty_answer_wins() -> void:
	var answers: Array[Dictionary] = [{}, {"prompt": "Crack the vault", "time": 6.0}, {"prompt": "x", "time": 1.0}]
	assert_eq(PlayerScript.pick_provider(answers), 1)


func test_restraints_answer_beats_level_answer() -> void:
	var answers: Array[Dictionary] = [{"prompt": "Untie", "time": 5.0, "hold_action": "untie"}, {"prompt": "Free teammate", "time": 3.0}]
	assert_eq(PlayerScript.pick_provider(answers), 0)


func test_no_answer_is_minus_one() -> void:
	var answers: Array[Dictionary] = [{}, {}]
	assert_eq(PlayerScript.pick_provider(answers), -1)
	var none: Array[Dictionary] = []
	assert_eq(PlayerScript.pick_provider(none), -1)


func test_level_and_restraints_are_both_providers() -> void:
	var heist = load("res://scripts/gameplay/heist.gd").new()
	add_child_autofree(heist)
	var restraints = load("res://scripts/gameplay/restraints.gd").new()
	add_child_autofree(restraints)
	var providers := get_tree().get_nodes_in_group("interaction_providers")
	assert_has(providers, heist, "the level must answer Hold E (vault, loot, van...)")
	assert_has(providers, restraints)


## End to end: a real player in the real bank, looking at things, gets the right prompt.
func _bank_with_player(pos: Vector3) -> CharacterBody3D:
	var heist = load("res://scripts/gameplay/heist.gd").new()
	add_child_autofree(heist)
	heist.start_heist()  # out of staging, so heist and restraint actions are live
	var players := Node3D.new()
	add_child_autofree(players)
	heist.players_root = players
	var restraints = load("res://scripts/gameplay/restraints.gd").new()
	add_child_autofree(restraints)
	var me: CharacterBody3D = load("res://scenes/player.tscn").instantiate()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	me.global_position = pos  # facing -Z (north) by default
	return me


func test_level_prompt_reaches_player_through_routing() -> void:
	var me := _bank_with_player(Vector3(-8, 0.1, -20.4))  # just south of the security panel
	var heist = get_tree().get_first_node_in_group("heist")
	for t in heist.get_tools():
		if t.tool_id == "laptop":
			t.carried_by = me.name.to_int()  # the panel needs the laptop (#43)
	await wait_physics_frames(2)
	me._update_interaction(0.016, true)
	assert_eq(me.interact_prompt, "Press E — Disable security cameras", "the password puzzle opens on a press (#630)")


func test_restraint_prompt_on_another_player() -> void:
	var me := _bank_with_player(Vector3(0, 0.1, 3.0))  # outside by the van
	var other: CharacterBody3D = load("res://scenes/player.tscn").instantiate()
	other.name = "777"
	me.get_parent().add_child(other)
	other.global_position = Vector3(0, 0.1, 1.8)  # 1.2 m in front of me
	await wait_physics_frames(2)
	me._update_interaction(0.016, true)
	assert_false("Grab" in me.interact_prompt, "no grab of a standing teammate (the pick-up spec)")


func test_carrying_teammate_offers_take_on_t() -> void:
	var me := _bank_with_player(Vector3(0, 0.1, 3.0))
	var other: CharacterBody3D = load("res://scenes/player.tscn").instantiate()
	other.name = "777"
	me.get_parent().add_child(other)
	other.global_position = Vector3(0, 0.1, 1.8)
	var heist = get_tree().get_first_node_in_group("heist")
	heist._bags[0].carried_by = 777  # they carry a $2,500 bag
	await wait_physics_frames(2)
	me._update_interaction(0.016, true)
	assert_false("Grab" in me.interact_prompt, "no grab (the pick-up spec)")
	assert_eq(me._take_prompt, "Hold T — Take their loot ($2,500)")


func test_providers_are_ordered_restraints_first() -> void:
	var level := Node.new()
	level.add_to_group("interaction_providers")
	var restraints := Node.new()
	restraints.add_to_group("interaction_providers")
	restraints.add_to_group("restraints")
	add_child_autofree(level)
	add_child_autofree(restraints)
	var ordered := PlayerScript.order_providers([level, restraints] as Array[Node])
	assert_eq(ordered, [restraints, level] as Array[Node])
