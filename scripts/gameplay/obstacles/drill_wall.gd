class_name DrillWall
extends Obstacle
## A thin wall the thermal drill cuts through (big maps, #259): a way in from
## next door. The drill's one honest job, and it misbehaves here as it does on
## the vault door (DrillHeat: a heat meter, a red zone, a jump-off; a teammate
## can brace it). Guards within NOISE_RADIUS come to look when it breaks
## through. Without the drill it only says what it needs.

const NOISE_RADIUS := 9.0


func _offer(peer: int) -> Dictionary:
	var heat := _heat()
	return heat.offer(interact_id, peer) if heat else {}


## Host: scripted actors only (dev runs, tutorial bots); players drill through
## DrillHeat's host-timed hold.
func _use(peer: int) -> void:
	var heat := _heat()
	if heat:
		heat.finish_scripted(interact_id, peer)


## Host (DrillHeat): the drill is through.
func drilled_through(by: int) -> void:
	heist.heist_event.emit("wall_drilled", {"by": by, "wall": interact_id})
	heist.make_noise(global_position, NOISE_RADIUS)
	_open()


# --- The host-timed hold, passed on to DrillHeat ------------------------------------

@rpc("any_peer", "call_local", "reliable")
func request_action_start(kind: String, _target_id: int) -> void:
	var heat := _heat()
	if multiplayer.is_server() and heat and kind.get_slice(":", 1) == interact_id:
		heat.start(_sender(), kind)


@rpc("any_peer", "call_local", "reliable")
func request_action_end() -> void:
	var heat := _heat()
	if multiplayer.is_server() and heat:
		heat.stop(_sender())


func hold_status(peer: int) -> Dictionary:
	var heat := _heat()
	return heat.hold_status(peer) if heat else {}


func _heat() -> DrillHeat:
	return heist.get_drill_heat() if heist != null and heist.has_method("get_drill_heat") else null
