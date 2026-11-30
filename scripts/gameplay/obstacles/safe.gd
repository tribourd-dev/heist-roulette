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
	var drill := {"prompt": "Drill the safe", "time": DRILL_TIME, "tool": "drill"}
	var skill = heist.get_skill_checks() if heist.has_method("get_skill_checks") else null
	return skill.drill_offer(interact_id, drill) if skill else drill  # jams (#228)


func _use(peer: int) -> void:
	var skill = heist.get_skill_checks() if heist.has_method("get_skill_checks") else null
	if skill and not skill.drill_use(interact_id, peer, DRILL_TIME):
		return  # it jammed, or was just re-engaged
	print("[heist] safe drilled")
	how = "safe_drilled"
	heist.heist_event.emit("safe_drilled", {"by": peer})
	_open()


## Host: the keyholder opened it for `by`.
func open_by_keyholder(by: int) -> void:
	if not multiplayer.is_server() or open or not heist.is_active():
		return
	print("[heist] the manager opened the safe")
	how = "safe_keyholder"
	heist.heist_event.emit("safe_opened_by_keyholder", {"by": by})
	_open()


## Every peer: open, it stands with its door swung wide (and a scorch ring if
## drilled) instead of vanishing (ObstacleLooks, #118).
func _process(delta: float) -> void:
	super(delta)
	if not open and not has_node("Looks"):  # i18n-ignore (a node name)
		return  # shut and never opened: nothing to draw
	ObstacleLooks.update(self, how, open, ObstacleLooks.box_size(self, Vector3(1.6, 1.2, 1.0)))
