class_name DisplayCase
extends Obstacle
## An alarmed glass display case with one jewelry bag inside. The glass cutter
## opens it quietly; smashing it needs no tool but trips the alarm at once.
## Its "Mesh" is the glass; the wooden base stays when it's open.

const CUT_TIME := 3.0
const SMASH_TIME := 1.0
const ALARM_TEXT := "A display case alarm went off!"


func _offer(peer: int) -> Dictionary:
	if heist.carried_tool(peer) == "glass_cutter":
		return {"prompt": "Cut the glass", "time": CUT_TIME}
	return {"prompt": "Smash the case (alarm!)", "time": SMASH_TIME, "hint": "A glass cutter opens it quietly"}


func _use(peer: int) -> void:
	var data := {"by": peer, "case": interact_id}
	if heist.carried_tool(peer) == "glass_cutter":
		heist.heist_event.emit("case_cut", data)
	else:
		heist.heist_event.emit("case_smashed", data)
		heist.raise_alarm(ALARM_TEXT, peer)
	_open()
