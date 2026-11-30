extends GutTest
## Crew characters (#68): remote players are the rigged mannequin in their
## outfit colour, their own colour on the joints and their mask on the head;
## the pose follows the synced state; our own copy keeps its capsule.


## Stands in for a remote player copy: the capsule parts and body_state().
class FakePlayer:
	extends CharacterBody3D
	var state := {}

	func body_state() -> Dictionary:
		return state

	static func color_for_peer(_id: int) -> Color:
		return Color(1, 0.4, 0.1)


func _fake(peer_name := "2") -> FakePlayer:
	var p := FakePlayer.new()
	p.name = peer_name
	for n in ["Body", "ColourBand", "TrimBand"]:
		var m := MeshInstance3D.new()
		m.name = n
		p.add_child(m)
	var head := Node3D.new()
	head.name = "Head"
	p.add_child(head)
	var mask := MeshInstance3D.new()
	mask.name = "Mask"
	head.add_child(mask)
	return p


func test_pose_follows_the_synced_state() -> void:
	assert_eq(CrewBody.pose_for({}), "", "free: walk/run/idle by speed")
	assert_eq(CrewBody.pose_for({"tied": true, "cuffed": true}), "tied", "tied wins")
	assert_eq(CrewBody.pose_for({"cuffed": true}), "hands_up")
	assert_eq(CrewBody.pose_for({"held": true}), "hands_up", "grabbed")
	assert_eq(CrewBody.pose_for({"aiming": true}), "aim")
	assert_eq(CrewBody.pose_for({"aiming": true, "held": true}), "hands_up", "restraint beats aim")
	assert_eq(CrewBody.pose_for({"aiming": true, "crouching": true}), "", "crouched aimers stay crouched")
	assert_eq(CrewBody.pose_for({"aiming": true, "moving": true}), "", "no frozen aim pose sliding along")
	assert_eq(CrewBody.stance_for({"crouching": true, "carrying": true}), "crouch")
	assert_eq(CrewBody.stance_for({"carrying": true}), "carry")
	assert_eq(CrewBody.stance_for({}), "stand")
	for pose in ["tied", "hands_up", "aim"]:
		assert_true(NpcBody.library().has_animation(NpcBody.clip_for(pose)), "%s has a clip" % pose)
	for stance: String in CrewBody.STANCES:
		for clip: String in CrewBody.STANCES[stance]:
			assert_true(NpcBody.library().has_animation(clip), "%s clip %s exists" % [stance, clip])


func test_our_own_copy_keeps_its_capsule() -> void:
	var p := _fake("1")
	add_child_autofree(p)  # offline: we are the authority of every node
	assert_null(CrewBody.attach(p), "no crew body on the local player")


func test_a_remote_copy_gets_the_crew_body() -> void:
	var p := _fake()
	p.state = {"masked": false, "outfit_look": {"color": Color(0.2, 0.6, 0.3), "metal": 0.8, "glow": 0.4}, "mask_look": {"shape": "sphere", "color": Color.RED}}
	add_child_autofree(p)
	var b := CrewBody.attach(p, true)
	assert_not_null(b)
	await wait_process_frames(2)
	assert_true(b.is_built(), "the mannequin is built")
	for n in ["Body", "ColourBand", "TrimBand", "Head/Mask"]:
		assert_false((p.get_node(n) as Node3D).visible, "%s hidden behind the body" % n)
	assert_eq(b.npc.tint, Color(0.2, 0.6, 0.3), "outfit colour on the body")
	assert_eq(b.npc.metal, 0.8, "the outfit's shine")
	assert_eq(b.npc.glow, 0.4, "the outfit's glow")
	assert_almost_eq(b.mask_node().rotation.y, PI, 0.001, "mask details (eyes, nose) face forward on the head")
	assert_eq(b.npc.trim, Color(1, 0.4, 0.1), "the player's own colour on the joints")
	assert_not_null(b.mask_node(), "mask on the head bone")
	assert_false(b.mask_node().visible, "casing: no mask yet")
	assert_true(b.mask_node().mesh is SphereMesh, "the locker mask's shape")
	p.state["masked"] = true
	await wait_process_frames(1)
	assert_true(b.mask_node().visible, "masked up: the mask shows")


