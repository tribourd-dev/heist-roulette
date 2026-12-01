class_name GBTerminal
extends Obstacle
## A terminal, panel or controller a van tool works on the Grand Bank (stage 2,
## #352), in the security panel's pattern (the laptop, with its two handshake
## stops, #279): the checkpoint terminal (the day gate), the time-lock
## controller in the server room (the time-lock gate) and the man-trap's panel
## (both doors held open; the jammer works there too).
##
## Done, it calls `target.<method>(how, by)` on the host, `how` being the tool
## id. `once`: it then has nothing more to offer (Play again resets it);
## otherwise it can be worked again (the man-trap's panel). It stays a solid
## box either way: it's furniture, not a door.

const HACK_TIME := 4.0
const JAM_TIME := 2.0

## Tool ids that work it.
var tools: Array[String] = ["laptop"]
## The prompt with a working tool (translated where shown).
var action_text := "Hack the terminal"  # i18n-ignore (always set by the level, translated)
## What the prompt says without one.
var needs_text := "Needs a laptop"  # i18n-ignore (the same words as the panel's, collected there)
var target: Node
var method := ""
var once := true


func _offer(peer: int) -> Dictionary:
	var t: String = heist.carried_tool(peer)
	if not t in tools:
		return {"prompt": needs_text, "time": 0.0, "info_only": true}
	if t == "laptop":
		var lemons = heist.get_lemons() if heist.has_method("get_lemons") else null
		if lemons != null and lemons.bluescreen:
			return lemons.panel_offer()  # the lemon laptop (#336): smack it first
		return {"prompt": action_text, "time": HACK_TIME, "tool": "laptop", "pins": SkillChecks.HACK_STOPS, "beat": "hack"}
	return {"prompt": action_text, "time": JAM_TIME, "tool": t}


func _use(peer: int) -> void:
	var t: String = heist.carried_tool(peer)
	if not t in tools or target == null:
		return
	print("[heist] %s worked with the %s" % [interact_id, t])
	heist.heist_event.emit("terminal_used", {"by": peer, "terminal": interact_id, "tool": t})
	if once:
		open = true
		how = t
	target.call(method, t, peer)


## Every peer: always solid and drawn (done, it just offers nothing).
func _process(_delta: float) -> void:
	collision_layer = 1
