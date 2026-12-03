class_name StudWall
extends Obstacle
## A stud wall between the safe-deposit hall and the counting room (Grand Bank,
## B1, stage 6, #356). On the layouts where the renovation is in the deposit
## hall (GBVariants, `reno` 2) it's plasterboard on studs: anyone kicks a hole
## through it (KICK_TIME s, loud: guards within NOISE_RADIUS come to look), a
## shortcut from the deposit hall to the counting room. Everywhere else it's
## finished wall and offers nothing. Kept off the guards' navmesh either way.

const KICK_TIME := 3.0
const NOISE_RADIUS := 9.0
const KICK_TEXT := "Kick through the stud wall (loud)"

## Plasterboard tonight (the renovation's here): it can be kicked through.
var weak := false


func _offer(_peer: int) -> Dictionary:
	if not weak:
		return {}
	return {"prompt": KICK_TEXT, "time": KICK_TIME}


func _use(peer: int) -> void:
	if not weak:
		return
	how = "kicked"
	print("[heist] the stud wall kicked through")
	heist.heist_event.emit("wall_kicked", {"by": peer, "wall": interact_id})
	heist.make_noise(global_position, NOISE_RADIUS)
	_open()
