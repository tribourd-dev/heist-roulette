extends RefCounted
## Adapter for a customization preview using the existing ToonKit runtime.

const SIDE_OPTIONS := {"brows": "brow", "mitts": "mitt", "shoes": "shoe"}


static func create(model: Node, catalog: Dictionary) -> ToonKit:
	var kit := ToonKit.new()
	kit.add_child(model)
	kit._setup(model)
	for clip: String in catalog.animations:
		if not kit.anim.has_animation(clip):
			continue
		var animation := kit.anim.get_animation(clip)
		animation.loop_mode = Animation.LOOP_LINEAR if catalog.animations[clip].loop else Animation.LOOP_NONE
		# glTF packs identity and performance weights into one channel.
		# Drop the imported identity tracks so a preview clip cannot change the selected face.
		for index in range(animation.get_track_count() - 1, -1, -1):
			var path := animation.track_get_path(index)
			if animation.track_get_type(index) == Animation.TYPE_BLEND_SHAPE and String(path.get_concatenated_subnames()).begins_with("id_"):
				animation.remove_track(index)
	return kit


static func apply(kit: ToonKit, appearance: Dictionary, crew: Color, catalog: Dictionary, masked := false) -> Dictionary:
	var fitted := appearance.duplicate(true)
	var options: Dictionary = fitted.get("options", {})
	var accessories: Array = options.get("accessories", []).duplicate()
	var suppressed: Array = []
	for group: Array in catalog.get("exclusive_accessory_groups", {}).values():
		var winner := ""
		for item: String in accessories:
			if item in group:
				winner = item
		if winner.is_empty():
			continue
		for item: String in group:
			if item != winner and item in accessories:
				accessories.erase(item)
				suppressed.append({"part": item, "kept": winner})
	if masked:
		for item: String in catalog.get("face_accessories", []):
			accessories.erase(item)
	options["accessories"] = accessories
	fitted["options"] = options
	kit.apply(fitted, crew, masked)
	# Optional side choices are stored separately from the stock paired options.
	var sides: Dictionary = appearance.get("side_options", {})
	for option: String in SIDE_OPTIONS:
		var choices: Dictionary = catalog.option_parts[option]
		var overrides: Dictionary = sides.get(option, {})
		for side: String in ["l", "r"]:
			var selection: String = overrides.get(side, "")
			if not choices.has(selection):
				continue
			for choice: String in choices:
				var part := "%s__%s_%s" % [SIDE_OPTIONS[option], choice, side]
				var mesh := kit.mesh(part)
				if mesh != null and (not masked or option != "brows"):
					mesh.visible = choice == selection and (option != "brows" or part in kit.resolved.visible or _brow_clear(appearance, selection, part))
			if option == "mitts":
				_fit_glove(kit, fitted, selection, side)
	var risks: Array = []
	for pair: Array in catalog.get("sampled_collision_pairs", []):
		var first := kit.mesh(pair[0])
		var second := kit.mesh(pair[1])
		if first != null and second != null and first.visible and second.visible:
			risks.append(pair)
	return {"suppressed_accessories": suppressed, "sampled_collision_risks": risks}


static func _brow_clear(appearance: Dictionary, selection: String, part: String) -> bool:
	var alternate := appearance.duplicate(true)
	alternate["options"] = ToonKit.sanitize(appearance).options
	alternate.options.brows = selection
	return part in ToonKit.resolve(alternate).visible


static func _fit_glove(kit: ToonKit, appearance: Dictionary, selection: String, side: String) -> void:
	var alternate := appearance.duplicate(true)
	alternate["options"] = ToonKit.sanitize(appearance).options
	alternate.options.mitts = selection
	var fit: Dictionary = ToonKit.resolve(alternate).bones
	for name: String in ["mitt_%s_id" % side, "mitt_%s_fit_id" % side, "socket_tool_" + side]:
		var index := kit.skeleton.find_bone(name)
		kit.skeleton.set_bone_pose_position(index, fit[name].pos)
		kit.skeleton.set_bone_pose_scale(index, fit[name].scale)
