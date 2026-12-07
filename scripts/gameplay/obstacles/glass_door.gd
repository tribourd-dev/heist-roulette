class_name GlassDoor
extends Skylight
## A locked glass door or a window in a wall (Grand Bank stage 1, #351: the
## terraces' French windows, the control room's window onto the fire escape).
## A skylight's rules (the glass cutter quietly, or smash it, loud), but standing
## up: the crash is heard on its own floor, and the prompts say "glass".

func _offer(peer: int) -> Dictionary:
	if heist.carried_tool(peer) == "glass_cutter":
		return {"prompt": "Cut the glass", "time": CUT_TIME, "tool": "glass_cutter", "puzzle": "circle"}  # trace it (#631)
	return {"prompt": "Smash the glass (loud)", "time": SMASH_TIME, "hint": "A glass cutter opens it quietly"}


func _use(peer: int) -> void:
	if heist.carried_tool(peer) == "glass_cutter":
		heist.heist_event.emit("skylight_cut", {"by": peer, "skylight": interact_id})
	else:
		heist.heist_event.emit("skylight_smashed", {"by": peer, "skylight": interact_id})
		heist.make_noise(_noise_at(), NOISE_RADIUS)
	_open()


## Standing up: heard at the door, on its own floor.
func _noise_at() -> Vector3:
	return global_position
