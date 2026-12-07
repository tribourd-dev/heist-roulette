class_name BullionCage
extends ChainedGate
## The bullion cage's gate (Grand Bank layer 6, in the vault; stage 2, #352).
## Its padlock: bolt cutters cut it quietly, the vault clerk's key (on the
## crew's keyring, GBKeyring: it hangs in the counting room) unlocks it, or
## anyone forces it (loud, ChainedGate). Open, the gold bars (and the bond
## plate, when that's the job) inside are free to take. Without opening it,
## bars can still come out one at a time through the bars (CageSlot).

const KEY_TIME := 1.0

var keyring: GBKeyring
## The key that unlocks it: the vault clerk's on the Grand Bank; the High
## Street Branch's counting room key (cage_key, #604).
var key_id := "clerk_key"


func _offer(peer: int) -> Dictionary:
	if keyring != null and keyring.has_key(key_id):
		if key_id == "clerk_key":
			return {"prompt": "Unlock the cage with the clerk's key", "time": KEY_TIME}
		return {"prompt": I18n.t("Unlock it with %s") % GBKeyring.name_of(key_id), "time": KEY_TIME}
	if heist.carried_tool(peer) == "bolt_cutters":
		return {"prompt": "Cut the cage's padlock", "time": CUT_TIME, "tool": "bolt_cutters", "puzzle": "pump"}
	return {"prompt": "Force the cage (loud)", "time": FORCE_TIME, "hint": "Bolt cutters open it quietly"}


func _use(peer: int) -> void:
	if keyring != null and keyring.has_key(key_id):
		how = "gate_cut"  # the padlock lies there, open
		print("[heist] the bullion cage unlocked with %s" % key_id)
		heist.heist_event.emit("cage_unlocked", {"by": peer})
		_open()
		return
	super._use(peer)
