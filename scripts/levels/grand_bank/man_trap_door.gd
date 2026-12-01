class_name ManTrapDoor
extends Obstacle
## One of the man-trap's two doors (Grand Bank layer 4; stage 2, #352). The
## ManTrap controller decides everything: what the door offers and when it
## opens or shuts. It swings on its hinge like a keycard door (DoorSwing).

var trap: ManTrap


func _offer(peer: int) -> Dictionary:
	return trap.offer(self, peer) if trap != null else {}


func _use(peer: int) -> void:
	if trap != null:
		trap.use(self, peer)


## Never reset by itself: the controller shuts both doors on Play again.
func reset() -> void:
	how = ""


func _process(delta: float) -> void:
	collision_layer = DoorSwing.layer_for(open)
	DoorSwing.step(self, open, delta)
