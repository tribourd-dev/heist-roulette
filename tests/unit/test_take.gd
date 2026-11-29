extends GutTest
## Taking a teammate's bag (#7): hold T on a teammate who carries loot.
## Host-side rules against the real bank with stand-in Restraints.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var me: Node3D    # the taker: our own peer id, so request_take's sender is us
var them: Node3D  # the carrier
var restraints: FakeRestraints


class FakeRestraints extends Node:
	var held: Array[int] = []
	var tied: Array[int] = []

	func _ready() -> void:
		add_to_group("restraints")

	func is_held(id: int) -> bool:
		return id in held

	func is_tied(id: int) -> bool:
		return id in tied


func before_each() -> void:
	restraints = FakeRestraints.new()
	add_child_autofree(restraints)
	heist = HeistScript.new()
	add_child_autofree(heist)
	var players := Node3D.new()
	add_child_autofree(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	them = Node3D.new()
	them.name = "777"
	players.add_child(them)
	me.global_position = Vector3(0, 0.1, 30)
	them.global_position = Vector3(0, 0.1, 29)  # 1 m apart, far from guards
	heist.start_heist()
	heist._bags[2].carried_by = 777  # they carry the $7,500 bag


func _my_id() -> int:
	return me.name.to_int()


func test_take_is_offered_for_a_carrying_teammate() -> void:
	var info: Dictionary = heist.get_take("player:777", _my_id())
	assert_eq(info.get("prompt"), "Take their loot ($7,500)")
	assert_eq(info.get("time"), HeistScript.TAKE_TIME)


func test_nothing_to_take_from_an_empty_handed_teammate() -> void:
	heist._bags[2].carried_by = 0
	assert_true(heist.get_take("player:777", _my_id()).is_empty())


func test_cannot_take_while_carrying_your_own_bag() -> void:
	heist._bags[0].carried_by = _my_id()
	assert_true(heist.get_take("player:777", _my_id()).is_empty())


func test_cannot_take_from_caught_teammate() -> void:
	heist.cuffed_ids.append(777)
	assert_true(heist.get_take("player:777", _my_id()).is_empty())


func test_cannot_take_while_you_are_restrained_or_caught() -> void:
	restraints.held = [_my_id()]
	assert_true(heist.get_take("player:777", _my_id()).is_empty(), "held")
	restraints.held = []
	restraints.tied = [_my_id()]
	assert_true(heist.get_take("player:777", _my_id()).is_empty(), "tied")


func test_can_take_from_a_held_teammate() -> void:
	restraints.held = [777]  # someone's holding them: a good moment to grab the loot
	assert_false(heist.get_take("player:777", _my_id()).is_empty())


func test_not_offered_for_non_players_or_outside_the_heist() -> void:
	assert_true(heist.get_take("vault", _my_id()).is_empty())
	assert_true(heist.get_take("player:%d" % _my_id(), _my_id()).is_empty(), "not from yourself")
	heist._end(HeistScript.State.ESCAPED, "done")
	assert_true(heist.get_take("player:777", _my_id()).is_empty())


func test_request_take_target_moves_the_bag() -> void:
	watch_signals(heist)
	heist.request_take_target("player:777")
	assert_eq(heist._bags[2].carried_by, _my_id())
	assert_null(heist.carried_bag(777))
	assert_signal_emitted_with_parameters(heist, "heist_event",
		["bag_taken", {"by": _my_id(), "from": 777, "bag": "Loot2", "kind": "vault", "value": 7500}])


func test_request_take_target_refused_out_of_range() -> void:
	them.global_position = Vector3(0, 0.1, 20)  # 10 m away
	heist.request_take_target("player:777")
	assert_eq(heist._bags[2].carried_by, 777)
