extends GutTest
## Throwing loot bags (#6): the host launches the carried bag along the view
## direction and simulates its arc until it lands. Uses the real bank.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var me: Node3D


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	var players := Node3D.new()
	add_child_autofree(players)
	heist.players_root = players
	# A stand-in player with a Head (what request_throw reads the aim from).
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	var head := Node3D.new()
	head.name = "Head"
	head.position.y = 1.6
	me.add_child(head)
	players.add_child(me)
	me.global_position = Vector3(0, 0.1, 3.0)  # outside, by the van, facing north (-Z)
	heist.start_heist()


func _carry_first_bag():
	var bag = heist._bags[0]
	bag.carried_by = me.name.to_int()
	return bag


func test_throw_needs_a_carried_bag() -> void:
	heist.request_throw()
	for b in heist._bags:
		assert_false(b.flying)


func test_thrown_bag_flies_forward_and_lands_on_the_ground() -> void:
	var bag = _carry_first_bag()
	heist.request_throw()
	assert_eq(bag.carried_by, 0, "no longer carried")
	assert_true(bag.flying)
	assert_true(heist.get_interaction("bag:" + bag.name, 99).is_empty(), "can't grab it mid-air")
	await wait_physics_frames(180)
	assert_false(bag.flying, "it landed")
	assert_almost_eq(bag.global_position.y, 0.25, 0.15, "resting on the ground (upright or tumbled onto a side, #413)")
	var travelled: float = me.global_position.z - bag.global_position.z
	assert_gt(travelled, 2.0, "it went forward (north) a few metres")
	assert_lt(travelled, 12.0)


func test_landed_bag_can_be_picked_up_again() -> void:
	var bag = _carry_first_bag()
	heist.request_throw()
	await wait_physics_frames(180)
	assert_eq(heist.get_interaction("bag:" + bag.name, 99).get("prompt", "").substr(0, 9), "Grab loot")


func test_bag_landing_in_green_zone_is_not_secured() -> void:
	me.global_position = Vector3(0, 0.1, 1.0)
	me.rotation.y = PI  # facing south, towards the van's green zone
	var bag = _carry_first_bag()
	heist.request_throw()
	await wait_physics_frames(180)
	assert_false(bag.secured, "only carrying it into the zone secures it")
	assert_eq(heist.cash, 0)


func test_throw_emits_heist_event() -> void:
	watch_signals(heist)
	_carry_first_bag()
	heist.request_throw()
	assert_signal_emitted_with_parameters(heist, "heist_event",
		["bag_thrown", {"by": me.name.to_int(), "bag": "Loot0", "kind": "vault", "value": 2500}])
