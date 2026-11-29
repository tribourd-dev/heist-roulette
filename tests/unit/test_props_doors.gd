extends GutTest
## Physics props and swinging doors (#229, audit P7): bumping a prop while
## walking knocks it over with a clatter guards within 5 m investigate (not
## through walls, not at 8 m); crouched you slip past; doors swing on a hinge.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	var gait := 0
	func respawn(pos: Vector3) -> void:
		global_position = pos


var heist
var me: FakePlayer
var prop: Prop


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	me.global_position = Vector3(20, 0, 20)
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()  # masked: guards care
	for g in heist._guards:
		g.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(14, 0, -20)
		g.waypoints.clear()
	var props: Array = heist.get_tree().get_nodes_in_group("props")
	assert_gt(props.size(), 0, "the bank has props")
	prop = props[0]
	await wait_physics_frames(2)


func test_bumping_rule() -> void:
	assert_true(Prop.bumps(0.6, Footsteps.GAIT_WALK))
	assert_true(Prop.bumps(0.6, Footsteps.GAIT_SPRINT))
	assert_false(Prop.bumps(0.6, Footsteps.GAIT_STILL), "crouched or standing still: careful")
	assert_false(Prop.bumps(1.5, Footsteps.GAIT_SPRINT), "not touching it")


func test_walking_into_a_prop_knocks_it_over() -> void:
	me.global_position = prop.global_position + Vector3(0.6, 0, 0)
	me.gait = Footsteps.GAIT_WALK
	watch_signals(heist)
	prop._physics_process(0.016)
	assert_true(prop.knocked)
	assert_eq(prop.knocked_by, multiplayer.get_unique_id())
	assert_signal_emitted(heist, "heist_event")


func test_crouching_past_a_prop_is_quiet() -> void:
	me.global_position = prop.global_position + Vector3(0.6, 0, 0)
	me.gait = Footsteps.GAIT_STILL  # crouched (or standing still)
	prop._physics_process(0.016)
	assert_false(prop.knocked)


func test_the_clatter_draws_guards_within_5m_only() -> void:
	var near: Node3D = heist._guards[0]
	var far: Node3D = heist._guards[1]
	near.global_position = prop.global_position + Vector3(0, 0, 4)
	far.global_position = prop.global_position + Vector3(0, 0, -8)
	await wait_physics_frames(1)
	var line_of_sound := PhysicsRayQueryParameters3D.create(prop.global_position + Vector3.UP, near.global_position + Vector3.UP, 1)
	line_of_sound.exclude = [prop.get_rid()]
	if not heist.get_world_3d().direct_space_state.intersect_ray(line_of_sound).is_empty():
		pending("a wall between the prop and the test spot")
		return
	prop.knock(1)
	assert_true(near.is_investigating(), "4 m away: comes to look")
	assert_false(far.is_investigating(), "8 m away: doesn't hear it")


func test_knocked_props_are_walk_over_and_stand_back_up() -> void:
	prop.knock(1)
	prop._process(1.0)
	assert_eq(prop.collision_layer, 0, "flat on the floor: walk over it")
	heist.reset_state()
	prop._process(0.016)
	assert_false(prop.knocked, "Play again stands it up")
	assert_eq(prop.collision_layer, 1)


func test_nothing_happens_outside_a_heist() -> void:
	heist.reset_state()  # staging
	prop.knock(1)
	assert_false(prop.knocked)


func test_door_swings_round_its_hinge() -> void:
	var size := Vector3(1.8, 3, 0.25)
	var shut := DoorSwing.swing(size, 0.0)
	assert_true(shut.is_equal_approx(Transform3D.IDENTITY), "shut: where it was built")
	var open := DoorSwing.swing(size, DoorSwing.angle_for(1.0))
	var hinge := DoorSwing.hinge(size)
	assert_true((open * hinge).is_equal_approx(hinge), "the hinge stays put")
	var far_edge := Vector3(size.x / 2.0, 0, 0)
	assert_gt((open * far_edge).distance_to(far_edge), 1.5, "the free edge swings well clear")
	assert_almost_eq(DoorSwing.angle_for(1.0), DoorSwing.OPEN_ANGLE, 0.001)
	assert_gt(DoorSwing.angle_for(0.5), DoorSwing.OPEN_ANGLE * 0.5, "a shove: fast at first")


func test_office_door_swings_open_instead_of_vanishing() -> void:
	var door: Node3D = heist.level.obstacles.office_door
	heist.office_door_open = true
	for i in 40:
		heist._process(0.02)
	assert_true(door.visible, "still there, swung open")
	assert_eq(door.collision_layer, 0, "and walk-through, as before")
	var mesh: MeshInstance3D = null
	for c in door.get_children():
		if c is MeshInstance3D:
			mesh = c
	assert_gt(absf(mesh.transform.basis.get_euler().y), 1.4, "turned about 90 degrees")
