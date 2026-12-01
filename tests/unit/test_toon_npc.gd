extends GutTest
## Cartoon NPCs (#333; spec docs/superpowers/specs/2026-12-01-cartoon-crew-punch-design.md,
## Step 2): guards, police, staff and civilians on the ToonBody kit. Role looks,
## every NpcBody pose rebuilt procedurally (and readable), the temperament
## tells (#276) still their own, and the same API the NPC scripts used.

## Every pose the NPC scripts ask for (guard, civilian, teller pose_for and
## Civilian.ACTIVITIES), plus the roles' idles.
const GuardScript := preload("res://scripts/gameplay/guard.gd")
const NPC_POSES: Array[String] = ["tied", "hands_up", "out", "talk", "work", "shocked", "cower", "phone",
	"coffee", "no", "arms_folded", "lean", "interact"]


func _npc(role: String, who := "Npc1", color := Color(0.6, 0.3, 0.3)) -> ToonNpc:
	var b := ToonNpc.for_role(role, who, color)
	b.force_build = true
	add_child_autofree(b)
	return b


func test_every_npc_pose_has_a_toon_pose() -> void:
	for p in NPC_POSES:
		var tp := ToonNpc.toon_pose(p)
		assert_ne(tp, "", p)
		assert_true(tp in ToonBody.POSE_NAMES, p)
	assert_eq(ToonNpc.toon_pose("out"), "ko", "out cold: the crew's knock-out pose")


func test_npc_poses_read_differently() -> void:
	var names: Array[String] = []
	for p in NPC_POSES:
		var tp := ToonNpc.toon_pose(p)
		if not tp in names:
			names.append(tp)
	names.append_array(["torch", "pistol", "idle", "walk", "run"] as Array[String])
	for i in names.size():
		for j in range(i + 1, names.size()):
			var a := ToonBody.pose_targets(names[i], 0.5)
			var b := ToonBody.pose_targets(names[j], 0.5)
			var d := 0.0
			for part: String in ToonBody.PARTS:
				d += (a[part].pos as Vector3).distance_to(b[part].pos) + (a[part].rot as Vector3).distance_to(b[part].rot) * 0.3
			assert_gt(d, 0.15, "%s vs %s" % [names[i], names[j]])


func test_temperament_tells_stay_their_own() -> void:
	# Each temperament's idle poses map to toon poses no other temperament's map to.
	var owner := {}
	for t: String in Civilian.TEMPERAMENTS:
		for a: String in Civilian.ACTIVITIES[t]:
			var tp := ToonNpc.toon_pose(a) if a != "" else "idle"
			assert_false(owner.has(tp) and owner[tp] != t, "%s's %s is also %s's" % [t, tp, owner.get(tp, "")])
			owner[tp] = t


func test_roles_idle_their_own_way() -> void:
	var g := _npc("guard")
	var p := _npc("police")
	var c := _npc("civilian")
	g.set_pose("")
	p.set_pose("")
	c.set_pose("")
	for i in 3:
		await wait_process_frames(1)
	assert_eq(g.current_clip(), "torch", "a guard stands with his torch")
	assert_eq(p.current_clip(), "pistol", "an officer with his pistol")
	assert_eq(c.current_clip(), "idle")


func test_set_pose_and_motion() -> void:
	var c := _npc("civilian")
	c.set_pose("out")
	await wait_process_frames(2)
	assert_eq(c.current_clip(), "ko")
	assert_eq(c.get_pose(), "out", "get_pose returns what the script set")
	c.set_pose("")
	for i in 30:
		c.global_position.x += 1.6 / 60.0
		await wait_process_frames(1)
	assert_eq(c.current_clip(), "walk", "walking pace")
	assert_gt(c.speed, 0.8)


func test_role_looks() -> void:
	var g := _npc("guard")
	assert_true(g.has_cap(), "guards wear a cap")
	assert_not_null(g.find_child("Torch", true, false), "and carry a torch")
	assert_almost_eq(g.body_color().b, 0.38, 0.05, "navy")
	var p := _npc("police")
	assert_true(p.has_cap())
	assert_almost_eq(p.belt_color().r, 0.95, 0.05, "a yellow belt")
	var s := _npc("staff", "Teller", Color(0.2, 0.3, 0.7))
	assert_not_null(s.find_child("Badge", true, false), "staff wear a name badge")
	assert_false(s.has_cap())


func test_civilians_vary() -> void:
	var looks := {}
	var heights := {}
	for i in 12:
		var c := _npc("civilian", "Customer%d" % i)
		looks[c.accessory()] = true
		heights[snappedf(c.scale.y, 0.01)] = true
	assert_gt(looks.size(), 2, "hats, hair and bare heads")
	assert_gt(heights.size(), 3, "people are different heights")


func test_same_name_same_look() -> void:
	var a := _npc("civilian", "Customer3")
	var b := _npc("civilian", "Customer3")
	assert_eq(a.accessory(), b.accessory(), "every peer builds the same person")
	assert_eq(a.scale, b.scale)


func test_headless_builds_nothing_but_still_poses() -> void:
	var b := ToonNpc.for_role("guard", "G")
	add_child_autofree(b)
	assert_false(b.is_built(), "headless: the capsule stays")
	b.set_pose("tied")
	await wait_process_frames(2)
	assert_eq(b.current_clip(), "tied")


func test_no_collision() -> void:
	var g := _npc("guard")
	for n in g.find_children("*", "", true, false):
		assert_false(n is CollisionObject3D or n is CollisionShape3D, str(n))


func test_npcs_walk_and_run_at_their_own_speeds() -> void:
	var pose_at := func(spd: float) -> String: return ToonBody.pose_for({"npc_pose": "", "speed": spd, "run_at": ToonNpc.NPC_RUN_AT})
	assert_eq(pose_at.call(Civilian.WALK_SPEED), "walk", "a wandering civilian walks")
	assert_eq(pose_at.call(Civilian.RUN_SPEED), "run", "a civilian running for help runs (4 m/s)")
	assert_eq(pose_at.call(GuardScript.WALK_SPEED), "walk", "a patrolling guard walks")
	assert_eq(pose_at.call(GuardScript.INVESTIGATE_SPEED), "run", "a guard going to look hurries")
	assert_eq(pose_at.call(GuardScript.CHASE_SPEED), "run", "a chasing guard runs")


func test_every_npc_pose_is_a_known_toon_pose() -> void:
	for p in NPC_POSES:
		assert_true(ToonNpc.toon_pose(p) in ToonBody.POSE_NAMES, p)


func test_npcs_wear_no_mask() -> void:
	var c := _npc("civilian")
	assert_null(c.mask_node(), "no hidden locker mask built for an NPC")


func test_a_knocked_out_npc_squashes() -> void:
	var g := _npc("guard")
	await wait_process_frames(2)
	g.set_pose("out")
	var peak := 0.0
	for i in 8:
		await wait_process_frames(1)
		peak = maxf(peak, absf(g.juice()))
	assert_gt(peak, 0.03, "hit: a squash, like the crew")
