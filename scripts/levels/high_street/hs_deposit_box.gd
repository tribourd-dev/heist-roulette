class_name HSDepositBox
extends Obstacle
## One of the High Street Branch's safe-deposit boxes (#604; the deposit-box
## room, B2): greed. Lockpicks open it quietly, the drill loudly. What's inside
## is the Grand Bank's roll (DepositRoulette.roll_all, from the layout seed, the
## same on every peer): cash (a light bag drops out), junk (the reel tells
## everyone), or a bell that rings (a dye pack here rings too: no dye on this
## map). Blooper event `box_opened`, as the Grand Bank's.

## Its roll: {what, value, junk}.
var roll := {}
## Its number, for prompts (1-based).
var number := 1
## The cash bag behind its door (locked until it opens), or null.
var bag: Node3D
## Where the bag drops to when it opens (world space).
var drop_at := Vector3.ZERO


func _offer(peer: int) -> Dictionary:
	match heist.carried_tool(peer):
		"lockpicks":
			return {"prompt": I18n.t("Pick deposit box %d") % number, "time": DepositRoulette.PICK_TIME, "tool": "lockpicks",
				"hint": "Cash, junk or a bell"}
		"drill":
			return {"prompt": I18n.t("Drill deposit box %d (loud)") % number, "time": DepositRoulette.DRILL_TIME, "tool": "drill"}
	return {"prompt": I18n.t("Box %d") % number + ": " + I18n.t("lockpicks or a drill"), "time": 0.0, "info_only": true}


func _use(peer: int) -> void:
	var t: String = heist.carried_tool(peer)
	if t != "lockpicks" and t != "drill":
		return
	open_with(peer, t)


## Host: open it for `peer` with tool `t`.
func open_with(peer: int, t: String) -> void:
	if open:
		return
	how = t
	_open()
	if t == "drill":
		heist.make_noise(global_position, DepositRoulette.DRILL_NOISE)
	var what := str(roll.get("what", "junk"))
	match what:
		"cash":
			if bag != null:
				bag.locked = false
				bag.global_position = drop_at
		"bell", "dye":
			heist.make_noise(global_position, DepositRoulette.BELL_NOISE)
	print("[heist] %d opened deposit box %d: %s %s" % [peer, number, what, roll.get("junk", "")])
	heist.heist_event.emit("box_opened", {"by": peer, "box": number, "what": what, "junk": str(roll.get("junk", "")),
		"value": int(roll.get("value", 0)), "tool": t})
