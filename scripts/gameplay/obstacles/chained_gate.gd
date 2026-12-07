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
		return {"prompt": "Cut the chain", "time": CUT_TIME, "tool": "bolt_cutters", "puzzle": "pump"}  # pump it (#632)
	return {"prompt": "Force the gate (loud)", "time": FORCE_TIME, "hint": "Bolt cutters open it quietly"}


func _use(peer: int) -> void:
	if heist.carried_tool(peer) == "bolt_cutters":
		how = "gate_cut"
		print("[heist] gate chain cut")
		heist.heist_event.emit("gate_cut", {"by": peer, "gate": interact_id})
	else:
		how = "gate_forced"
		print("[heist] gate forced open")
		heist.heist_event.emit("gate_forced", {"by": peer, "gate": interact_id})
		heist.make_noise(global_position, NOISE_RADIUS)
	_open()


## Host: a squeak while pumping the cutters (#632, PuzzleHost checked it): a
## PuzzlePump.SQUEAK_NOISE m noise at the padlock. Never the alarm; quieter
## than forcing it (NOISE_RADIUS). Hatches and bullion cages too.
func puzzle_mistake(peer: int, puzzle: String, kind: String) -> void:
	if puzzle == "pump" and kind == "squeak":
		heist.make_noise(global_position, PuzzlePump.SQUEAK_NOISE)
		heist.heist_event.emit("cutter_squeak", {"by": peer})


## Every peer: swing open on the hinge (#229) instead of vanishing. A chain-link
## gate hides nobody, so open it's walk-through and see-through.
func _process(delta: float) -> void:
	collision_layer = 0 if open else 1
	DoorSwing.step(self, open, delta)
	# The chain: cut, it's gone from the gate and lies on the ground with the
	# padlock; forced, the padlock lies there still shut (ObstacleLooks, #118).
	var chain := get_node_or_null("Mesh/Chain") as Node3D
	if chain:
		chain.visible = not (open and how == "gate_cut")
	if not open and not has_node("Looks"):  # i18n-ignore (a node name)
		return  # shut and never opened: nothing to draw
	ObstacleLooks.update(self, how, open, ObstacleLooks.box_size(self, Vector3(2.0, 2.5, 0.15)))