func test_the_body_plays_the_state_clips() -> void:
	var p := _fake()
	add_child_autofree(p)
	var b := CrewBody.attach(p, true)
	await wait_process_frames(2)
	p.state = {"crouching": true}
	await wait_process_frames(2)
	assert_eq(b.npc.current_clip(), "Crouch_Idle", "crouched and still")
	p.state = {"tied": true}
	await wait_process_frames(2)
	assert_string_starts_with(b.npc.current_clip(), "LayToIdle", "tied: face down")
	p.state = {"cuffed": true}
	await wait_process_frames(2)
	assert_eq(b.npc.current_clip(), "Pistol_Aim_Up", "caught: hands up")
	p.state = {"aiming": true}
	await wait_process_frames(2)
	assert_eq(b.npc.current_clip(), "Pistol_Aim_Neutral", "aiming down sights")


## Stands in for heist.gd on a real player copy: the state body_state() reads.
class HeistStub:
	extends Node
	var unmasked := false

	func is_unmasked(_p: int) -> bool:
		return unmasked

	func is_cuffed(_p: int) -> bool:
		return false

	func carried_bag(_p: int):
		return null

	func carried_item(_p: int):
		return null


func test_a_real_remote_player_keeps_the_capsule_parts_hidden() -> void:
	# The real player.tscn (not a stand-in): its own _process and cosmetics must
	# not bring the box mask or the trim band back over the crew body.
	var heist := HeistStub.new()
	heist.add_to_group("heist")
	add_child_autofree(heist)
	var p: Node3D = load("res://scenes/player.tscn").instantiate()
	p.name = "2"  # offline we are peer 1: this is someone else's copy
	add_child_autofree(p)
	await wait_process_frames(2)
	var b := p.get_node_or_null("CrewBody") as CrewBody
	assert_not_null(b, "remote copies get a crew body")
	if b == null:
		return
	# Headless builds no model; hide the capsule as a built body would.
	b.npc.force_build = true
	b.call("_hide_capsule")
	p.public_profile = {"rank": 3, "mask": "mask_clown", "outfit": "outfit_gold_trim"}
	p.call("_apply_cosmetics")
	await wait_process_frames(3)
	assert_false((p.get_node("Head/Mask") as Node3D).visible, "no second (box) mask while masked")
	assert_false((p.get_node("TrimBand") as Node3D).visible, "no floating trim band for gold trim")
	assert_false((p.get_node("Body") as Node3D).visible, "the capsule stays hidden")
	heist.unmasked = true
	await wait_process_frames(2)
	assert_false((p.get_node("Head/Mask") as Node3D).visible, "still hidden while casing")


func test_a_generated_mask_is_centred_on_the_head() -> void:
	var p := _fake()
	p.state = {"masked": true, "mask_look": Unlocks.get_def("mask_fox").look}
	add_child_autofree(p)
	var b := CrewBody.attach(p, true)
	await wait_process_frames(2)
	assert_not_null(b.mask_node().get_node_or_null("MaskModel"), "the fox model, not the prism")
	assert_eq(b.mask_node().position, CrewBody.MODEL_MASK_OFFSET, "full-head masks sit on the head, not the face")


func test_switching_masks_on_a_crew_body() -> void:
	var p := _fake()
	p.state = {"masked": true, "mask_look": Unlocks.get_def("mask_fox").look}
	add_child_autofree(p)
	var b := CrewBody.attach(p, true)
	await wait_process_frames(2)
	p.state["mask_look"] = Unlocks.get_def("mask_clown").look
	await wait_process_frames(2)
	assert_eq(b.mask_node().get_child_count(), 1, "one mask model at a time")
	assert_eq(b.mask_node().position, CrewBody.MODEL_MASK_OFFSET)
	p.state["mask_look"] = {"shape": "box", "color": Color.BLACK}  # no model: the shape
	await wait_process_frames(2)
	assert_true(b.mask_node().mesh is BoxMesh)
	assert_eq(b.mask_node().position, CrewBody.MASK_OFFSET, "a shape sits on the face again")
