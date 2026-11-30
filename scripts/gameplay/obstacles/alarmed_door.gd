class_name AlarmedDoor
extends KeycardDoor
## A keycard door wired to the alarm (Desert Chemical Supply's glass front
## office door, #259): a cloned card opens it quietly like any keycard door, but
## forcing it sets the alarm off, not just a noise. The "smash and run" way in.

const ALARM_TEXT := "The front office door alarm went off!"


func _offer(peer: int) -> Dictionary:
	var info := super._offer(peer)
	if is_equal_approx(float(info.get("time", 0.0)), FORCE_TIME):  # no cloned card: the loud way
		return {"prompt": "Smash the door in (alarm)", "time": FORCE_TIME, "hint": "A cloned keycard opens it quietly"}
	return info


func _use(peer: int) -> void:
	var item = heist.carried_item(peer)
	var clean: bool = item != null and item.get("tool_id") == "keycard_cloner" and item.card
	super._use(peer)
	if not clean:
		heist.raise_alarm(ALARM_TEXT, peer)
