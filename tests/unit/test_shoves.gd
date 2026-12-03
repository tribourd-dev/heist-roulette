extends GutTest
## Shoves (#414): walking into a loose thing shoves it along your walk, scaled
## by its mass; heavy things don't move; players are never moved by it (they
## don't collide with physical bodies), so nothing loose can block a doorway.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const PlayerScript := preload("res://scripts/gameplay/player.gd")

class FakePlayer extends Node3D:
	var gait := 0
	var crouching := false
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: FakePlayer


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	me.global_position = Vector3(30, 0.1, 30)
	heist.reset_state()
	heist.start_heist()
	for r in heist.level.find_children("*", "NavigationRegion3D", true, false):
		(r as NavigationRegion3D).navigation_mesh = null
	for g in heist.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_physics_frames(2)


func _shoves() -> Shoves:
	return heist.get_node("Shoves")


func test_shove_scales_with_speed_and_mass() -> void:
	var fast := Shoves.shove_impulse(Vector3(4, 0, 0), 0.2, 6.0)
	var slow := Shoves.shove_impulse(Vector3(2, 0, 0), 0.2, 6.0)
	assert_gt(fast.x, 0.0, "along the walk")
	assert_almost_eq(fast.y, 0.0, 0.0001)
	assert_gt(fast.length(), slow.length(), "faster walks shove harder")
	assert_eq(Shoves.shove_impulse(Vector3(4, 0, 0), 0.2, 60.0), Vector3.ZERO, "the gold cart doesn't move for a walk")
	assert_eq(Shoves.shove_impulse(Vector3(0.2, 0, 0), 0.2, 6.0), Vector3.ZERO, "standing still")
	assert_eq(Shoves.shove_impulse(Vector3(40, 0, 0), 0.2, 6.0), Vector3.ZERO, "a teleport isn't a walk")
	var light_v := Shoves.shove_impulse(Vector3(4, 0, 0), 0.2, 2.0).length() / 2.0
	var heavy_v := Shoves.shove_impulse(Vector3(4, 0, 0), 0.2, 20.0).length() / 20.0
	assert_gt(light_v, heavy_v, "a heavier thing moves slower")


func test_walking_into_a_loose_bag_shoves_it() -> void:
	var bag = heist.get_bags()[0]
	bag.launch(Vector3(0, 0.4, -3), Vector3.ZERO, 0)
	await wait_seconds(1.5)
	assert_true(bag.shoveable(), "loose on the floor: shoveable")
	var was: Vector3 = bag.global_position
	me.global_position = Vector3(was.x - 0.5, 0.1, was.z)
	_shoves().shove_from(me, Vector3(3, 0, 0))
	await wait_seconds(0.6)
	assert_gt(bag.global_position.x - was.x, 0.3, "it slid along the walk")
	assert_eq(bag.last_touch, me.name.to_int(), "who moved it last (the noise rule)")


func test_items_at_their_spot_are_not_shoved() -> void:
	var tool = heist.get_tools()[0]
	await wait_physics_frames(2)
	assert_false(tool.shoveable(), "the rack stays a rack")


func test_shoves_never_move_players() -> void:
	var p = PlayerScript.new()
	assert_eq(p.collision_mask & PhysBody.LAYER, 0, "players don't collide with physical bodies")
	p.free()
	for g in heist.get_guards():
		assert_eq(g.collision_mask & PhysBody.LAYER, 0, "nor do guards")
	for c in heist.get_civilians():
		assert_eq(c.collision_mask & PhysBody.LAYER, 0, "nor do civilians")
	# Walking into a bag against a wall: the bag takes the shove, the player stays put.
	var bag = heist.get_bags()[0]
	bag.launch(Vector3(-6, 0.4, -0.5), Vector3.ZERO, 0)  # against the front wall (z = 0), clear of the door
	await wait_seconds(1.5)
	var at := Vector3(bag.global_position.x, 0.1, bag.global_position.z - 0.5)
	me.global_position = at
	for i in 10:
		_shoves().shove_from(me, Vector3(0, 0, 3))
		await wait_physics_frames(2)
	assert_eq(me.global_position, at, "the shove never moves the player")
	assert_lt(bag.global_position.z, 0.0, "and the bag stays inside")


func test_nothing_loose_blocks_a_doorway() -> void:
	# Players, guards and civilians pass through every physical body (they're not
	# in its layer), so a chair at rest in a doorway can't block anyone; a player
	# walking through just shoves it.
	assert_eq(PhysBody.MASK & 2, 0, "bodies don't collide with players and NPCs")
	assert_eq(PhysBody.LAYER & (1 | 2 | 4 | 8 | 16), 0, "nor sit on their layers")
