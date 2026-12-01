class_name DepositBank
extends Obstacle
## A bank of safe-deposit boxes in the Grand Bank's deposit hall (stage 2,
## #352): lockpicks open it quietly (PICK_TIME), the drill noisily
## (DRILL_TIME, heard within DRILL_RADIUS); then its boxes' loot (light, in
## your pocket) is free. A placeholder for stage 4's deposit-box roulette,
## where each box is its own roll (cash, junk, a dye pack, a bell).

const PICK_TIME := 4.0
const DRILL_TIME := 6.0
const DRILL_RADIUS := 9.0


func _offer(peer: int) -> Dictionary:
	match heist.carried_tool(peer):
		"lockpicks":
			return {"prompt": "Pick the deposit boxes", "time": PICK_TIME, "tool": "lockpicks"}
		"drill":
			return {"prompt": "Drill the deposit boxes (loud)", "time": DRILL_TIME, "tool": "drill"}
	return {"prompt": "Deposit boxes: lockpicks or a drill", "time": 0.0, "info_only": true}


func _use(peer: int) -> void:
	var t: String = heist.carried_tool(peer)
	if t == "drill":
		heist.make_noise(global_position, DRILL_RADIUS)
	elif t != "lockpicks":
		return
	how = "boxes_" + t
	print("[heist] deposit boxes %s opened (%s)" % [interact_id, t])
	heist.heist_event.emit("box_opened", {"by": peer, "bank": interact_id, "tool": t})
	_open()


## Every peer: the bank stays standing (it's furniture).
func _process(_delta: float) -> void:
	collision_layer = 1
