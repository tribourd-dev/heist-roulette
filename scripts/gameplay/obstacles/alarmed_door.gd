class_name AlarmedDoor
extends KeycardDoor
## A keycard door wired to the alarm (Desert Chemical Supply's glass front
## office door, #259; the depot's truck gate): a cloned card opens it quietly
## like any keycard door, but forcing it sets the alarm off, not just a noise.
## The "smash and run" way in.

const ALARM_TEXT := "The front office door alarm went off!"
const SMASH_TEXT := "Smash the door in (alarm)"

## What the alarm says and what forcing it is called: a level may set its own
## (the depot's truck gate). Translated where shown.
var alarm_text := ALARM_TEXT
var smash_text := SMASH_TEXT


func _offer(peer: int) -> Dictionary:
	var info := super._offer(peer)
	if is_equal_approx(float(info.get("time", 0.0)), FORCE_TIME):  # no cloned card: the loud way
		return {"prompt": smash_text, "time": FORCE_TIME, "hint": "A cloned keycard opens it quietly"}
	return info


func _use(peer: int) -> void:
	var item = heist.carried_item(peer)
	var clean: bool = item != null and item.get("tool_id") == "keycard_cloner" and item.card
	super._use(peer)
	if not clean:
		heist.raise_alarm(alarm_text, peer)
