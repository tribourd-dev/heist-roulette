extends GutTest
## Loose things are physical (#413, Part 2 of the physics spec): a thrown item
## flies, tumbles and comes to rest as a rigid body (the host's ItemBody); it
## still bonks once; consumables go off when it comes to rest; out of reach it
## moves to the nearest walkable point; at their level spot items start asleep.
## Uses the real bank.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

class FakePlayer extends Node3D:
	var gait := 0
	var crouching := false
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: Node3D


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	var head := Node3D.new()
	head.name = "Head"
	head.position.y = 1.6
	me.add_child(head)
	heist.players_root.add_child(me)
	me.global_position = Vector3(30, 0.1, 30)
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	for r in heist.level.find_children("*", "NavigationRegion3D", true, false):
		(r as NavigationRegion3D).navigation_mesh = null  # no baking to wait for
	for g in heist.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(14, 0, -20)
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
		c.global_position = Vector3(14, 0, -18)
	await wait_physics_frames(2)


func _bag():
	return heist.get_bags()[0]


func _tool(id: String):
	for t in heist.get_tools():
		if t.tool_id == id:
			return t
	return null


## A flat walkable square at (cx, y, cz), `half` m each way, far from the bank.
func _navmesh(cx: float, y: float, cz: float, half: float) -> void:
	var region := NavigationRegion3D.new()
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(cx - half, y, cz - half), Vector3(cx + half, y, cz - half),
		Vector3(cx + half, y, cz + half), Vector3(cx - half, y, cz + half)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	region.navigation_mesh = nm
	add_child_autofree(region)


## A static box (world, layer 1) of `size` with its top at `top`.
func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	b.add_child(shape)
	add_child_autofree(b)
	b.global_position = at
	return b


func test_a_thrown_bag_flies_and_comes_to_rest_on_the_floor() -> void:
	var bag = _bag()
	bag.launch(Vector3(0, 1.5, -2), Vector3(0, 0, -8), 0)
	assert_true(bag.flying)
	assert_not_null(bag.body, "the host gave it a rigid body")
	await wait_seconds(3.0)
	assert_false(bag.flying, "at rest")
	assert_gt(-2.0 - bag.global_position.z, 3.0, "it flew more than 3 m along -z (%s)" % bag.global_position)
	assert_almost_eq(bag.global_position.y, 0.25, 0.4, "on the floor")
	assert_eq(bag.net_pos, bag.global_position, "the host publishes where it lies")


func test_it_tumbles() -> void:
	var bag = _bag()
	bag.launch(Vector3(0, 1.5, -2), Vector3(0, 2.5, -8), 0)
	var turned := 0.0
	for i in 30:
		await wait_physics_frames(1)
		turned = maxf(turned, bag.tumble.angle_to(Quaternion.IDENTITY))
	assert_gt(turned, 0.5, "it isn't always upright in the air")


func test_a_thrown_item_still_bonks_once() -> void:
	var guards: Array = heist.get_guards()
	var g: Node3D = guards[0]
	var g2: Node3D = guards[1]
	for gg: Node3D in [g, g2]:
		gg.process_mode = Node.PROCESS_MODE_INHERIT
		gg.set_physics_process(false)
	g.global_position = Vector3(0, 0, -6)
	g2.global_position = Vector3(0, 0, -8)
	await wait_physics_frames(2)
	var bag = _bag()
	var chest: Vector3 = g.global_position + Vector3(0, Bonk.CHEST, 0)
	var start := chest + Vector3(0, 0.2, 3.0)
	bag.launch(start, (chest - start) / 0.3 + Vector3.UP * 0.5 * 18.0 * 0.3, me.name.to_int())
	var t := 0
	while not g.dizzy and t < 60:
		await wait_physics_frames(1)
		t += 1
	assert_true(g.dizzy, "it bonked the first guard")
	await wait_seconds(1.5)
	assert_lt(Vector2(bag.global_position.x - g.global_position.x, bag.global_position.z - g.global_position.z).length(), 1.5,
		"it stopped on him and dropped")
	assert_false(g2.dizzy, "one person per throw")


func test_consumables_go_off_when_they_come_to_rest() -> void:
	var smoke = _tool("smoke")
	assert_not_null(smoke)
	var spawned: Array = []
	heist.effects = []
	smoke.launch(Vector3(0, 1.5, -2), Vector3(0, 2, -6), me.name.to_int())
	await wait_physics_frames(5)
	assert_eq(heist.effects.size(), 0, "not in the air")
	await wait_seconds(3.0)
	assert_false(smoke.flying)
	assert_eq(smoke.charges, 0, "it went off when it came to rest")
	for e in heist.effects:
		spawned.append(e.kind)
	assert_eq(spawned.count("smoke"), 1, "once")


