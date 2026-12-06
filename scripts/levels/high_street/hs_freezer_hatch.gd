class_name HSFreezerHatch
extends Hatch
## The café freezer's floor hatch (#823): the Night Shift's way down into the
## old wine cellar, a ladder under it (HSLinks' FreezerHatchLadder). Boxes of
## frozen peas are stacked on it (HSCafeCrate): while anything loose rests on
## the leaf, it offers only "shift them off first"; once nothing does, anyone
## masked heaves it open (a short hold). The leaf swings up on its hinge
## (Hatch's lift) and a heavy-hinge event fires for the sound
## (Sfx "freezer_hatch_opened").
##
## Host-authoritative: `open` and `how` are Obstacle's synced state (late
## joiners get them with the level's syncs), Play again shuts it and puts the
## boxes back. No soft-lock: the boxes can't block anyone (nobody collides with
## physical bodies) and can always be picked up again; once open it stays open
## until Play again, so nothing can shut it on the crew below.

const OPEN_TIME := 1.2
## A heave and a clang: heard close by (m).
const HEAVE_NOISE := 4.0
## Loose things over the leaf (grown by this, m) and up to REST_HEIGHT over it hold it shut.
const REST_MARGIN := 0.2
const REST_HEIGHT := 2.5

## The opening (plan space, unmirrored) and its floor's height.
var rect := Rect2()
var floor_y := 0.0
## The level (plan space for the rest check).
var lvl: Level
## The boxes stacked on it: settled when one of them moves (HSCafeCrate.settle).
var boxes: Array = []
var _last := {}


## Host: how many loose things rest on the leaf now.
func blocked() -> int:
	return HSCafeCrate.resting_in(HSCafeCrate.loose_points(heist, lvl), rect, floor_y - 0.3, floor_y + REST_HEIGHT, REST_MARGIN)


func _offer(_peer: int) -> Dictionary:
	if blocked() > 0:
		return {"prompt": "Boxes on the hatch: shift them off first", "time": 0.0, "info_only": true}
	return {"prompt": "Heave the hatch open", "time": OPEN_TIME}


func _use(peer: int) -> void:
	if blocked() > 0:
		return  # something landed on it during the hold
	how = "hatch_heaved"
	print("[heist] freezer hatch heaved open")
	heist.heist_event.emit("freezer_hatch_opened", {"by": peer, "hatch": interact_id})
	heist.make_noise(global_position, HEAVE_NOISE)
	_open()


func _physics_process(_delta: float) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	_last = HSCafeCrate.settle(boxes, _last)


func reset() -> void:
	super.reset()
	_last = {}  # the boxes go home too: nothing to settle
