class_name HSDayGate
extends GBDoor
## A day gate on the High Street Branch's layer 2 (#601): the checkpoint's gate
## across the top of the flight down to the vault lobby, and the staff stair's
## door into the vault lobby. A GBDoor that opens to the day-gate key (frisked
## off the checkpoint guard), to a jammer held on its lock (loud: the Fire
## Drill's "jam the checkpoint"), and, the checkpoint's own gate, for a booked
## deposit viewing (HSDepositDesk opens it: open_by("appointment")). It pushes
## open from below (no one is shut in the vault level); no lockpicks, no force.

const JAM_TIME := 4.0
const JAM_TEXT := "Jam the gate's lock (loud)"
## How far the jammer's racket carries (guards come to look).
const JAM_NOISE := 14.0


func _ready() -> void:
	super._ready()
	picks = false
	force = false
	card_outside = false
	key_id = "day_gate_key"


func _offer(peer: int) -> Dictionary:
	var p: Node3D = heist.get_player(peer)
	var inside_now := p != null and from_inside(global_position, inside, p.global_position)
	if not inside_now and heist.carried_tool(peer) == "jammer" and not (keyring != null and keyring.has_key(key_id)):
		return {"prompt": JAM_TEXT, "time": JAM_TIME, "tool": "jammer"}
	return super._offer(peer)


func _use(peer: int) -> void:
	var p: Node3D = heist.get_player(peer)
	var inside_now := p != null and from_inside(global_position, inside, p.global_position)
	if not inside_now and heist.carried_tool(peer) == "jammer" and not (keyring != null and keyring.has_key(key_id)):
		how = "jammed"
		heist.make_noise(global_position, JAM_NOISE)
		heist.heist_event.emit("door_jammed", {"by": peer, "door": interact_id})
		print("[heist] %s opened (jammed)" % interact_id)
		_open()
		return
	super._use(peer)
