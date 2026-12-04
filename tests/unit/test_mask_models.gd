extends GutTest
## Generated locker masks (#282): every locker mask names a model that loads
## on the palette; a mask node wears it at the old mask's size, facing forward;
## metal and glow looks keep a finish; without a model the shapes still build.

const PlayerScript := preload("res://scripts/gameplay/player.gd")


func test_every_locker_mask_has_a_model() -> void:
	var ids := Unlocks.ids_of("mask")
	assert_eq(ids.size(), 13)
	for id in ids:
		var look: Dictionary = Unlocks.get_def(id).look
		if look.has("design"):
			assert_true(id in load("res://scripts/autoload/profile.gd").STARTERS, "%s starts unlocked" % id)
		else:
			assert_eq(look.get("model", ""), id, "%s names its model" % id)
			assert_true(ItemModels.has_model(id), "%s model loads" % id)
		assert_true(look.has("shape"), "%s keeps a fallback shape" % id)


func test_a_mask_node_wears_the_model() -> void:
	for id in Unlocks.ids_of("mask"):
		var node := MeshInstance3D.new()
		add_child_autofree(node)
		PlayerScript.apply_mask_look(node, Unlocks.get_def(id).look)
		assert_null(node.mesh, "%s: no programmer-art shape" % id)
		var model := node.get_node_or_null("MaskModel") as Node3D
		assert_not_null(model, "%s: the model is on" % id)
		if model == null:
			continue
		var b := ItemModels.bounds(model)
		var box: AABB = model.transform * b
		assert_almost_eq(box.size.x, MaskModels.WIDTH, 0.01, "%s: as wide as the old mask" % id)
		assert_almost_eq(box.get_center(), Vector3.ZERO, Vector3.ONE * 0.01, "%s: centred on the node" % id)
		assert_almost_eq(model.rotation.y, PI, 0.001, "%s: faces forward (-Z)" % id)


func test_finishes_follow_the_look() -> void:
	var gold := MaskModels.material_for(Unlocks.get_def("mask_gold").look)
	assert_gt(gold.metallic, 0.0, "gold shines")
	assert_lte(gold.metallic, MaskModels.MAX_METAL, "but stays readable")
	var neon := MaskModels.material_for(Unlocks.get_def("mask_neon").look)
	assert_true(neon.emission_enabled, "neon glows")
	assert_eq(neon.emission_texture, neon.albedo_texture, "each swatch glows in its own colour")
	var plain := MaskModels.material_for(Unlocks.get_def("mask_plain").look)
	assert_false(plain.emission_enabled)
	assert_eq(plain.metallic, 0.0)


func test_without_a_model_the_shapes_build() -> void:
	var node := MeshInstance3D.new()
	add_child_autofree(node)
	PlayerScript.apply_mask_look(node, {"model": "mask_missing", "shape": "sphere", "color": Color.RED, "nose": Color.BLUE})
	assert_true(node.mesh is SphereMesh, "falls back to the shape")
	assert_null(node.get_node_or_null("MaskModel"))


func test_switching_masks_replaces_the_model() -> void:
	var node := MeshInstance3D.new()
	add_child_autofree(node)
	PlayerScript.apply_mask_look(node, Unlocks.get_def("mask_fox").look)
	PlayerScript.apply_mask_look(node, Unlocks.get_def("mask_clown").look)
	assert_eq(node.get_child_count(), 1, "one mask at a time, straight away")
	assert_not_null(node.get_node_or_null("MaskModel"), "the new one keeps its name")


func test_our_own_mask_model_is_shadow_only() -> void:
	# The real player.tscn as our own player (offline we are peer 1): the mask
	# model must not appear in front of the first-person camera.
	var p: Node3D = load("res://scenes/player.tscn").instantiate()
	p.name = "1"
	add_child_autofree(p)
	await wait_process_frames(2)
	p.public_profile = {"rank": 5, "mask": "mask_fox", "outfit": "outfit_charcoal"}
	p.call("_apply_cosmetics")
	var mask: MeshInstance3D = p.get_node("Head/Mask")
	var meshes := mask.find_children("*", "GeometryInstance3D", true, false)
	assert_gt(meshes.size(), 0, "the fox model is on")
	for gi: GeometryInstance3D in meshes:
		assert_eq(gi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "%s: shadow only" % gi.name)


func test_a_mask_whose_model_failed_to_load_builds_its_shape() -> void:
	var had: bool = ItemModels._scenes.has("mask_fox")
	var before = ItemModels._scenes.get("mask_fox")
	ItemModels._scenes["mask_fox"] = null  # as after a failed load (a Git LFS pointer)
	var node := MeshInstance3D.new()
	add_child_autofree(node)
	PlayerScript.apply_mask_look(node, Unlocks.get_def("mask_fox").look)
	assert_true(node.mesh is PrismMesh, "the fox's fallback prism")
	if had:
		ItemModels._scenes["mask_fox"] = before
	else:
		ItemModels._scenes.erase("mask_fox")


func test_the_capsule_mask_is_centred_for_a_model() -> void:
	var p: Node3D = load("res://scenes/player.tscn").instantiate()
	p.name = "1"
	add_child_autofree(p)
	await wait_process_frames(2)
	p.public_profile = {"rank": 5, "mask": "mask_skull", "outfit": "outfit_charcoal"}
	p.call("_apply_cosmetics")
	assert_almost_eq(p.get_node("Head/Mask").position.z, PlayerScript.MASK_MODEL_Z, 0.001, "full-head model on the head")


func test_new_masks_clear_the_collar_at_customization_limits() -> void:
	var kit := ToonKit.create()
	add_child_autofree(kit)
	var spec: Dictionary = ToonKitSpec.DATA
	for id in Unlocks.ids_of("mask"):
		var look: Dictionary = Unlocks.get_def(id).look
		if not look.has("design"):
			continue
		kit.set_masked(true, look)
		for head in spec.options.head:
			for torso in spec.options.torso:
				for limit in [0, 1]:
					var sliders := {}
					for slider in ["head_size", "head_width", "head_height"]:
						sliders[slider] = spec.sliders[slider][limit]
					kit.apply({"options": {"head": head, "torso": torso, "headwear": "parcel_cap",
						"accessories": ["glasses", "moustache"]}, "sliders": sliders}, Color.GOLD, true)
					var box: AABB = kit._mask_in_head() * kit._mask_box
					assert_gt(kit.resolved.derived.head_y + box.position.y, spec.options.torso[torso].y1,
						"%s chin clears the %s collar on %s" % [id, torso, head])
					assert_true(kit.mesh("head__" + head).visible)
					assert_true(kit._ears[0].visible)
					assert_not_null(kit._mask.get_node_or_null("MaskModel/RetentionBand"))
					assert_false(kit._baseball_cap.visible)
					assert_false(kit.mesh("acc__glasses").visible)
					assert_false(kit.mesh("acc__moustache").visible)
