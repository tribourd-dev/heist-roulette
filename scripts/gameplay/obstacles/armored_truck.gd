class_name ArmoredTruck
extends Obstacle
## An armoured truck's rear doors (M9, the Depot). Only the loaded truck holds
## the shipment (its crates are its locked_bags). Clean: the hydraulic spreader
## (SPREAD_TIME, quiet). Dirty: drill the lock (DRILL_TIME, loud: guards within
## NOISE_RADIUS come to look), or the driver (a keyholder) opens *his* truck.

const SPREAD_TIME := 10.0
const DRILL_TIME := 12.0
const NOISE_RADIUS := 15.0

## A jammed drill's clanks at most this often (ms).
const CLANK_GAP_MS := 1000
var _clank_ms := -100000

## Is this the truck with the shipment? (Set by the level from the variant.)
var loaded := false
## What a keyholder's prompts call it ("bring them to the truck").
var lock_name := "truck"


func _offer(peer: int) -> Dictionary:
	match heist.carried_tool(peer):
		"spreader":
			return {"prompt": "Spread the rear doors", "time": SPREAD_TIME}
		"drill":
			var drill := {"prompt": "Drill the lock (loud)", "time": DRILL_TIME, "tool": "drill", "hint": "A hydraulic spreader opens it quietly"}
			var skill = heist.get_skill_checks() if heist.has_method("get_skill_checks") else null
			return skill.drill_offer(interact_id, drill) if skill else drill  # jams (#228)
	return {"prompt": "Needs a hydraulic spreader", "time": 0.0, "info_only": true,
		"hint": "Or drill the lock (loud), or bring the driver"}


func _use(peer: int) -> void:
	var tool: String = heist.carried_tool(peer)
	if tool == "drill":
		var skill = heist.get_skill_checks() if heist.has_method("get_skill_checks") else null
		var was_fresh: bool = skill != null and skill.drills.get(interact_id, {}).get("state", "") == "fresh"
		if skill and not skill.drill_use(interact_id, peer, DRILL_TIME):
			if was_fresh and skill.is_jammed(interact_id):
				heist.make_noise(global_position, NOISE_RADIUS)  # the jam: a loud clunk (the re-engage is quiet)
			return
		heist.make_noise(global_position, NOISE_RADIUS)
	heist.heist_event.emit("truck_opened", {"by": peer, "truck": interact_id, "empty": not loaded, "tool": tool})
	_open()


## Host: a clank while rocking a jammed drill free (#637, PuzzleHost checked
## it): PuzzleRock.CLANK_NOISE m at the lock; the bit stays stuck.
func puzzle_mistake(peer: int, puzzle: String, kind: String) -> void:
	var now := Time.get_ticks_msec()
	if puzzle == "rock" and kind == "clank" and now - _clank_ms >= CLANK_GAP_MS:  # not a guard lure on demand (#637 review)
		_clank_ms = now
		heist.make_noise(global_position, PuzzleRock.CLANK_NOISE)
		heist.heist_event.emit("drill_clank", {"by": peer, "target": interact_id})


## Host: the driver opened his truck for `by`.
func open_by_keyholder(by: int) -> void:
	if not multiplayer.is_server() or open or not heist.is_active():
		return
	heist.heist_event.emit("keyholder_opened", {"by": by, "door": interact_id})
	heist.heist_event.emit("truck_opened", {"by": by, "truck": interact_id, "empty": not loaded, "tool": ""})
	_open()
