class_name TimeLockCharge
extends ChargePlug
## The time-lock gate's lock box (Grand Bank layer 3; stage 2, #352): the
## thermal charge's answer. It's a ChargePlug (set it, the fuse burns in plain
## sight, it may fizzle, back off from the bang); when it goes, the gate is
## open for good (TimeLockGate.force).

var gate: TimeLockGate


func _offer(peer: int) -> Dictionary:
	if fizzled or fuse_left > 0.0:
		return super._offer(peer)  # relight it, or back off
	match heist.carried_tool(peer):
		"thermal_charge":
			return {"prompt": "Set the thermal charge on the time lock", "time": PLACE_TIME, "hint": "Light it and back off"}
		"drill":
			return {"prompt": "Drill the gate, not its lock box", "time": 0.0, "info_only": true}
	return {"prompt": "The time lock's box: a thermal charge would blow it", "time": 0.0, "info_only": true}


func _open() -> void:
	super._open()
	if gate != null and multiplayer.is_server():
		gate.force("charge", _lit_by)
