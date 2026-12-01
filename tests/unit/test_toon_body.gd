extends GutTest
## ToonBody (#332): the procedural cartoon body. Which pose a player state
## shows (priorities from the spec, §5b.6), that every pose moves every part and
## reads differently from the others, and that the body never collides.

const POSES: Array[String] = ["ko", "tied", "dragged", "grabbed", "hands_up", "stagger", "punch", "aim",
	"carry", "crouch_walk", "crouch", "run", "walk", "idle"]


func test_pose_priority_matches_the_spec() -> void:
	assert_eq(ToonBody.pose_for({"escaped": true, "knocked_out": true}), "none")
	assert_eq(ToonBody.pose_for({"spectating": true}), "none")
	assert_eq(ToonBody.pose_for({"knocked_out": true, "tied": true}), "ko")
	assert_eq(ToonBody.pose_for({"tied": true, "held": true}), "tied")
	assert_eq(ToonBody.pose_for({"dragged": true, "cuffed": true}), "dragged")
	assert_eq(ToonBody.pose_for({"held": true, "cuffed": true}), "grabbed")
	assert_eq(ToonBody.pose_for({"cuffed": true, "staggered": true}), "hands_up")
	assert_eq(ToonBody.pose_for({"staggered": true, "punching": true}), "stagger")
	assert_eq(ToonBody.pose_for({"punching": true, "aiming": true}), "punch")
	assert_eq(ToonBody.pose_for({"aiming": true, "carrying": true}), "aim")
	assert_eq(ToonBody.pose_for({"carrying": true, "crouching": true}), "carry")
	assert_eq(ToonBody.pose_for({"crouching": true, "speed": 1.0}), "crouch_walk")
	assert_eq(ToonBody.pose_for({"crouching": true}), "crouch")
	assert_eq(ToonBody.pose_for({"speed": 5.0}), "run")
	assert_eq(ToonBody.pose_for({"speed": 1.5}), "walk")
	assert_eq(ToonBody.pose_for({}), "idle")


func test_every_pose_has_targets_for_every_part() -> void:
	for pose in POSES:
		var tg := ToonBody.pose_targets(pose, 0.5)
		for part: String in ToonBody.PARTS:
			assert_true(tg.has(part), "%s: %s" % [pose, part])
			var p: Dictionary = tg.get(part, {})
			assert_true(p.get("pos", Vector3(NAN, 0, 0)).is_finite(), "%s %s pos" % [pose, part])
			assert_true(p.get("scale", Vector3.ZERO).length() > 0.1, "%s %s scale" % [pose, part])


func _spread(a: Dictionary, b: Dictionary) -> float:
	var d := 0.0
	for part: String in ToonBody.PARTS:
		d += (a[part].pos as Vector3).distance_to(b[part].pos) + (a[part].rot as Vector3).distance_to(b[part].rot) * 0.3
	return d


func test_poses_read_differently() -> void:
	for i in POSES.size():
		for j in range(i + 1, POSES.size()):
			var a := ToonBody.pose_targets(POSES[i], 0.5)
			var b := ToonBody.pose_targets(POSES[j], 0.5)
			assert_gt(_spread(a, b), 0.15, "%s vs %s" % [POSES[i], POSES[j]])


func test_ko_and_tied_lie_down() -> void:
	for pose in ["ko", "tied", "dragged"]:
		assert_lt((ToonBody.pose_targets(pose, 0.3).body.pos as Vector3).y, 0.5, pose)
	assert_gt((ToonBody.pose_targets("idle", 0.3).body.pos as Vector3).y, 0.6)


func test_hands_up_mitts_above_head() -> void:
	var tg := ToonBody.pose_targets("hands_up", 0.2)
	var head_y: float = (tg.head.pos as Vector3).y
	assert_gt((tg.mitt_l.pos as Vector3).y, head_y)
	assert_gt((tg.mitt_r.pos as Vector3).y, head_y)


func test_walk_bobs_aim_holds_still() -> void:
	var a: float = (ToonBody.pose_targets("walk", 0.0).body.pos as Vector3).y
	var b: float = (ToonBody.pose_targets("walk", 0.25).body.pos as Vector3).y
	assert_gt(absf(a - b), 0.01, "walking bobs")
	var c: float = (ToonBody.pose_targets("aim", 0.0).body.pos as Vector3).y
	var d: float = (ToonBody.pose_targets("aim", 0.25).body.pos as Vector3).y
	assert_almost_eq(c, d, 0.02, "aiming holds steady")


func _built() -> ToonBody:
	var b := ToonBody.new()
	b.force_build = true
	add_child_autofree(b)
	return b


func _all(n: Node) -> Array[Node]:
	var out: Array[Node] = [n]
	for c in n.get_children():
		out.append_array(_all(c))
	return out


func test_no_collision() -> void:
	var b := _built()
	assert_true(b.built)
	for n in _all(b):
		assert_false(n is CollisionObject3D or n is CollisionShape3D, str(n))


func test_eyes_hide_when_masked() -> void:
	var b := _built()
	b.set_look({"color": Color.RED}, Color.BLUE, {})
	b.apply_state({"masked": false}, 0.016)
	assert_true(b.eyes_visible())
	b.apply_state({"masked": true}, 0.016)
	assert_false(b.eyes_visible())


func test_apply_state_eases_toward_the_pose() -> void:
	var b := _built()
	for i in 120:
		b.apply_state({"tied": true}, 1.0 / 60.0)
	assert_lt(b.part("body").position.y, 0.5, "lying down after 2 s")


func test_headless_builds_no_meshes() -> void:
	var b := ToonBody.new()
	add_child_autofree(b)
	assert_false(b.built)
	b.apply_state({"speed": 2.0}, 0.016)  # no crash without meshes
	assert_eq(ToonBody.pose_for({"speed": 2.0}), "walk")


func test_a_look_set_before_building_applies_once_built() -> void:
	var b := ToonBody.new()
	b.force_build = true
	b.set_look({"color": Color.RED}, Color.BLUE, {})
	add_child_autofree(b)
	assert_eq(b.body_color(), Color.RED)
	assert_eq(b.belt_color(), Color.BLUE)


func test_juice_returns_to_rest() -> void:
	var b := _built()
	for i in 60:
		b.apply_state({"airborne": true}, 1.0 / 60.0)
	var peak := 0.0
	for i in 6:  # landing, then 0.1 s
		b.apply_state({"airborne": false}, 1.0 / 60.0)
		peak = maxf(peak, absf(b.juice()))
	assert_gt(peak, 0.05, "a landing squash")
	for i in 30:
		b.apply_state({}, 1.0 / 60.0)
	assert_almost_eq(b.juice(), 0.0, 0.01, "settled within 0.5 s")


func test_stars_while_knocked_out_or_staggered() -> void:
	var b := _built()
	b.apply_state({"knocked_out": true}, 0.016)
	assert_true(b.stars_visible())
	b.apply_state({"staggered": true}, 0.016)
	assert_true(b.stars_visible())
	b.apply_state({}, 0.016)
	assert_false(b.stars_visible())
