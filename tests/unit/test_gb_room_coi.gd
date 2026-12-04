extends GutTest
## The coin store's counterweights (#503, vault routes plan "routes and tools",
## Task 8): three coin sacks loaded on the cage (2 s each) make the cash hoist
## run at 6 s a storey instead of 12; two aren't enough; Play again undoes it.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var lvl: GrandBankLevel
var me: Node3D


func before_each() -> void:
	heist = HeistScript.new()
	heist.layout_seed = 0
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	heist._swap_level("grand_bank")
	lvl = heist.level
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()


func after_each() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


func _coins() -> Array:
	return lvl.bags.filter(func(b) -> bool: return b.kind == "coin")


func _load(n: int) -> void:
	var cage = lvl.obstacles["counterweight"]
	me.global_position = cage.global_position + Vector3(0, -0.9, 1.2)
	var id := me.name.to_int()
	for b in _coins().filter(func(c) -> bool: return not c.locked).slice(0, n):
		b.carried_by = id
		var offer: Dictionary = cage.get_interaction("counterweight", id)
		assert_eq(float(offer.get("time", 0)), 2.0, "a 2 s hold per sack")
		cage._use(id)
		assert_eq(b.carried_by, 0, "the sack leaves the hand")
		assert_true(b.locked, "and stays in the cage")


func test_three_sacks() -> void:
	assert_eq(lvl.hoist.per_storey, 12.0)
	assert_gte(_coins().size(), 3, "the coin store has the sacks")
	_load(2)
	assert_eq(lvl.hoist.per_storey, 12.0, "two sacks: still 12 s a storey")
	_load(1)
	assert_eq(lvl.obstacles["counterweight"].loaded, 3)
	assert_eq(lvl.hoist.per_storey, 6.0, "three: 6 s a storey")


func test_offer_needs_a_coin_sack() -> void:
	var cage = lvl.obstacles["counterweight"]
	var offer: Dictionary = cage.get_interaction("counterweight", me.name.to_int())
	assert_true(offer.get("info_only", false), "empty-handed: it only says what it is")


func test_reset() -> void:
	_load(3)
	heist.reset_state()
	assert_eq(lvl.hoist.per_storey, 12.0, "Play again: the hoist is slow again")
	assert_eq(lvl.obstacles["counterweight"].loaded, 0)
	for b in _coins():
		assert_false(b.locked, "the sacks are loot again")
