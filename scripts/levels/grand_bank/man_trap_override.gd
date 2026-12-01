class_name ManTrapOverride
extends Obstacle
## The override button in the man-trap's control booth (Grand Bank layer 4;
## stage 2, #352). Keep a hand on it (hold E: a host-timed hold, like the
## drill) and both of the man-trap's doors stand open; let go and they shut
## (once nobody stands in them). The booth is on the inside: whoever got in can
## hold it for the crew, or the cart.

const REACH := 2.5

var trap: ManTrap


func _offer(peer: int) -> Dictionary:
	if trap == null:
		return {}
	if trap.override_by != 0 and trap.override_by != peer:
		return {"prompt": "Someone has a hand on the override", "time": 0.0, "info_only": true}
	return {"prompt": "Hold the override: both doors open", "time": 1.0, "hold_action": "override:" + interact_id}


## Never "opens": it's a button.
func _use(_peer: int) -> void:
	pass


func _process(_delta: float) -> void:
	collision_layer = 1


# --- The host-timed hold ------------------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func request_action_start(kind: String, _target_id: int) -> void:
	if not multiplayer.is_server() or trap == null or heist == null or not heist.is_active():
		return
	var peer := _sender()
	if get_interaction(interact_id, peer).get("hold_action", "") != kind:
		return
	var p: Node3D = heist.get_player(peer)
	if p == null or not Storey.near(p.global_position, global_position, REACH + 1.0):
		return
	trap.override_by = peer
	heist.heist_event.emit("mantrap_override", {"by": peer})


@rpc("any_peer", "call_local", "reliable")
func request_action_end() -> void:
	if multiplayer.is_server() and trap != null and trap.override_by == _sender():
		trap.override_by = 0


func hold_status(peer: int) -> Dictionary:
	if trap != null and trap.override_by == peer:
		return {"prompt": "Holding the override: both doors are open", "progress": 1.0}
	return {}


## Host: walked off, they let go.
func _physics_process(_delta: float) -> void:
	if trap == null or trap.override_by == 0 or not multiplayer.is_server():
		return
	var p: Node3D = heist.get_player(trap.override_by)
	if p == null or not Storey.near(p.global_position, global_position, REACH + 1.0):
		trap.override_by = 0
