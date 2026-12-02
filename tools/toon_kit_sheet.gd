extends SceneTree
## The toon character kit in Godot (docs/art/toon-kit.md): dresses the GLB from the
## example appearances, runs the checks that need the engine, and saves a lineup and
## frames of the three test beats to user://toon_kit/. Needs a window:
##   "$(godot_bin)" --path . --resolution 1600x760 --script res://tools/toon_kit_sheet.gd
## Prints one `[toon-kit] PASS|FAIL ...` line per check and ends `[toon-kit] done: N failed`.

const APPEARANCES := "res://tools/blender/toon_kit/appearances/"
const LINEUP := [["blinker", Color("a44fd6")], ["foreman", Color("f2c81e")], ["gulper", Color("f08a2c")], ["mix", Color("2bd1c4")]]
const BEATS := {"side_eye": [0.3, 0.65, 1.3], "caught": [0.35, 0.8, 1.9], "fake_confidence": [0.45, 1.75, 3.6]}

var _failed := 0
var _kits: Array[ToonKit] = []


func _check(what: String, ok: bool, detail: String) -> void:
	if not ok:
		_failed += 1
	print("[toon-kit] %s %s: %s" % ["PASS" if ok else "FAIL", what, detail])


func _load_json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _bounds(mi: MeshInstance3D) -> AABB:
	# Skinned meshes: the bone's pose places the mesh, so measure through the skeleton.
	var sk := mi.get_parent() as Skeleton3D
	var bone := mi.skin.get_bind_bone(0) if mi.skin.get_bind_bone(0) >= 0 else sk.find_bone(mi.skin.get_bind_name(0))
	var xf := sk.global_transform * sk.get_bone_global_pose(bone) * mi.skin.get_bind_pose(0)
	return xf * mi.mesh.get_aabb()


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://toon_kit"))
	root.get_texture().get_image().save_png("user://toon_kit/%s.png" % name)


