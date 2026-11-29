class_name KeycardDoor
extends Obstacle
## A keycard door (M9, the Casino). Clean: swipe a card cloned from a staff
## member (keycard cloner, loaded). Dirty: force it, loud (guards within
## NOISE_RADIUS come to look), or a keyholder (the pit boss) opens it when
## escorted here, which trips the alarm (teller.gd).

const SWIPE_TIME := 1.0
const FORCE_TIME := 3.0
const NOISE_RADIUS := 15.0

## What a keyholder's prompts call it ("bring them to the cage").
var lock_name := "door"


func _offer(peer: int) -> Dictionary:
	var item = heist.carried_item(peer)
	if item != null and item.get("tool_id") == "keycard_cloner" and item.card:
		return {"prompt": "Swipe the cloned card", "time": SWIPE_TIME}
	return {"prompt": "Force the door (loud)", "time": FORCE_TIME, "hint": "A cloned keycard opens it quietly"}


func _use(peer: int) -> void:
	var item = heist.carried_item(peer)
	var data := {"by": peer, "door": interact_id}
	if item != null and item.get("tool_id") == "keycard_cloner" and item.card:
		item.card = false  # one load, one door
		heist.heist_event.emit("keycard_door_opened", data)
	else:
		heist.heist_event.emit("keycard_door_forced", data)
		heist.make_noise(global_position, NOISE_RADIUS)
	_open()


## Every peer: swing open on the hinge (#229) instead of vanishing.
func _process(delta: float) -> void:
	collision_layer = DoorSwing.layer_for(open)
	DoorSwing.step(self, open, delta)


## Host: a keyholder opened it for `by`.
func open_by_keyholder(by: int) -> void:
	if not multiplayer.is_server() or open or not heist.is_active():
		return
	heist.heist_event.emit("keyholder_opened", {"by": by, "door": interact_id})
	_open()