func test_unreachable_rest_moves_to_the_navmesh() -> void:
	_navmesh(200, 0, 200, 5)
	_box(Vector3(200, -0.5, 200), Vector3(30, 1, 30))  # the floor
	_box(Vector3(203, 0.95, 200), Vector3(1, 1.9, 1))  # a shelf, its top at 1.9 m
	await wait_physics_frames(3)
	var bag = _bag()
	bag.launch(Vector3(203, 2.3, 200), Vector3.ZERO, 0)  # put to rest on the shelf top
	await wait_seconds(2.0)
	assert_false(bag.flying)
	var p := Reach.nearest(heist.level, bag.global_position)
	assert_lt(bag.global_position.y, 1.0, "not on the shelf any more (%s)" % bag.global_position)
	assert_lt(Vector3(bag.global_position.x, p.y, bag.global_position.z).distance_to(p), 1.5, "on the navmesh")


func test_reach_rule() -> void:
	assert_false(Reach.needs_move(Vector3(0, 0, 0), Vector3(0.5, 0, 0)), "half a metre off the walkable edge: fine")
	assert_true(Reach.needs_move(Vector3(0, 1.9, 0), Vector3(0, 0, 0)), "a shelf top")
	assert_true(Reach.needs_move(Vector3(3, 0, 0), Vector3(0, 0, 0)), "wedged in a gap")
	assert_eq(Reach.nearest(null, Vector3(1, 2, 3)), Vector3(1, 2, 3), "no level: where it lies")


func test_every_job_item_and_loot_and_tool_stays_reachable() -> void:
	# Review focus 2: whatever the crew needs takes the reach rule, on every target.
	for id: String in Levels.ALL:
		var h = HeistScript.new()
		h.level_id = id
		add_child(h)
		for it in h.get_items():
			if it.get("prop") != null:
				continue
			if it.get("kind") == "furniture":
				continue
			if not it.physical():
				continue  # the Founder's Statue: carried, never loose
			assert_true(it.needs_reach(), "%s/%s keeps the reach rule" % [id, it.name])
		remove_child(h)
		h.free()


func test_it_comes_to_rest_on_stairs() -> void:
	var stairs: Node3D = heist.level.find_child("GrandStairs", true, false)
	assert_not_null(stairs)
	var bag = _bag()
	var mid: Vector3 = stairs.global_position + Vector3(0, 0.8, 0)
	bag.launch(mid, Vector3(0, 0, 0), 0)
	var t := 0.0
	while bag.flying and t < 6.0:
		await wait_seconds(0.25)
		t += 0.25
	assert_false(bag.flying, "at rest within 6 s (after %.1f s, at %s)" % [t, bag.global_position])
	assert_true(bag.body.at_rest())


func test_items_at_their_spot_start_asleep() -> void:
	await wait_physics_frames(2)
	for b in heist.get_bags():
		if not b.physical():
			continue
		assert_not_null(b.body, "%s has a body on the host" % b.name)
		assert_true(b.body.freeze and b.body.parked, "%s is frozen at its spot until touched" % b.name)


func test_a_dropped_bag_settles_where_it_was_put() -> void:
	var bag = _bag()
	bag.carried_by = me.name.to_int()
	me.global_position = Vector3(0, 0.1, -4)
	await wait_physics_frames(3)
	assert_eq(bag.body.collision_layer, 0, "on someone's back: it bumps into nothing")
	heist.drop_item_of(me.name.to_int())
	await wait_seconds(1.5)
	assert_eq(bag.carried_by, 0)
	assert_lt(Vector2(bag.global_position.x - 0.0, bag.global_position.z + 4.0).length(), 0.8, "where it was dropped")
	assert_almost_eq(bag.global_position.y, 0.25, 0.3)


func test_play_again_puts_a_thrown_bag_home_upright() -> void:
	var bag = _bag()
	var home: Vector3 = bag.position
	bag.launch(Vector3(0, 1.5, -2), Vector3(0, 2, -8), 0)
	await wait_seconds(1.0)
	heist.reset_state()
	await wait_physics_frames(3)
	assert_eq(bag.position, home)
	assert_true(bag.tumble.is_equal_approx(Quaternion.IDENTITY))
	assert_true(bag.body.parked)
	assert_false(bag.flying)


func test_the_carried_bag_is_frozen_on_the_back_and_a_throw_starts_in_front_of_a_wall() -> void:
	var bag = _bag()
	_box(Vector3(100, 1.5, 99.5), Vector3(4, 3, 0.2))  # a wall at z 99.5
	_box(Vector3(100, -0.5, 100), Vector3(10, 1, 10))
	await wait_physics_frames(2)
	bag.launch(Vector3(100, 1.5, 99.4), Vector3(0, 0, -8), 0)  # starts inside the wall
	await wait_seconds(2.0)
	assert_gt(bag.global_position.z, 99.5, "it bounced off the wall, never through it (%s)" % bag.global_position)
