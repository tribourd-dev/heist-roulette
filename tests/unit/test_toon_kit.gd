extends GutTest
## The toon character kit's appearance logic (scripts/gameplay/toon_kit.gd): bounded
## saved data, identity kept apart from performance, the hat and mask rules, and the
## same bone placement as the Blender build (tools/blender/toon_kit/resolved.json).

const DIR := "res://tools/blender/toon_kit/"


func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func test_sanitize_bounds_everything() -> void:
	var a := ToonKit.sanitize({"options": {"torso": "dragon", "accessories": ["glasses", "jetpack"], "mask": 7},
		"sliders": {"eye_size": 9.0, "mouth_width": -3, "head_size": "big"}, "colors": {"body": "red", "skin": "#12ab9f"}})
	assert_eq(a.options.torso, "round_bean", "an unknown option id falls back to the default")
	assert_eq(a.options.accessories, ["glasses"])
	assert_eq(a.options.mask, "")
	assert_eq(a.sliders.eye_size, 0.12, "sliders clamp to their bounds")
	assert_eq(a.sliders.mouth_width, 0.4)
	assert_eq(a.sliders.head_size, 1.0)
	assert_eq(a.colors.body, ToonKitSpec.DATA.colors.body)
	assert_eq(a.colors.skin, "#12ab9f")


func test_saved_appearance_holds_no_performance() -> void:
	var a := ToonKit.sanitize({})
	for k: String in a.sliders:
		for word in ["blink", "squint", "gaze", "open", "smile", "frown", "purse", "skew", "grip", "point"]:
			assert_false(k.contains(word), "%s is animation, not identity" % k)
	var r := ToonKit.resolve({})
	for b: String in r.bones:
		assert_false(b in ToonKitSpec.DATA.bones.performance, "%s is a performance bone" % b)
	for mesh: String in r.keys:
		for key: String in r.keys[mesh]:
			assert_true(key.begins_with("id_"), "%s is an identity key" % key)


func test_default_matches_the_game_body() -> void:
	var r := ToonKit.resolve({})
	var body := ToonBody.pose_targets("idle", 0.0)
	assert_almost_eq(r.derived.top, 1.75, 0.001)
	assert_almost_eq(r.derived.head_y, body.head.pos.y, 0.001)
	assert_almost_eq(r.derived.belt_y, body.body.pos.y - 0.12, 0.001)
	assert_almost_eq(r.bones.foot_l_id.pos.x, body.foot_l.pos.x, 0.001)
	assert_almost_eq(r.derived.reach, 1.0, 0.002, "the default body moves its mitts by the clips' own offsets")


func test_same_placement_as_blender() -> void:
	var want := _json(DIR + "resolved.json")
	for id: String in want:
		var app := _json(DIR + "appearances/%s.json" % id)
		for variant in ["plain", "masked"]:
			var r := ToonKit.resolve(app, variant == "masked")
			var w: Dictionary = want[id][variant]
			assert_eq(r.bones.size(), w.bones.size(), id)
			for b: String in w.bones:
				for f in ["pos", "rot", "scale"]:
					var v: Array = w.bones[b][f]
					assert_almost_eq((r.bones[b][f] as Vector3).distance_to(Vector3(v[0], v[1], v[2])), 0.0, 1e-4, "%s %s %s" % [id, b, f])
			var got: Array = Array(r.visible)
			got.sort()
			var vis: Array = w.visible
			vis.sort()
			assert_eq(got, vis, "%s %s shows the same meshes" % [id, variant])
			for mesh: String in w["keys"]:
				for key: String in w["keys"][mesh]:
					assert_almost_eq(float(r.keys[mesh][key]), float(w["keys"][mesh][key]), 1e-4, "%s %s" % [mesh, key])


func test_mask_hides_the_face_and_keeps_the_saved_one() -> void:
	var app := _json(DIR + "appearances/mix.json")
	var plain := ToonKit.resolve(app)
	var masked := ToonKit.resolve(app, true)
	assert_eq(masked.appearance, plain.appearance, "the toggle never edits the appearance")
	for mesh in ["eye_l", "pupil_r", "mouth", "acc__glasses", "acc__moustache", "headwear__parcel_cap"]:
		assert_true(mesh in plain.visible, mesh)
		assert_false(mesh in masked.visible, mesh)
	for mesh in ["acc__badge", "acc__satchel", "torso__tall_bean", "head__wide"]:
		assert_true(mesh in masked.visible, mesh)


func test_hat_rim_clears_the_biggest_eyes() -> void:
	var r := ToonKit.resolve({"options": {"head": "wide", "headwear": "parcel_cap"},
		"sliders": {"head_size": 1.25, "head_width": 1.2, "eye_size": 0.12, "eye_bulge": 1.0, "eye_height": 0.5, "headwear_tilt": 1.0}})
	assert_lt(r.derived.hat_tilt, 0.0, "the cap tips back instead of cutting through the eyes")
	assert_between(r.derived.hat_raise, 0.0, 0.3)
	var hair := ToonKit.resolve({"options": {"headwear": "beanie", "hair": "tuft"}})
	assert_false("hair__tuft" in hair.visible, "no hair tuft through a hat")


