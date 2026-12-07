extends GutTest
## PhysBody and LimpBody (#409): a host-simulated sack that syncs one transform.
## Pushed, it flies the way it was pushed and settles on the floor; it only
## collides with the world, props and other bodies; at rest for 2 s it freezes
## until something shoves it; carried, it's held in front of the carrier (the pick-up spec).

const NetUtilScript := preload("res://scripts/net_util.gd")

var _floor: StaticBody3D


func before_each() -> void:
	_floor = StaticBody3D.new()
	_floor.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	shape.position.y = -0.5  # the top at y = 0
	_floor.add_child(shape)
	add_child_autofree(_floor)


func _spawn_body(at: Vector3) -> LimpBody:
	var b := LimpBody.new()
	b.position = at
	add_child_autofree(b)
	return b


func test_a_pushed_body_flies_and_comes_to_rest_on_the_floor() -> void:
	var b := _spawn_body(Vector3(0, 1, 0))
	b.push(Vector3(6, 3, 0) * b.mass)
	await wait_physics_frames(10)
	assert_gt(b.global_position.x, 0.3, "it flew the way it was pushed")
	await wait_seconds(3.0)
	assert_true(b.at_rest(), "it settles (v %s, w %s)" % [b.linear_velocity, b.angular_velocity])
	assert_almost_eq(b.rest_point().y, 0.0, 0.05, "on the floor")


func test_layers_world_props_and_bodies_only() -> void:
	var b := _spawn_body(Vector3.ZERO)
	assert_eq(b.collision_layer, 64)
	assert_eq(b.collision_mask, 1 | 16 | 64)
	assert_eq(b.collision_mask & (2 | 8), 0, "players and NPCs walk through it")


func test_it_freezes_after_two_seconds_at_rest_and_wakes_when_shoved() -> void:
	var b := _spawn_body(Vector3(0, 0.4, 0))
	await wait_seconds(3.0)
	assert_true(b.freeze, "asleep: no physics cost")
	assert_true(b.asleep, "synced: clients stop interpolating")
	var sync: MultiplayerSynchronizer = b.get_node("Sync")
	assert_almost_eq(sync.replication_interval, NetUtilScript.REST_EVERY, 0.0001, "asleep: sent once a second, not 30 times")
	b.push(Vector3(2, 0, 0) * b.mass)
	assert_false(b.freeze, "a shove wakes it")
	await wait_physics_frames(3)
	assert_gt(b.linear_velocity.x, 0.5, "and it moves")
	assert_almost_eq(sync.replication_interval, NetUtilScript.MOVE_EVERY, 0.0001, "moving: back to 30 a second")


func test_the_synced_state_follows_the_body() -> void:
	var b := _spawn_body(Vector3(0, 1, 0))
	b.push(Vector3(0, 0, -4) * b.mass)
	await wait_physics_frames(6)
	# Published each tick before the step: at most one tick behind.
	assert_almost_eq(b.net_position, b.global_position, Vector3.ONE * 0.1)
	assert_gt(b.net_position.distance_to(Vector3(0, 1, 0)), 0.2, "it moved, and so did the synced copy")
	assert_true(b.has_node("Sync"), "one synchronizer carries it")


func test_a_hard_landing_is_one_impact() -> void:
	var b := _spawn_body(Vector3(0, 2.5, 0))
	var hits: Array = []
	b.impact.connect(func(speed: float, _at: Vector3) -> void: hits.append(speed))
	await wait_seconds(1.5)
	assert_eq(hits.size(), 1, "one thud for one landing")
	if hits.size() > 0:
		assert_gt(float(hits[0]), PhysBody.IMPACT_SPEED)


func test_carried_it_is_held_in_front_frozen() -> void:
	var b := _spawn_body(Vector3(0, 0.4, 0))
	var carrier := Node3D.new()
	add_child_autofree(carrier)
	carrier.global_position = Vector3(3, 0, 3)
	var fake := _FakeHeist.new()
	fake.players[7] = carrier
	add_child_autofree(fake)
	b.heist = fake
	b.set_carried(7)
	await wait_physics_frames(2)
	assert_true(b.freeze, "frozen while carried")
	assert_almost_eq(Vector2(b.global_position.x, b.global_position.z), Vector2(3, 3 - LimpBody.CARRY_AHEAD),
		Vector2.ONE * 0.05, "in front of them (they face -z)")
	assert_between(b.global_position.y, 0.6, 1.4, "at chest height, in their arms")
	b.set_carried(0)
	assert_false(b.freeze, "put down: simulated again")


func test_out_of_bounds_goes_back() -> void:
	var b := _spawn_body(Vector3(2, 0.4, 0))
	await wait_seconds(1.0)  # at rest: that's where it goes back to
	var lay := b.global_position
	b.global_position = Vector3(2, PhysBody.FLOOR_Y_MIN - 1.0, 0)
	await wait_physics_frames(2)
	assert_almost_eq(b.global_position, lay, Vector3.ONE * 0.1, "back where it last lay")


func test_asleep_after_two_seconds() -> void:
	assert_false(PhysBody.is_asleep_after(1.9))
	assert_true(PhysBody.is_asleep_after(2.0))


class _FakeHeist extends Node:
	var players := {}

	func get_player(id: int) -> Node3D:
		return players.get(id)
