extends GutTest
## The shared carried-item base (#41): loot bags are the first kind of
## carryable, and a player holds at most one item. Uses the real bank.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const CarryableScript := preload("res://scripts/gameplay/carryable.gd")

var heist
var me: Node3D    # our own peer id, so requests come from us
var them: Node3D


func before_each() -> void:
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
	them.global_position = Vector3(0, 0.1, 29)
	heist.start_heist()


func _id() -> int:
	return me.name.to_int()


func test_loot_bag_is_a_carryable() -> void:
	var bag = heist._bags[0]
	assert_true(is_instance_of(bag, CarryableScript))
	assert_eq(bag.get_meta("interact_id"), "item:" + bag.name)
	assert_has(heist.get_items(), bag, "loot is registered as an item")


func test_carried_item_returns_loot() -> void:
	var bag = heist._bags[1]
	bag.carried_by = _id()
	assert_eq(heist.carried_item(_id()), bag)
	assert_eq(heist.carried_bag(_id()), bag)
	assert_null(heist.carried_item(777))


func test_item_target_offers_pickup() -> void:
	var bag = heist._bags[0]
	assert_eq(heist.get_interaction("item:" + bag.name, _id()).get("prompt"), "Grab loot ($2,500)")


func test_cannot_pick_up_while_holding_an_item() -> void:
	heist._bags[0].carried_by = _id()
	assert_true(heist.get_interaction("item:" + heist._bags[1].name, _id()).is_empty())


func test_cannot_take_while_holding_an_item() -> void:
	heist._bags[0].carried_by = _id()
	heist._bags[1].carried_by = 777
	assert_true(heist.get_take("player:777", _id()).is_empty())


func test_item_alias_bag_target_still_works() -> void:
	var bag = heist._bags[0]
	assert_eq(heist.get_interaction("bag:" + bag.name, _id()).get("prompt"), "Grab loot ($2,500)")


func test_drop_item_of_and_old_name_both_drop() -> void:
	heist._bags[0].carried_by = 777
	heist.drop_item_of(777)
	assert_null(heist.carried_item(777))
	heist._bags[0].carried_by = 777
	heist.drop_bag_of(777)
	assert_null(heist.carried_item(777), "drop_bag_of still works for older callers")


func test_reset_puts_items_home() -> void:
	var bag = heist._bags[0]
	var home: Vector3 = bag.home
	bag.carried_by = _id()
	bag.global_position = Vector3(1, 1, 1)
	heist.reset_state()
	assert_eq(bag.carried_by, 0)
	assert_eq(bag.position, home)
