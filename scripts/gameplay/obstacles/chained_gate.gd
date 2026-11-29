class_name ChainedGate
extends Obstacle
## A chained gate (Jewelry Store back yard). Bolt cutters cut the chain quietly;
## anyone can force it open, but guards within NOISE_RADIUS hear that and come
## to look (heist.make_noise). Neither trips the alarm by itself.

const CUT_TIME := 2.0
const FORCE_TIME := 4.0
const NOISE_RADIUS := 12.0


func _offer(peer: int) -> Dictionary:
	if heist.carried_tool(peer) == "bolt_cutters":
		return {"prompt": "Cut the chain", "time": CUT_TIME}
	return {"prompt": "Force the gate (loud)", "time": FORCE_TIME, "hint": "Bolt cutters open it quietly"}


func _use(peer: int) -> void:
	if heist.carried_tool(peer) == "bolt_cutters":
		print("[heist] gate chain cut")
		heist.heist_event.emit("gate_cut", {"by": peer})
	else:
		print("[heist] gate forced open")
		heist.heist_event.emit("gate_forced", {"by": peer})
		heist.make_noise(global_position, NOISE_RADIUS)
	_open()


## Every peer: swing open on the hinge (#229) instead of vanishing. A chain-link
## gate hides nobody, so open it's walk-through and see-through.
func _process(delta: float) -> void:
	collision_layer = 0 if open else 1
	DoorSwing.step(self, open, delta)
