class_name PushBarDoor
extends KeycardDoor
## A door that opens from one side only (Grand Bank stage 1, #351: the
## shortcuts that open from the inside): a push-bar, a latch, a bolt, or a
## folded-up fire-escape flight. From the `inside` side anyone opens it, quickly
## and quietly; it then stays open for good (a shortcut back). From the other
## side it only says so, unless `card_outside` lets a cloned key card or force
## open it there too (KeycardDoor's rules: the roof bulkhead, the booth's back door).

const PUSH_TIME := 0.6
const PUSH_TEXT := "Push the bar"
const LOWER_TEXT := "Lower the bottom flight"
const LOCKED_TEXT := "Locked: it opens from the other side"

## Unit vector from the door towards the side it opens from (level space: the
## level mirrors it with the layout).
var inside := Vector3(0, 0, -1)
## Outside, a cloned key card (or force) works too.
var card_outside := false
## What opening it is called: PUSH_TEXT, or LOWER_TEXT for the fire escape's flight.
var push_text := PUSH_TEXT


## Is floor point `pos` on the side the door opens from? Pure.
static func from_inside(door: Vector3, inside_dir: Vector3, pos: Vector3) -> bool:
	return (pos - door).dot(inside_dir) > 0.0


func _offer(peer: int) -> Dictionary:
	var p: Node3D = heist.get_player(peer)
	if p != null and from_inside(global_position, inside, p.global_position):
		return {"prompt": LOWER_TEXT if push_text == LOWER_TEXT else PUSH_TEXT, "time": PUSH_TIME}
	if card_outside:
		return super._offer(peer)
	return {"prompt": LOCKED_TEXT, "time": 0.0, "info_only": true}


func _use(peer: int) -> void:
	var p: Node3D = heist.get_player(peer)
	if p != null and from_inside(global_position, inside, p.global_position):
		heist.heist_event.emit("push_bar_opened", {"by": peer, "door": interact_id})
		_open()
	elif card_outside:
		super._use(peer)
