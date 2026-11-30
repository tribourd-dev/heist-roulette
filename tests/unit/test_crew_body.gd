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
	p.state = {"masked": false, "outfit_color": Color(0.2, 0.6, 0.3), "mask_look": {"shape": "sphere", "color": Color.RED}}
	add_child_autofree(p)
	var b := CrewBody.attach(p, true)
	assert_not_null(b)
	await wait_process_frames(2)
	assert_true(b.is_built(), "the mannequin is built")
	for n in ["Body", "ColourBand", "TrimBand", "Head/Mask"]:
		assert_false((p.get_node(n) as Node3D).visible, "%s hidden behind the body" % n)
	assert_eq(b.npc.tint, Color(0.2, 0.6, 0.3), "outfit colour on the body")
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
