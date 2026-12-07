extends GutTest
## A carried or tied player can't move: drives the real player scene with --bot
## movement against a stand-in Restraints node.

const PLAYER_SCENE := preload("res://scenes/player.tscn")


class FakeRestraints extends Node:
	var held := false
	var tied := false
	var actions := {}
	var loosen_asks: Array = []

	func is_held(_id: int) -> bool:
		return held

	func is_tied(_id: int) -> bool:
		return tied

	func grabber_of(_id: int) -> int:
		return 0

	func loosened(_id: int) -> float:
		return 0.25


var fake: FakeRestraints
var player: CharacterBody3D


func before_each() -> void:
	fake = FakeRestraints.new()
	fake.add_to_group("restraints")
	add_child_autofree(fake)
	player = PLAYER_SCENE.instantiate()
	player.name = str(multiplayer.get_unique_id())  # we are its authority
	add_child_autofree(player)
	# Park it far from the origin, where colliders left in the shared physics
	# space by earlier test files (a late-freed floor or wall) can't block it (#693).
	player.global_position = Vector3(40000.0, 5.0, 40000.0)
	Network.dev_bot = true


func after_each() -> void:
	Network.dev_bot = false


func _moved_after(frames: int) -> float:
	var start := player.global_position
	for i in frames:
		player._physics_process(1.0 / 60.0)
	return Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()


func test_free_player_moves() -> void:
	assert_gt(_moved_after(10), 0.1)


func test_held_player_cannot_move() -> void:
	fake.held = true
	assert_almost_eq(_moved_after(10), 0.0, 0.001)


func test_tied_player_cannot_move() -> void:
	fake.tied = true
	assert_almost_eq(_moved_after(10), 0.0, 0.001)


## Tied (the pick-up spec): hold Jump to work the ropes loose; the bar is how far.
func test_tied_player_sees_how_to_work_the_ropes_loose() -> void:
	fake.tied = true
	player._physics_process(1.0 / 60.0)
	assert_string_contains(player.interact_prompt, "Space")
	assert_string_contains(player.interact_prompt, "ropes loose")
	assert_eq(player.interact_progress, 0.25)


func test_tied_player_sees_tied_prompt() -> void:
	fake.tied = true
	player._physics_process(1.0 / 60.0)
	assert_string_contains(player.interact_prompt, "TIED")
