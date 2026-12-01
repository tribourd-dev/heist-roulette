extends GutTest
## Remote crew wear the cartoon body (#332; replaces #68's mannequin): the
## outfit colour on the body, the player's own colour on the belt, the locker
## mask on the ball head; the pose follows the synced state; our own copy keeps
## its (shadow-only) capsule; body_state() carries what the poses need.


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


func test_our_own_copy_keeps_its_capsule() -> void:
	var p := _fake("1")
	add_child_autofree(p)  # offline: we are the authority of every node
	assert_null(ToonCrew.attach(p), "no cartoon body on the local player")


func test_attach_hides_capsule_bits_and_paints_the_look() -> void:
	var p := _fake()
	p.state = {"masked": false, "outfit_look": {"color": Color(0.2, 0.6, 0.3), "metal": 0.8, "glow": 0.4},
		"mask_look": {"shape": "sphere", "color": Color.RED}}
	add_child_autofree(p)
	var b := ToonCrew.attach(p, true)
	assert_not_null(b)
	await wait_process_frames(2)
	assert_true(b.toon.built)
	for n in ["Body", "ColourBand", "TrimBand", "Head/Mask"]:
		var node := p.get_node(n) as Node3D
		assert_false(node.visible, "%s hidden behind the body" % n)
		assert_true(node.has_meta("crew_body_hidden"), n)
	assert_eq(b.toon.body_color(), Color(0.2, 0.6, 0.3), "outfit colour on the body")
	assert_eq(b.toon.belt_color(), Color(1, 0.4, 0.1), "the player's own colour on the belt")
	assert_false(b.toon.mask_node().visible, "casing: no mask yet")
	assert_true(b.toon.eyes_visible(), "unmasked: eyes")
	assert_true(b.toon.mask_node().mesh is SphereMesh, "the locker mask's shape")
	p.state["masked"] = true
	await wait_process_frames(1)
	assert_true(b.toon.mask_node().visible, "masked up: the mask shows")
	assert_false(b.toon.eyes_visible())


func test_the_pose_follows_the_synced_state() -> void:
	var p := _fake()
	add_child_autofree(p)
	var b := ToonCrew.attach(p, true)
	await wait_process_frames(2)
	for pair in [[{"crouching": true}, "crouch"], [{"tied": true}, "tied"], [{"cuffed": true}, "hands_up"],
			[{"aiming": true}, "aim"], [{"knocked_out": true}, "ko"], [{"carrying": true}, "carry"]]:
		p.state = pair[0]
		await wait_process_frames(2)
		assert_eq(b.toon.current_pose(), pair[1], str(pair[0]))


func test_speed_comes_from_the_copy_moving() -> void:
	var p := _fake()
	add_child_autofree(p)
	var b := ToonCrew.attach(p, true)
	await wait_process_frames(2)
	for i in 30:
		p.global_position.x += 5.5 / 60.0
		await wait_process_frames(1)
	assert_eq(b.toon.current_pose(), "run", "moving 5.5 m/s")


func test_switching_masks_keeps_one() -> void:
	var p := _fake()
	p.state = {"masked": true, "mask_look": Unlocks.get_def("mask_fox").look}
	add_child_autofree(p)
	var b := ToonCrew.attach(p, true)
	await wait_process_frames(2)
	assert_not_null(b.toon.mask_node().get_node_or_null("MaskModel"), "the fox model")
	p.state["mask_look"] = Unlocks.get_def("mask_clown").look
	await wait_process_frames(2)
	assert_eq(b.toon.mask_node().get_child_count(), 1, "one mask model at a time")
	p.state["mask_look"] = {"shape": "box", "color": Color.BLACK}
	await wait_process_frames(2)
	assert_true(b.toon.mask_node().mesh is BoxMesh)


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

	func carried_tool(_p: int) -> String:
		return "drill"


func test_body_state_new_keys() -> void:
	var heist := HeistStub.new()
	heist.add_to_group("heist")
	add_child_autofree(heist)
	var p: Node3D = load("res://scenes/player.tscn").instantiate()
	p.name = "2"
	add_child_autofree(p)
	await wait_process_frames(2)
	var s: Dictionary = p.body_state()
	assert_eq(s.get("holding"), "drill")
	for k in ["dragged", "staggered", "knocked_out", "airborne", "escaped", "punching"]:
		assert_true(s.has(k), k)
		assert_typeof(s[k], TYPE_BOOL, k)
	assert_false(s.knocked_out, "no Punches node: never knocked out")


func test_a_real_remote_player_gets_the_cartoon_body() -> void:
	var heist := HeistStub.new()
	heist.add_to_group("heist")
	add_child_autofree(heist)
	var p: Node3D = load("res://scenes/player.tscn").instantiate()
	p.name = "2"  # offline we are peer 1: this is someone else's copy
	add_child_autofree(p)
	await wait_process_frames(2)
	var b := p.get_node_or_null("ToonCrew") as ToonCrew
	assert_not_null(b, "remote copies get a cartoon body")
	assert_null(p.get_node_or_null("CrewBody"), "no mannequin any more")


func test_airborne_comes_from_the_copy_moving_up_or_down() -> void:
	var p := _fake()
	add_child_autofree(p)
	var b := ToonCrew.attach(p, true)
	await wait_process_frames(2)
	for i in 10:
		await wait_process_frames(1)
	assert_false(b.airborne(), "standing still: on the floor (a remote copy never calls move_and_slide)")
	for i in 10:
		p.global_position.y += 0.08
		await wait_process_frames(1)
	assert_true(b.airborne(), "rising: a jump")
