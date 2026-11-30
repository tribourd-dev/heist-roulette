class_name DrillWall
extends Obstacle
## A thin wall the thermal drill cuts through (big maps, #259): a way in from
## next door. Slow, and the drill is heard close by (guards within NOISE_RADIUS
## come to look when it breaks through). Without the drill it only says what it
## needs.

const DRILL_TIME := 10.0
const NOISE_RADIUS := 9.0


func _offer(peer: int) -> Dictionary:
	if heist.carried_tool(peer) == "drill":
		return {"prompt": "Drill through the wall", "time": DRILL_TIME, "tool": "drill"}
	return {"prompt": "A thin wall: a thermal drill would get through", "time": 0.0, "info_only": true}


func _use(peer: int) -> void:
	heist.heist_event.emit("wall_drilled", {"by": peer, "wall": interact_id})
	heist.make_noise(global_position, NOISE_RADIUS)
	_open()
