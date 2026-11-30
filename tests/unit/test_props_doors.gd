extends GutTest
## Physics props and swinging doors (#229, audit P7): bumping a prop while
## walking knocks it over with a clatter guards within 5 m investigate (not
## through walls, not at 8 m); crouched you slip past; doors swing on a hinge.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	var gait := 0
	var net_position := Vector3.ZERO
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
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
	prop = heist.level.find_child("BinHall", true, false)
	assert_not_null(prop, "the bank has its props")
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


func _clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a + Vector3.UP, b + Vector3.UP, DoorSwing.SIGHT_MASK)
	return heist.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func test_the_clatter_draws_guards_within_5m_only() -> void:
	var near: Node3D = heist._guards[0]
	var far: Node3D = heist._guards[1]
	# Along the open hall, so distance decides, not a wall.
	near.global_position = prop.global_position + Vector3(-4, -0.4, 0)
	far.global_position = prop.global_position + Vector3(-8, -0.4, 0)
	await wait_physics_frames(1)
	assert_true(_clear(prop.global_position, near.global_position), "test spot: nothing between")
	assert_true(_clear(prop.global_position, far.global_position), "test spot: nothing between")
	prop.knock(1)
	assert_true(near.is_investigating(), "4 m away: comes to look")
	assert_false(far.is_investigating(), "8 m away: doesn't hear it")


func test_a_customer_knocking_one_over_draws_nobody() -> void:
	var near: Node3D = heist._guards[0]
	near.global_position = prop.global_position + Vector3(-3, -0.4, 0)
	heist.unmasked_ids = PackedInt32Array([multiplayer.get_unique_id()])  # casing, unmasked, in public
	me.global_position = prop.global_position + Vector3(0.6, 0, 0)
	me.gait = Footsteps.GAIT_WALK
	prop._physics_process(0.016)
	assert_true(prop.knocked, "it still falls over")
	assert_false(near.is_investigating(), "but nobody minds a clumsy customer")


func test_a_remote_players_bump_counts_from_their_own_position() -> void:
	# The host sees them 100 ms late (still 1.2 m off), but they report being at the prop.
	me.global_position = prop.global_position + Vector3(1.2, 0, 0)
	me.net_position = prop.global_position + Vector3(0.65, 0, 0)
	me.gait = Footsteps.GAIT_WALK
	prop._physics_process(0.016)
	assert_true(prop.knocked)


func test_walking_into_it_still_counts_just_after_stopping_dead() -> void:
	me.global_position = prop.global_position + Vector3(2.0, 0, 0)
	me.gait = Footsteps.GAIT_WALK
	prop._physics_process(0.016)  # walking, not there yet
	me.global_position = prop.global_position + Vector3(0.65, 0, 0)
	me.gait = Footsteps.GAIT_STILL  # stopped dead against it
	prop._physics_process(0.016)
	assert_true(prop.knocked)


func test_npcs_walk_through_props() -> void:
	assert_eq(prop.collision_layer, Prop.LAYER)
	assert_eq(heist._guards[0].collision_mask & Prop.LAYER, 0, "guards can't snag on one")


func test_knocked_props_are_walk_over_and_stand_back_up() -> void:
	prop.knock(1)
	prop._process(1.0)
	assert_eq(prop.collision_layer, 0, "flat on the floor: walk over it")
	heist.reset_state()
	prop._process(0.016)
	assert_false(prop.knocked, "Play again stands it up")
	assert_eq(prop.collision_layer, Prop.LAYER)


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
	assert_eq(door.collision_layer, DoorSwing.SIGHT_LAYER, "walk-through, as before, but you can hide behind it")
	assert_eq(door.collision_layer & 1, 0, "not solid for movement")
	var mesh: MeshInstance3D = null
	for c in door.get_children():
		if c is MeshInstance3D:
			mesh = c
	assert_gt(absf(mesh.transform.basis.get_euler().y), 1.4, "turned about 90 degrees")


func test_the_vault_doors_trim_swings_with_it() -> void:
	var door: Node3D = heist.level.obstacles.vault
	heist.vault_open = true
	for i in 40:
		heist._process(0.02)
	var meshes := 0
	for c in door.get_children():
		if c is MeshInstance3D:
			meshes += 1
			assert_gt(absf(c.transform.basis.get_euler().y), 1.4, "every part of the door turned")
	assert_gt(meshes, 1, "the door and its gold trim")


func test_gates_swing_open_too() -> void:
	var gate := ChainedGate.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(1.2, 2.5, 0.15)
	gate.add_child(shape)
	var mesh := MeshInstance3D.new()
	gate.add_child(mesh)
	add_child_autofree(gate)
	gate.open = true
	for i in 40:
		gate._process(0.02)
	assert_true(mesh.visible, "swung, not vanished")
	assert_gt(absf(mesh.transform.basis.get_euler().y), 1.4)
	assert_eq(gate.collision_layer, 0, "chain-link: walk-through and see-through")
