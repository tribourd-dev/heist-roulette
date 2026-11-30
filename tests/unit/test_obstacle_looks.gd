extends GutTest
## How the jewelry store's opened obstacles look (#118): a cut case keeps its
## glass with a disc cut from the lid, a smashed one leaves shards; the safe
## stands open (scorched if drilled) instead of vanishing; the gate's chain is
## cut or its padlock lies there. Visual only, synced through `how`.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	heist.reset_state()
	heist._swap_level("jewelry")
	heist.start_heist()


func _obs(id: String) -> Obstacle:
	return heist.level.obstacles[id]


func test_how_is_synced_and_reset() -> void:
	var case := _obs("case:0")
	var sync := case.get_node_or_null("Sync") as MultiplayerSynchronizer
	if sync == null:
		for c in case.get_children():
			if c is MultiplayerSynchronizer:
				sync = c
	assert_not_null(sync)
	assert_true(sync.replication_config.has_property(NodePath(".:how")), "clients learn how it was opened")
	case.how = "case_cut"
	case.open = true
	case.reset()
	assert_eq(case.how, "", "Play again closes it and forgets how")


func test_smashing_and_forcing_say_how() -> void:
	var case := _obs("case:1")
	case._use(1)  # no glass cutter: smashed
	assert_eq(case.how, "case_smashed")
	var gate := _obs("gate")
	gate._use(1)  # no bolt cutters: forced
	assert_eq(gate.how, "gate_forced")


func test_cut_case_keeps_its_glass_smashed_one_leaves_shards() -> void:
	var cut := _obs("case:0")
	cut.how = "case_cut"
	cut.open = true
	cut._process(0.0)
	assert_true(cut.get_node("Mesh").visible, "the glass stays")
	assert_not_null(cut.get_node_or_null("Looks/CutRing"), "with a disc cut from the lid")
	assert_eq(cut.collision_layer, 0, "still walk-through: the bag can be taken")
	var smashed := _obs("case:2")
	smashed.how = "case_smashed"
	smashed.open = true
	smashed._process(0.0)
	assert_false(smashed.get_node("Mesh").visible, "the glass is gone")
	assert_not_null(smashed.get_node_or_null("Looks/Shard0"), "shards on the base")
	var shard := smashed.get_node("Looks/Shard0") as Node3D
	assert_lt(shard.global_position.y, smashed.global_position.y, "lying low, on the base")
	smashed.reset()
	smashed._process(0.0)
	assert_false(smashed.get_node("Looks").visible, "Play again: shards gone")
	assert_true(smashed.get_node("Mesh").visible, "and the glass back")


func test_safe_stands_open_drilled_or_by_the_manager() -> void:
	var safe := _obs("safe")
	safe.how = "safe_drilled"
	safe._open()
	safe._process(0.0)
	var looks := safe.get_node_or_null("Looks") as Node3D
	assert_not_null(looks, "an open safe, not nothing")
	assert_not_null(looks.get_node_or_null("Hinge/Door"), "its door swung open")
	assert_not_null(looks.get_node_or_null("Hinge/Scorch"), "scorched where the drill went in")
	# The door swings out into the office, not into the wall behind.
	var door := looks.get_node("Hinge/Door") as Node3D
	assert_gt(door.global_position.z, safe.global_position.z, "the door is in front of the safe (+Z, the office)")
	# The loot shows inside.
	for b in safe.locked_bags:
		assert_false(b.locked, "its bags are free")
	safe.reset()
	safe._process(0.0)
	safe.how = "safe_keyholder"
	safe.open = true
	safe._process(0.0)
	assert_null(safe.get_node_or_null("Looks/Hinge/Scorch"), "the manager's way leaves no scorch")


func test_gate_chain_cut_or_padlock_left() -> void:
	var gate := _obs("gate")
	assert_true(gate.get_node("Mesh/Chain").visible, "chained shut")
	gate.how = "gate_cut"
	gate.open = true
	gate._process(0.0)
	assert_false(gate.get_node("Mesh/Chain").visible, "cut: gone from the gate")
	assert_not_null(gate.get_node_or_null("Looks/ChainEnd0"), "its ends on the ground")
	assert_not_null(gate.get_node_or_null("Looks/Padlock"))
	gate.reset()
	gate._process(0.0)
	gate.how = "gate_forced"
	gate.open = true
	gate._process(0.0)
	assert_null(gate.get_node_or_null("Looks/ChainEnd0"), "forced: the chain wasn't cut")
	assert_not_null(gate.get_node_or_null("Looks/Padlock"), "the padlock lies there")


func _carry(tool: String, peer := 1) -> void:
	for t in heist.get_tools():
		t.carried_by = peer if t.tool_id == tool else (0 if t.carried_by == peer else t.carried_by)


func test_the_tool_paths_say_how() -> void:
	_carry("glass_cutter")
	_obs("case:0")._use(1)
	assert_eq(_obs("case:0").how, "case_cut", "the glass cutter cuts")
	_carry("bolt_cutters")
	_obs("gate")._use(1)
	assert_eq(_obs("gate").how, "gate_cut", "the bolt cutters cut the chain")
	_carry("")
	var safe := _obs("safe")
	safe.open_by_keyholder(1)
	assert_eq(safe.how, "safe_keyholder", "the manager opens it")


func test_the_safe_shell_follows_the_dressed_model_and_the_mirror() -> void:
	for seed_id in [0, 1]:
		heist.layout_seed = seed_id
		heist._swap_level("jewelry")
		heist.start_heist()
		await wait_physics_frames(3)  # ObstacleDress dresses two physics frames after _ready
		var safe := _obs("safe")
		assert_not_null(safe.get_node_or_null("Mesh/Model"), "seed %d: dressed" % seed_id)
		safe.how = "safe_drilled"
		safe._open()
		safe._process(0.0)
		var looks := safe.get_node("Looks") as Node3D
		var model := safe.get_node("Mesh/Model") as Node3D
		assert_almost_eq(looks.rotation.y, model.rotation.y, 0.001, "seed %d: turned like the model" % seed_id)
		var mirrored: bool = heist.level.mirrored
		assert_eq(mirrored, seed_id == 1, "seed 1 is the mirrored layout")
		assert_eq(looks.scale.x < 0.0, mirrored, "seed %d: mirrored with the layout" % seed_id)
		var door := looks.get_node("Hinge/Door") as Node3D
		assert_gt(door.global_position.z, safe.global_position.z, "seed %d: the door swings into the office" % seed_id)


func test_every_chained_gate_drops_its_chain() -> void:
	for level_id in ["depot", "training"]:
		heist._swap_level(level_id)
		heist.start_heist()
		var gate := _obs("gate")
		assert_not_null(gate.get_node_or_null("Mesh/Chain"), "%s: the chain is named" % level_id)
		gate.how = "gate_cut"
		gate.open = true
		gate._process(0.0)
		assert_false(gate.get_node("Mesh/Chain").visible, "%s: cut, it's gone from the gate" % level_id)
