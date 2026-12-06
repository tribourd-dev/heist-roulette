class_name GBDoor
extends PushBarDoor
## A locked door on the Grand Bank's way to the vault (stage 2, #352): the
## STAFF ONLY doors of the staff line (layer 1) and the day gate (layer 2).
##
## From the `inside` side anyone pushes it open (PushBarDoor): no gate shuts
## anyone in. From outside, its answers, whichever the level switched on:
## - lockpicks (`picks`): quiet, a springy-pin puzzle (#629);
## - a cloned key card (`card_outside`, KeycardDoor): quiet;
## - a key on the crew's keyring (`key_id`, GBKeyring): quiet;
## - a keyholder walked here (open_by_keyholder: the branch manager, the head
##   teller; their NPCs are stage 3's);
## - a terminal hacked elsewhere (open_by: the checkpoint's laptop);
## - force (`force`): loud.
## Once opened it stays open, like every door on the small maps.
##
## A swing door a member of staff walks through stands open for
## open_for_staff()'s few seconds, then swings shut: follow them through (the
## spec's social answer; the staff who do it are stage 3's).

const PICK_TIME := 3.0
const KEY_TIME := 1.0
## A staff swing door stands open this long behind them.
const STAFF_SWING := 3.0
## What it says it needs (translated where shown).
const PICKS_TEXT := "Lockpicks open it quietly"
const CARD_TEXT := "A cloned keycard opens it quietly"
const LOCKED_HINT_TEXT := "Locked: there is another way"
## Nobody is let shut in it: it waits while anyone stands this close to it.
const DOORWAY := 1.0

var picks := true
var key_id := ""
var keyring: GBKeyring
var force := true

## Host: seconds left of a staff member's swing (0: not swinging).
var _staff_left := 0.0


func reset() -> void:
	super.reset()
	_staff_left = 0.0


func _offer(peer: int) -> Dictionary:
	var p: Node3D = heist.get_player(peer)
	if p != null and from_inside(global_position, inside, p.global_position):
		return {"prompt": PUSH_TEXT, "time": PUSH_TIME}
	if key_id != "" and keyring != null and keyring.has_key(key_id):
		return {"prompt": I18n.t("Unlock it with %s") % GBKeyring.name_of(key_id), "time": KEY_TIME}
	var item = heist.carried_item(peer)
	if card_outside and item != null and item.get("tool_id") == "keycard_cloner" and item.card:
		return {"prompt": "Swipe the cloned card", "time": SWIPE_TIME}
	if picks and heist.carried_tool(peer) == "lockpicks":
		return {"prompt": "Pick the lock", "time": PICK_TIME, "puzzle": "pins", "tool": "lockpicks"}  # springy pins (#629)
	if force:
		return {"prompt": "Force the door (loud)", "time": FORCE_TIME, "hint": _hint()}
	return {"prompt": _hint(), "time": 0.0, "info_only": true}


func _hint() -> String:
	if picks:
		return PICKS_TEXT
	if card_outside:
		return CARD_TEXT
	return LOCKED_HINT_TEXT


func _use(peer: int) -> void:
	var p: Node3D = heist.get_player(peer)
	var data := {"by": peer, "door": interact_id}
	if p != null and from_inside(global_position, inside, p.global_position):
		heist.heist_event.emit("push_bar_opened", data)
		how = "pushed"
	elif key_id != "" and keyring != null and keyring.has_key(key_id):
		heist.heist_event.emit("door_unlocked", data)
		how = "key"
	else:
		var item = heist.carried_item(peer)
		if card_outside and item != null and item.get("tool_id") == "keycard_cloner" and item.card:
			item.card = false  # one load, one door
			heist.heist_event.emit("keycard_door_opened", data)
			how = "card"
		elif picks and heist.carried_tool(peer) == "lockpicks":
			heist.heist_event.emit("door_picked", data)
			how = "picked"
		elif force:
			heist.heist_event.emit("keycard_door_forced", data)
			heist.make_noise(global_position, NOISE_RADIUS)
			how = "forced"
		else:
			return
	print("[heist] %s opened (%s)" % [interact_id, how])
	_staff_left = 0.0
	_open()


## Host: opened from somewhere else (`how`: "laptop" at a terminal, "release").
func open_by(why: String, by := 0) -> void:
	if not multiplayer.is_server() or open:
		return
	how = why
	_staff_left = 0.0
	print("[heist] %s opened (%s)" % [interact_id, why])
	heist.heist_event.emit("door_opened_remotely", {"by": by, "door": interact_id, "how": why})
	_open()


## Host: the keyholder opened it for `by` (KeycardDoor), for good.
func open_by_keyholder(by: int) -> void:
	if _staff_left > 0.0:
		_staff_left = 0.0  # swinging behind staff: now it stays open
		how = "keyholder"
		return
	if not open:
		how = "keyholder"
	super.open_by_keyholder(by)


## Host: a member of staff walks through (stage 3's staff call this): it stands
## open for STAFF_SWING and swings shut behind them, unless it was opened for good.
func open_for_staff() -> void:
	if not multiplayer.is_server() or (open and _staff_left <= 0.0):
		return
	_staff_left = STAFF_SWING
	open = true


func _physics_process(delta: float) -> void:
	if _staff_left <= 0.0 or not multiplayer.is_server():
		return
	_staff_left = maxf(0.0, _staff_left - delta)
	if _staff_left > 0.0:
		return
	if _someone_in_doorway():
		_staff_left = 0.25  # wait for them
		return
	open = false


func _someone_in_doorway() -> bool:
	if heist == null:
		return false
	for p: Node3D in heist.get_players():
		if Storey.near(p.global_position, global_position, DOORWAY + 0.5):
			return true
	return false
