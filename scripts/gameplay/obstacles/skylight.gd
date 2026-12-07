class_name Skylight
extends Obstacle
## A skylight in a walkable roof (big maps, #259). The glass cutter takes the
## pane out quietly; without one you can kick it in, but the crash is heard
## (guards within NOISE_RADIUS come to look). Open, it's a drop into the room
## below (no harm done: there's no fall damage).

const CUT_TIME := 4.0
const SMASH_TIME := 1.0
const NOISE_RADIUS := 16.0


func _offer(peer: int) -> Dictionary:
	if heist.carried_tool(peer) == "glass_cutter":
		return {"prompt": "Cut the skylight", "time": CUT_TIME, "tool": "glass_cutter", "puzzle": "circle"}  # trace it (#631)
	return {"prompt": "Kick the skylight in (loud)", "time": SMASH_TIME, "hint": "A glass cutter opens it quietly"}


## Host: a crack while tracing the circle (#631, PuzzleHost checked it): a
## crack heard PuzzleCircle.CRACK_NOISE m round, where a kick is (_noise_at).
## The pane holds; never the alarm.
func puzzle_mistake(peer: int, puzzle: String, kind: String) -> void:
	if puzzle == "circle" and kind == "crack":
		heist.make_noise(_noise_at(), PuzzleCircle.CRACK_NOISE)
		heist.heist_event.emit("glass_crack", {"by": peer})


## Where the glass's noise is heard: in the room below, not on the roof.
func _noise_at() -> Vector3:
	return Vector3(global_position.x, global_position.y - Level.ROOF_Y, global_position.z)


func _use(peer: int) -> void:
	if heist.carried_tool(peer) == "glass_cutter":
		heist.heist_event.emit("skylight_cut", {"by": peer, "skylight": interact_id})
	else:
		heist.heist_event.emit("skylight_smashed", {"by": peer, "skylight": interact_id})
		# Heard in the room below, not on the roof (guards would walk round to it).
		heist.make_noise(_noise_at(), NOISE_RADIUS)
	_open()
