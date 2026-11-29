extends GutTest
## The player spawn data -> node builder used by the MultiplayerSpawner's
## spawn_function. Every peer builds the player from the same data, so name and
## position are right everywhere before the owning peer takes over (#30).

const GameScript := preload("res://scripts/gameplay/game.gd")


func test_build_player_names_node_after_peer() -> void:
	var p: Node3D = autofree(GameScript.build_player({"id": 1005, "pos": Vector3(1, 0.1, 2.5)}))
	assert_eq(p.name, &"1005")


func test_build_player_places_node_at_spawn_point() -> void:
	var pos := Vector3(-3, 0.1, 2.5)
	var p: Node3D = autofree(GameScript.build_player({"id": 1, "pos": pos}))
	assert_eq(p.position, pos)
