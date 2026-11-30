class_name VentGrate
extends Obstacle
## A vent grate (big maps, #259): closes a crawl duct's end (Level._add_vent).
## Unscrewing it is quiet and needs no tool, just time; then it's open for good.
## Ducts are crouch-only, so guards never come through after you.

const UNSCREW_TIME := 3.0


func _offer(_peer: int) -> Dictionary:
	return {"prompt": "Unscrew the vent grate", "time": UNSCREW_TIME}


func _use(peer: int) -> void:
	print("[heist] vent grate %s opened" % interact_id)
	heist.heist_event.emit("vent_opened", {"by": peer, "vent": interact_id})
	_open()
