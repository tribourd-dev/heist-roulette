extends GutTest
## The High Street vault door wears a model, not the grey code box (#810): its own (#763, HSVaultDoorArt), or the shared one without that file;
## and ArtProfile.trim_small_shadows leaves big pieces casting sun shadows (#813).

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var lvl: Level


func _load(seed: int) -> void:
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist.layout_seed = seed
	heist._swap_level("high_street")
	lvl = heist.level
	await wait_physics_frames(4)


func after_each() -> void:
	if heist != null:
		var players: Node = heist.players_root
		remove_child(heist)
		heist.free()
		players.free()
		heist = null
	await wait_physics_frames(2)


func test_the_vault_door_gets_the_model_on_both_layouts() -> void:
	for seed in [0, 1]:
		await _load(seed)
		var door: Node = lvl.obstacles["vault_door"]
		var dress := door.get_node_or_null("Dress") as ObstacleDress
		if HSVaultDoorArt.available():
			# High Street's own door (#763) takes the shared model's place; test_high_street_vault_door_art covers it.
			assert_null(dress, "seed %d: High Street's own door, not the shared model" % seed)
			assert_not_null(door.get_node_or_null("Mesh/Model"), "seed %d: the vault door is dressed" % seed)
			assert_null((door.get_node("Mesh") as MeshInstance3D).mesh, "the grey box mesh is gone")
			await after_each()
			continue
		assert_not_null(dress, "seed %d: the vault door is dressed (the shared model stands in)" % seed)
		if dress != null:
			assert_eq(dress.model_id, "vault_door")
			assert_true(dress.fill, "the model fills the doorway")
			assert_eq(dress.mirror, lvl.mirrored)
			await wait_physics_frames(2)
			assert_true(dress.dressed(), "seed %d: the box became the model" % seed)
			assert_null((door.get_node("Mesh") as MeshInstance3D).mesh, "the grey box mesh is gone")
		await after_each()


func test_small_pieces_lose_their_sun_shadow_and_big_ones_keep_it() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var small := MeshInstance3D.new()
	small.mesh = BoxMesh.new()  # 1 m
	var big := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(4, 1.5, 0.7)
	big.mesh = bm
	root.add_child(small)
	root.add_child(big)
	assert_eq(ArtProfile.trim_small_shadows(root, 2.0), 1)
	assert_eq(small.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_ne(big.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