func test_mouth_fits_narrow_and_wide_faces() -> void:
	var narrow := ToonKit.resolve({"options": {"head": "egg"}, "sliders": {"head_size": 0.75, "head_width": 0.85, "mouth_width": 1.6}})
	var wide := ToonKit.resolve({"options": {"head": "wide"}, "sliders": {"head_size": 1.25, "head_width": 1.2, "mouth_width": 1.6}})
	for r in [narrow, wide]:
		var half: float = ToonKitSpec.DATA.base.mouth_hw * r.bones.mouth_id.scale.x
		assert_lt(half, r.derived.head_r.x * 0.82, "the mouth stays inside the face's width")
	assert_lt(narrow.bones.mouth_id.scale.x, wide.bones.mouth_id.scale.x)


func test_character_screen_edits_a_bounded_look() -> void:
	assert_eq(CharacterScreen.label_for("round_bean"), "Round bean")
	assert_eq(CharacterScreen.saved_look({}), ToonKit.sanitize({}), "no saved look: the kit's default")
	assert_eq(CharacterScreen.saved_look({"toon_look": {"options": {"torso": "dragon"}}}).options.torso, "round_bean")
	var s := CharacterScreen.new()
	add_child_autofree(s)
	s._use_preset("gulper")
	assert_eq(s._app, ToonKit.sanitize(_json(DIR + "appearances/gulper.json")))
	var pick := s._controls["options/torso"] as OptionButton
	assert_eq(pick.get_item_metadata(pick.selected), s._app.options.torso, "the controls show the preset")
	(s._controls["sliders/eye_size"] as HSlider).value = 99.0
	assert_eq(s._app.sliders.eye_size, 0.12, "a slider can't leave its bounds")
	(s._controls["accessories/glasses"] as CheckBox).button_pressed = true
	assert_true("glasses" in s._app.options.accessories)
	s._shuffle()
	assert_eq(s._app, ToonKit.sanitize(s._app), "a shuffle is a valid look")
	for k: String in s._app.sliders:
		assert_false(k.contains("blink") or k.contains("open"), "no performance in the look")


## #423: every locker mask covers every preset's head (and the slider extremes)
## across and front to back (and top to bottom on the presets), chin on chin, keeping
## most of its shape.
func test_mask_fit_covers_every_head() -> void:
	# Bounds of the real locker masks at MaskModels.WIDTH (x, y, z), centred.
	var masks: Array[Vector3] = [Vector3(0.72, 1.14, 0.92), Vector3(0.72, 0.72, 0.62), Vector3(0.72, 0.71, 1.0),
		Vector3(0.72, 0.81, 0.69), Vector3(0.72, 0.75, 1.03), Vector3(0.72, 0.5, 0.5)]
	var apps: Array[Dictionary] = []
	for id: String in ["blinker", "foreman", "gulper", "mix"]:
		apps.append(_json(DIR + "appearances/%s.json" % id))
	apps.append({"options": {"head": "wide"}, "sliders": {"head_size": 1.25, "head_width": 1.2, "head_height": 1.2}})
	apps.append({"options": {"head": "egg"}, "sliders": {"head_size": 1.25, "head_width": 0.85, "head_height": 1.2}})
	apps.append({"options": {"head": "egg"}, "sliders": {"head_size": 0.75, "head_width": 0.85, "head_height": 0.85}})
	for app: Dictionary in apps:
		var r: Vector3 = ToonKit.resolve(app).derived.head_r
		for size: Vector3 in masks:
			var box := AABB(-size / 2.0, size)
			var t := ToonKit.mask_fit(r, box)
			var on_head: AABB = t * box
			var what := "mask %s on head %s" % [size, r]
			assert_true(on_head.size.x >= 2.0 * r.x * 1.03, "covers the head across: " + what)
			assert_true(on_head.position.z <= -r.z and on_head.end.z >= r.z, "covers front to back: " + what)
			if apps.find(app) < 4:  # the presets; the tallest slider head outgrows a stretched mask (it hides under it)
				assert_true(on_head.position.y <= -r.y and on_head.end.y >= r.y, "covers top to bottom: " + what)
			assert_almost_eq(on_head.position.y, -r.y * ToonKit.MASK_MARGIN.y, 0.001, "its chin on the head's: " + what)
			assert_almost_eq(on_head.get_center().x, 0.0, 0.001, "centred: " + what)
			var k := t.basis.get_scale()
			assert_true(maxf(k.x, k.z) / minf(k.x, k.z) <= ToonKit.MASK_SQUASH + 0.0001, "keeps most of its shape: " + what)
			assert_true(k.y >= minf(k.x, k.z) - 0.0001 and k.y <= maxf(k.x, k.z) * ToonKit.MASK_STRETCH_Y + 0.0001,
				"stretches up a little at most: " + what)


## #423: the Character screen marks the preset the loaded look started from.
func test_character_screen_marks_the_loaded_preset() -> void:
	assert_eq(CharacterScreen.loaded_preset(_json(DIR + "appearances/mix.json")), 3)
	assert_eq(CharacterScreen.loaded_preset(ToonKit.sanitize(_json(DIR + "appearances/foreman.json"))), 1)
	assert_eq(CharacterScreen.loaded_preset(ToonKit.sanitize({})), -1, "the kit's default: none")


## #423: an open-backed mask is drawn inside too, on its own material copy.
func test_mask_backs_are_closed() -> void:
	var shared := StandardMaterial3D.new()
	var mask := Node3D.new()
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.material_override = shared
		mask.add_child(mi)
	ToonKit.close_mask_back(mask)
	for mi: MeshInstance3D in mask.get_children():
		assert_eq((mi.material_override as BaseMaterial3D).cull_mode, BaseMaterial3D.CULL_DISABLED)
	assert_eq(shared.cull_mode, BaseMaterial3D.CULL_BACK, "the shared palette is untouched")
	mask.free()
