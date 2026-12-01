class_name TimeLockCharge
extends ChargePlug
## The time-lock gate's lock box (Grand Bank layer 3; stage 2, #352): the
## thermal charge's answer. It's a ChargePlug (set it, the fuse burns in plain
## sight, it may fizzle, back off from the bang); when it goes, the gate is
## open for good (TimeLockGate.force).

var gate: TimeLockGate


func _offer(peer: int) -> Dictionary:
	var o := super._offer(peer)
	match str(o.get("prompt", "")):
		"Set the thermal charge on the plug":
			o.prompt = "Set the thermal charge on the time lock"
		"A concrete plug: a thermal charge would shift it":
			o.prompt = "The time lock's box: a thermal charge would blow it"
		"Too thick to drill: it wants a thermal charge":
			o.prompt = "Drill the gate, not its lock box"
	return o


func _open() -> void:
	super._open()
	if gate != null and multiplayer.is_server():
		gate.force("charge", _lit_by)
