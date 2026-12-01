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


func _offer(peer: int) -> Dictionary:
	if keyring != null and keyring.has_key("clerk_key"):
		return {"prompt": "Unlock the cage with the clerk's key", "time": KEY_TIME}
	var o := super._offer(peer)
	if o.get("prompt", "") == "Cut the chain":
		o.prompt = "Cut the cage's padlock"
	elif o.get("prompt", "") == "Force the gate (loud)":
		o.prompt = "Force the cage (loud)"
	return o


func _use(peer: int) -> void:
	if keyring != null and keyring.has_key("clerk_key"):
		how = "gate_cut"  # the padlock lies there, open
		print("[heist] the bullion cage unlocked with the clerk's key")
		heist.heist_event.emit("cage_unlocked", {"by": peer})
		_open()
		return
	super._use(peer)
