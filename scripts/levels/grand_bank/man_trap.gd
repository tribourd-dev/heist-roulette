class_name ManTrap
extends Node
## The man-trap (Grand Bank layer 4, B2 (0, -34); stage 2, #352): a 4 x 4 m
## box between the gate hall and the rotunda, with a door at each end
## (ManTrapDoor), never both open, except by the answers that hold them.
##
## Cycling it: one person (or one cart) at a time. A cycle opens the entry door
## for DOOR_TIME, shuts it, then, with at most one occupant inside, opens the
## other door for DOOR_TIME and shuts it. Two in it (two people, or a person
## and the cart) and neither door opens: a buzzer sounds (BUZZ_RADIUS) and
## they have to back out (the inside button opens the door they came in by).
##
## Who can cycle it:
## - from the gate hall: a staff badge on the crew's keyring (GBKeyring);
## - from the rotunda: anyone (the way out is free);
## - from inside it: anyone, back the way they came (no soft-lock).
## Holding both doors open: the man-trap's panel with the jammer or the laptop
## (HOLD_TIME, GBTerminal -> hold_both), or a hand kept on the override in the
## control booth (ManTrapOverride; a held-up booth guard does the same: stage 3
## calls set_guard_override). A door never shuts on someone in its doorway.
##
## Host-authoritative: the doors' `open` is synced by each door; `state` and
## `hold_left` here, for the prompts.

const NetUtil := preload("res://scripts/net_util.gd")

const DOOR_TIME := 3.0
const HOLD_TIME := 60.0
const BUZZ_RADIUS := 6.0
const SWIPE_TIME := 1.0
const BUTTON_TIME := 0.5
## A door waits while anyone (or the cart) is this close to it.
const DOORWAY := 1.1
## The inside button's prompts (translated where shown).
const OPEN_TEXT := "Open this door"
const BACK_OUT_TEXT := "Open this door (back out)"

enum State { IDLE, ENTER, EXIT, STUCK, HOLD }

var heist: Node
var keyring: GBKeyring
## The door on the gate hall's side and the one on the rotunda's.
var door_out: Node3D
var door_in: Node3D
## The box between them (level space, mirrored).
var area := AABB()
## The bullion cart (BullionCart), counted as an occupant; may be null.
var cart: Node3D

# Synced
var state := State.IDLE
var hold_left := 0.0

## Who holds the booth's override (0 = nobody; synced for their prompt).
var override_by := 0
## Which door the people inside came in by: 0 the gate hall's, 1 the rotunda's.
var came_in := 0

## Host: the cycle's entry and exit doors, and time left in this step.
var _entry: Node3D
var _exit: Node3D
var _t := 0.0
## Host: the booth guard holds the override (stage 3).
var guard_override := false


func _ready() -> void:
	NetUtil.add_sync(self, [".:state", ".:hold_left", ".:override_by", ".:came_in"])


func reset() -> void:
	state = State.IDLE
	hold_left = 0.0
	_entry = null
	_exit = null
	_t = 0.0
	override_by = 0
	came_in = 0
	guard_override = false
	if door_out:
		door_out.open = false
	if door_in:
		door_in.open = false


# --- Pure rules (unit-tested) -------------------------------------------------------

## May a cycle's exit door open with `occupants` inside (people and the cart)?
static func may_pass(occupants: int) -> bool:
	return occupants <= 1


# --- Every peer: what a door offers ------------------------------------------------------

## Which side of the trap is `pos` on: "trap", "out" (the gate hall) or "in" (the rotunda).
func side_of(pos: Vector3) -> String:
	if Storey.in_area(area, pos + Vector3(0, 0.5, 0)):
		return "trap"
	var c := area.get_center()
	var to_out := door_out.global_position - c
	return "out" if (pos - c).dot(to_out) > 0.0 else "in"


func offer(door: Node3D, peer: int) -> Dictionary:
	if state == State.HOLD or _held():
		return {}
	var p: Node3D = heist.get_player(peer)
	if p == null:
		return {}
	if state == State.ENTER or state == State.EXIT:
		return {"prompt": "The man-trap is cycling: one at a time", "time": 0.0, "info_only": true}
	var side := side_of(p.global_position)
	if side == "trap":
		# The way you came in always opens (no soft-lock); the way on only with
		# one inside (no two-at-a-time by the back door).
		if door == back_door():
			return {"prompt": BACK_OUT_TEXT if state == State.STUCK else OPEN_TEXT, "time": BUTTON_TIME}
		if state == State.STUCK or not may_pass(occupants()):
			return {"prompt": "Too many in here: back out the way you came", "time": 0.0, "info_only": true}
		return {"prompt": OPEN_TEXT, "time": BUTTON_TIME}
	if state == State.STUCK:
		return {"prompt": "Buzz! Too many in the man-trap: they have to back out", "time": 0.0, "info_only": true}
	if door == door_in and side == "in":
		return {"prompt": "Press to go through (one at a time)", "time": BUTTON_TIME}
	if door == door_out and side == "out":
		if keyring != null and keyring.has_pass("man_trap") != "":  # a badge, a VIP's hat, an inspection order (#462)
			return {"prompt": I18n.t("Swipe %s (one at a time)") % GBKeyring.name_of(keyring.has_pass("man_trap")), "time": SWIPE_TIME}
		return {"prompt": "The man-trap: a staff badge cycles it", "time": 0.0, "info_only": true,
			"hint": "Or hold both doors open from its panel"}
	return {}


