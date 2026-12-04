extends "res://tests/unit/test_gb_room_pgc.gd"
## Pigeon Court's bag drop on the mirrored layout (seed 1): the same throws,
## mirrored, land in the mirrored skip (#496).


func _init() -> void:
	layout_seed = 1


func test_the_layout_is_mirrored() -> void:
	assert_true(lvl.mirrored, "seed 1 is the mirror image")
