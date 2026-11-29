class_name Safe
extends Obstacle
## The Jewelry Store's safe. The thermal drill opens it; without one it only
## says what it needs. The dirty way in is the manager (a keyholder, teller.gd),
## who opens it when escorted here: open_by_keyholder().

const DRILL_TIME := 8.0

## What a keyholder's prompts call it ("bring them to the safe").
var lock_name := "safe"


func _offer(peer: int) -> Dictionary:
	if heist.carried_tool(peer) != "drill":
		return {"prompt": "Needs a thermal drill", "time": 0.0, "info_only": true}
	return {"prompt": "Drill the safe", "time": DRILL_TIME}


func _use(peer: int) -> void:
	print("[heist] safe drilled")
	heist.heist_event.emit("safe_drilled", {"by": peer})
	_open()


## Host: the keyholder opened it for `by`.
func open_by_keyholder(by: int) -> void:
	if not multiplayer.is_server() or open or not heist.is_active():
		return
	print("[heist] the manager opened the safe")
	heist.heist_event.emit("safe_opened_by_keyholder", {"by": by})
	_open()