## The door the people inside came in by (the gate hall's if nobody knows).
func back_door() -> Node3D:
	return door_in if came_in == 1 else door_out


## Host: `peer` used `door` (offer() already checked, and again here).
func use(door: Node3D, peer: int) -> void:
	var p: Node3D = heist.get_player(peer)
	if p == null:
		return
	if side_of(p.global_position) == "trap":
		if door != back_door() and (state == State.STUCK or not may_pass(occupants())):
			return
		_open_back(door, peer)
		return
	start_cycle(door, peer)


## Host: a cycle from `entry`'s side.
func start_cycle(entry: Node3D, by := 0) -> void:
	if state != State.IDLE:
		return
	_entry = entry
	_exit = door_in if entry == door_out else door_out
	came_in = 0 if entry == door_out else 1
	state = State.ENTER
	_t = DOOR_TIME
	entry.open = true
	heist.heist_event.emit("mantrap_cycled", {"by": by, "from": "out" if entry == door_out else "in"})


## Host: from inside, open `door` (back out, or on through when idle).
func _open_back(door: Node3D, by: int) -> void:
	if state != State.IDLE and state != State.STUCK:
		return
	_entry = door
	_exit = null
	state = State.EXIT
	_t = DOOR_TIME
	door.open = true
	heist.heist_event.emit("mantrap_released", {"by": by})


## Host: the man-trap's panel (GBTerminal: "laptop" or "jammer"): both doors open.
func hold_both(why: String, by := 0) -> void:
	state = State.HOLD
	hold_left = HOLD_TIME
	door_out.open = true
	door_in.open = true
	print("[heist] the man-trap is held open (%s, %d s)" % [why, int(HOLD_TIME)])
	heist.heist_event.emit("mantrap_held", {"by": by, "how": why})


## Host (stage 3): the held-up booth guard keeps a hand on the override, or lets go.
func set_guard_override(on: bool) -> void:
	guard_override = on


func _held() -> bool:
	return override_by != 0 or guard_override


## Occupants inside the trap now: players, and the cart.
func occupants() -> int:
	var n := 0
	for p: Node3D in heist.get_players():
		if Storey.in_area(area, p.global_position + Vector3(0, 0.5, 0)):
			n += 1
	if cart != null and Storey.in_area(area, cart.global_position + Vector3(0, 0.5, 0)):
		n += 1
	return n


func _blocked(door: Node3D) -> bool:
	for p: Node3D in heist.get_players():
		if Storey.near(p.global_position, door.global_position, DOORWAY):
			return true
	return cart != null and Storey.near(cart.global_position, door.global_position, DOORWAY)


## Host: shut `door` unless someone stands in it. True once shut.
func _shut(door: Node3D) -> bool:
	if door == null or not door.open:
		return true
	if _blocked(door):
		return false
	door.open = false
	return true


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not heist.is_active() or door_out == null:
		return
	if override_by != 0:
		var p: Node3D = heist.get_player(override_by)
		if p == null or not heist.can_act(override_by):
			override_by = 0
	if _held():
		door_out.open = true
		door_in.open = true
		state = State.HOLD
		hold_left = 0.0  # let go, they shut (once nobody stands in them)
		return
	match state:
		State.HOLD:
			hold_left = maxf(0.0, hold_left - delta)
			if hold_left <= 0.0:
				var a := _shut(door_out)  # each on its own: one blocked doorway
				var b := _shut(door_in)  # mustn't keep the other one open
				if a and b:
					state = State.IDLE
		State.ENTER:
			_t -= delta
			if _t > 0.0 or not _shut(_entry):
				return
			var n := occupants()
			if not may_pass(n):
				state = State.STUCK
				print("[heist] man-trap: %d inside, neither door opens (buzz)" % n)
				heist.make_noise(area.get_center(), BUZZ_RADIUS)
				heist.heist_event.emit("mantrap_squeezed", {"occupants": n, "spot": area.get_center()})  # the buzzer sounds there (#444)
				return
			state = State.EXIT
			_entry = _exit
			_exit = null
			_t = DOOR_TIME
			_entry.open = true
		State.EXIT:
			_t -= delta
			if _t <= 0.0 and _shut(_entry):
				state = State.IDLE
				_entry = null