func _initialize() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("ddd6cf")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.75
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 25, 0)
	stage.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 12
	stage.add_child(cam)
	# The kit faces -Z, so the camera stands in front of it.
	cam.look_at_from_position(Vector3(0, 1.3, -17.0), Vector3(0, 0.95, 0))

	# --- The plain kit, as imported.
	var kit := ToonKit.create()
	_check("the GLB imports", kit != null, ToonKit.SCENE_PATH)
	if kit == null:
		print("[toon-kit] done: 1 failed")
		quit(1)
		return
	stage.add_child(kit)
	var spec: Dictionary = ToonKitSpec.DATA
	var missing: Array = []
	for group: String in spec.bones:
		for b: String in spec.bones[group]:
			if kit.skeleton.find_bone(b) < 0:
				missing.append(b)
	_check("one skeleton with every identity, performance and socket bone", missing.is_empty(),
		"%d bones; missing %s" % [kit.skeleton.get_bone_count(), missing])
	var stray: Array = []
	var no_clip: Array = []
	for clip: String in spec.clips:
		if not kit.anim.has_animation(clip):
			no_clip.append(clip)
			continue
		var an := kit.anim.get_animation(clip)
		for t in an.get_track_count():
			var path := String(an.track_get_path(t))
			var sub := path.get_slice(":", 1)
			var is_key := an.track_get_type(t) == Animation.TYPE_BLEND_SHAPE
			if (is_key and sub.begins_with("id_")) or (not is_key and not (sub in spec.bones.performance)):
				stray.append("%s %s" % [clip, path])
	_check("every clip is there and moves performance bones and shape keys only", no_clip.is_empty() and stray.is_empty(),
		"%s; missing %s, stray tracks %s" % [", ".join(kit.anim.get_animation_list()), no_clip, stray])
	var no_key: Array = []
	for key: String in spec.shape_keys.mouth:
		if kit.mesh("mouth").find_blend_shape_by_name(key) < 0:
			no_key.append(key)
	for key: String in spec.shape_keys.mitt:
		if kit.mesh("mitt__oversized_r").find_blend_shape_by_name(key) < 0:
			no_key.append(key)
	_check("the facial and mitt shape keys import by name", no_key.is_empty(), "missing %s" % [no_key])
	await process_frame
	var head := _bounds(kit.mesh("head__round"))
	var belt := _bounds(kit.mesh("belt__plain"))
	var nose := _bounds(kit.mesh("nose__button"))
	var body := ToonBody.pose_targets("idle", 0.0)
	_check("the default body matches ToonBody: height, belt, forward", absf(head.end.y - 1.75) < 0.01
		and absf(belt.get_center().y - (body.body.pos.y - 0.12)) < 0.01 and nose.position.z < head.position.z,
		"head top %.3f (ToonBody 1.75), belt y %.3f (ToonBody %.2f), nose tip z %.3f in front of the head at %.3f (-Z forward)"
		% [head.end.y, belt.get_center().y, body.body.pos.y - 0.12, nose.position.z, head.position.z])
	kit.queue_free()

	# --- The lineup.
	var parity := _load_json("res://tools/blender/toon_kit/resolved.json")
	var worst := 0.0
	var vis_same := true
	for i in LINEUP.size():
		var id: String = LINEUP[i][0]
		var app := _load_json(APPEARANCES + id + ".json")
		var k := ToonKit.create()
		stage.add_child(k)
		k.position.x = 2.7 - 1.8 * i
		k.rotation.y = 0.0
		k.apply(app, LINEUP[i][1])
		_kits.append(k)
		var want: Dictionary = parity[id].plain
		for b: String in want.bones:
			for f: String in ["pos", "rot", "scale"]:
				var w: Array = want.bones[b][f]
				worst = maxf(worst, ((k.resolved.bones[b][f] as Vector3) - Vector3(w[0], w[1], w[2])).length())
		var got_vis: Array = Array(k.resolved.visible)
		got_vis.sort()
		var want_vis: Array = want.visible
		want_vis.sort()
		vis_same = vis_same and got_vis == want_vis
	_check("Godot places the identity bones exactly where Blender does", worst < 1e-4 and vis_same,
		"largest difference over 4 appearances %.6f; the same meshes show: %s" % [worst, vis_same])
	await _shot("lineup_front")
	for k in _kits:
		k.rotation.y = deg_to_rad(38)
	await _shot("lineup_three_quarter")
	for k in _kits:
		k.rotation.y = deg_to_rad(12)

	# --- The three beats on all four, with the clipboard on the left tool socket.
	var boards: Array[Node3D] = []
	var board_scene := load("res://assets/models/shared/prop_clipboard.glb") as PackedScene
	for k in _kits:
		var board: Node3D = board_scene.instantiate()
		k.socket("socket_tool_l").add_child(board)
		board.position = Vector3(0, 0.12, -0.03)
		board.rotation.z = PI  # upside down
		board.visible = false
		boards.append(board)
	var gulper := _kits[2]
	var teeth := gulper.skeleton.find_bone("teeth")
	var head_bone := gulper.skeleton.find_bone("head")
	var root_before := (gulper.skeleton.get_bone_global_pose(head_bone).affine_inverse() * gulper.skeleton.get_bone_global_pose(teeth)).origin
	var tooth_moved := 0.0
	var open_max := 0.0
	var show_max := 0.0
	for clip: String in BEATS:
		for b in boards:
			b.visible = clip == "fake_confidence"
		for k in _kits:
			k.play(clip)
		for j in BEATS[clip].size():
			for k in _kits:
				k.anim.seek(BEATS[clip][j], true)
			await process_frame
			if clip == "caught":
				var now := (gulper.skeleton.get_bone_global_pose(head_bone).affine_inverse() * gulper.skeleton.get_bone_global_pose(teeth)).origin
				tooth_moved = maxf(tooth_moved, (now - root_before).length())
				open_max = maxf(open_max, gulper.get_key("mouth", "mouth_open"))
				show_max = maxf(show_max, gulper.skeleton.get_bone_pose_scale(teeth).y)
			await _shot("%s_%d" % [clip, j])
	_check("the Gulper's tooth stays put while the jaw drops", tooth_moved < 1e-4 and open_max > 0.95 and show_max > 0.99,
		"mouth_open reached %.2f; the tooth's root moved %.6f m on the head; the tooth shows fully (scale %.2f)" % [open_max, tooth_moved, show_max])
	var drift := 0.0
	for k in _kits:
		k.neutral()
		for b: String in k.resolved.bones:
			var i := k.skeleton.find_bone(b)
			drift = maxf(drift, (k.skeleton.get_bone_pose_position(i) - k.resolved.bones[b].pos).length())
		for key: String in spec.shape_keys.mouth:
			drift = maxf(drift, absf(k.get_key("mouth", key)))
		for key: String in k.resolved.keys.mouth:
			drift = maxf(drift, absf(k.get_key("mouth", key) - k.resolved.keys.mouth[key]))
	_check("neutral() gives every character its saved resting face back", drift < 1e-5,
		"after the three beats: identity bones and identity keys off by %.6f, performance keys at 0" % drift)
	for b in boards:
		b.visible = false

	# --- Gaze: far to each side, the pupils stop at their limits.
	var gaze_ok := true
	for k in _kits:
		k.look_at_point(k.global_position + Vector3(50, 1.4, -1))
		for sd in ["l", "r"]:
			var e := k.skeleton.get_bone_pose_rotation(k.skeleton.find_bone("pupil_" + sd)).get_euler()
			gaze_ok = gaze_ok and absf(rad_to_deg(e.y)) <= spec.base.gaze_yaw + 0.01 and absf(rad_to_deg(e.x)) <= spec.base.gaze_pitch + 0.01
	_check("look_at_point() keeps the pupils inside their limits", gaze_ok, "a target 50 m to the side on all four")
	await _shot("gaze_side")
	for k in _kits:
		k.neutral()

	# --- Masks: the real locker masks through the game's own mask code.
	var mask_id := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mask="):
			mask_id = a.get_slice("=", 1)
	var masks: Array = [mask_id] if mask_id != "" else ["mask_fox", "mask_plain", "mask_skull", "mask_crown"]
	var face_left: Array = []
	var saved_same := true
	for i in _kits.size():
		var k := _kits[i]
		var before: Dictionary = k.resolved.appearance.duplicate(true)
		k.set_masked(true, {"model": masks[i % masks.size()]})
		for mname: String in ["eye_l", "eye_r", "pupil_l", "pupil_r", "mouth", "acc__glasses", "acc__moustache",
				"headwear__parcel_cap", "hair__tuft"]:
			if k.mesh(mname).visible:
				face_left.append("%s %s" % [LINEUP[i][0], mname])
		saved_same = saved_same and k.resolved.appearance == before
	await _shot("masked")
	for k in _kits:
		k.set_masked(false)
	await process_frame
	var back := _kits[0].mesh("eye_l").visible and _kits[3].mesh("acc__glasses").visible and _kits[1].mesh("headwear__parcel_cap").visible
	_check("a locker mask hides the face without touching the saved appearance", face_left.is_empty() and saved_same and back,
		"masks %s; still showing under the mask: %s; appearance unchanged: %s; face back when the mask comes off: %s"
		% [masks, face_left, saved_same, back])
	await _shot("unmasked")
	print("[toon-kit] saved ", ProjectSettings.globalize_path("user://toon_kit/"))
	print("[toon-kit] done: %d failed" % _failed)
	quit(1 if _failed > 0 else 0)
