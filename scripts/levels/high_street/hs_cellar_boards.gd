class_name HSCellarBoards
extends Obstacle
## The wine cellar's boarded-up doorway into the forgotten coal workings
## (#823). It hides behind a wine rack (HSCafeCrate "wine_rack"): while
## anything loose stands in front of it, it offers nothing at all (it's a wall
## with a rack against it). The tells it's there: coal dust on the floor
## running under the rack, scrape marks where the rack has been dragged
## before, and a cobweb that sways in the draught from the gap. Shift the rack
## and anyone masked pulls the boards off (a hold, a little noise); the planks
## drop on the floor and the doorway stands open.
##
## Host-authoritative: Obstacle's synced `open`, reset by Play again (the rack
## goes back too). No soft-lock: the rack never blocks a body and can always be
## shifted again; open, the doorway stays open until Play again.

const PRY_TIME := 2.5
## Planks squealing off old nails: heard this far (m).
const NOISE_RADIUS := 5.0
## The cobweb's sway in the draught (rad, per second).
const SWAY := 0.25
const SWAY_RATE := 1.7

## The strip in front of the boards (plan space, unmirrored) that must be clear, and its floor's height.
var front := Rect2()
var floor_y := 0.0
var lvl: Level
## The rack and barrels in the cellar: settled when one moves (HSCafeCrate.settle).
var movables: Array = []
var _last := {}
var _t := 0.0


## Host: how many loose things stand in front of the boards.
func blocked() -> int:
	return HSCafeCrate.resting_in(HSCafeCrate.loose_points(heist, lvl), front, floor_y - 0.3, floor_y + 2.5)


## Hidden: nothing to offer while the rack (or anything) stands in front.
func get_interaction(target: String, peer: int) -> Dictionary:
	if blocked() > 0:
		return {}
	return super.get_interaction(target, peer)


func _offer(_peer: int) -> Dictionary:
	return {"prompt": "Pull the boards off", "time": PRY_TIME, "hint": "There's a draught behind them"}


func _use(peer: int) -> void:
	if blocked() > 0:
		return
	how = "boards_pulled"
	print("[heist] cellar boards pulled off")
	heist.heist_event.emit("cellar_boards_pulled", {"by": peer, "boards": interact_id})
	heist.make_noise(global_position, NOISE_RADIUS)
	_open()


func _physics_process(_delta: float) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	_last = HSCafeCrate.settle(movables, _last)


## Every peer: the planks on the wall while shut, on the floor once pulled; the cobweb sways.
func _process(delta: float) -> void:
	collision_layer = 0 if open else 1
	var mesh := get_node_or_null("Mesh") as Node3D
	if mesh:
		mesh.visible = not open
	var loose := get_node_or_null("LooseBoards") as Node3D
	if loose:
		loose.visible = open
	_t += delta
	var web := get_node_or_null("Cobweb") as Node3D
	if web:
		web.rotation.x = sin(_t * SWAY_RATE) * SWAY


func reset() -> void:
	super.reset()
	_last = {}  # the rack and barrels go home too: nothing to settle
