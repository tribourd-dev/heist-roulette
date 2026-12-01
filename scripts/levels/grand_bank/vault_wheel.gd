class_name VaultWheel
extends Obstacle
## One of the vault door's two wheel handles (Grand Bank layer 5; stage 2,
## #352). Hold E on it (a host-timed hold, like the drill) once the door is
## unlocked; GBVaultDoor turns the wheel from who holds which handle. Two
## people, one on each: 4 s. One alone: 12 s and a clank the guards hear.

var door: GBVaultDoor


func _offer(peer: int) -> Dictionary:
	if door == null or door.open:
		return {}
	if not door.unlocked:
		return {"prompt": GBVaultDoor.lock_text(door.lock), "time": 0.0, "info_only": true, "hint": "Unlock it first"}
	for k in door.turning:
		if door.turning[k] == interact_id and int(k) != peer:
			return {"prompt": "Someone's on this handle: take the other one", "time": 0.0, "info_only": true}
	return {"prompt": "Turn the vault wheel", "time": 1.0, "hold_action": "wheel:" + interact_id,
		"hint": "With a friend on the other handle it's three times as fast"}


## Never "opens": it's a handle.
func _use(_peer: int) -> void:
	pass


func _process(_delta: float) -> void:
	collision_layer = 0 if door != null and door.open else 1
	var mesh := get_node_or_null("Mesh") as Node3D
	if mesh:
		mesh.visible = door == null or not door.open


@rpc("any_peer", "call_local", "reliable")
func request_action_start(kind: String, _target_id: int) -> void:
	if not multiplayer.is_server() or door == null or heist == null or not heist.is_active():
		return
	var peer := _sender()
	if get_interaction(interact_id, peer).get("hold_action", "") != kind:
		return
	var p: Node3D = heist.get_player(peer)
	if p == null or not Storey.near(p.global_position, global_position, GBVaultDoor.WHEEL_REACH + 1.0):
		return
	door.let_go(peer)
	door.grab_handle(peer, interact_id)


@rpc("any_peer", "call_local", "reliable")
func request_action_end() -> void:
	if multiplayer.is_server() and door != null:
		door.let_go(_sender())


func hold_status(peer: int) -> Dictionary:
	return door.hold_status(peer) if door != null else {}
