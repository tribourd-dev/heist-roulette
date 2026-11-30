extends Node
## A stand-in heist for test_pings.gd: a level with the lists Pings reads, and
## the players by peer id (a spectator has none).

var level: Node3D
var players := {}


func _ready() -> void:
	add_to_group("heist")


func get_player(id: int) -> Node3D:
	return players.get(id)


func is_active() -> bool:
	return true


## The level's lists Pings reads.
class FakeLevel extends Node3D:
	var guards: Array = []
	var civilians: Array = []
	var cameras: Array = []
	var obstacles := {}
