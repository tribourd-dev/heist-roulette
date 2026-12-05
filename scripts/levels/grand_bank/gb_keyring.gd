class_name GBKeyring
extends Node
## The crew's keyring on the Grand Bank (stage 2, #352): the keys and badges
## the crew has taken. Several layers have a "social" answer that is really a
## key: the checkpoint guard's day-gate key, a staff badge for the man-trap,
## the president's and the cabinet's vault keys, the vault clerk's cage key.
##
## The crew's notebook (vault routes, #462): `notes`, the facts the crew has
## found (a digit of the combination, a locker number, a code, a time), and the
## key passes: PASSES says which gates each key opens (GBKeyLocks offers "Open
## with ..." on them; the man-trap takes any of its passes).
##
## A fictional abstraction: once anyone in the crew has a key or a note, the
## crew has it (no inventory slot, nothing to drop or hand over; the saboteur
## can use it too, which is the point of a deniable lever). Keys come from a
## hook on the wall (KeyHook), a desk drawer, or off someone frisked
## (GrandBankLevel.frisked); notes from whatever a room's script reads.
##
## Host-authoritative; `keys` and `notes` are synced so every peer's prompts agree.

const NetUtil := preload("res://scripts/net_util.gd")

## Every key, and what players call it (translated where shown).
const NAMES := {
	"day_gate_key": {"name": "the day-gate key"},
	"badge": {"name": "a staff badge"},
	"staff_badge": {"name": "a staff badge"},
	"cage_key": {"name": "the counting room's cage key"},  # the High Street Branch's (HSRoomRoles, #607)  # the High Street Branch's (HSRoomRoles, #607)
	"president_key": {"name": "the president's vault key"},
	"cabinet_key": {"name": "the cabinet's vault key"},
	"clerk_key": {"name": "the vault clerk's cage key"},
	"engineer_card": {"name": "the engineer's maintenance card"},
	"appointment_slip": {"name": "an approved appointment slip"},
	"vip_pass": {"name": "Mr Fennimore's bowler hat"},
	"inspection_order": {"name": "a vault inspection order"},
	"maintenance_key": {"name": "the plant room's maintenance key"},
	"override_key": {"name": "the man-trap's override key"},
	"cuff_keys": {"name": "the cuff keys"},
}

## Every note (a fact in the crew's notebook), and what players call it.
const NOTES := {
	"digit_1": {"name": "a digit of the combination"},
	"digit_2": {"name": "a digit of the combination"},
	"digit_3": {"name": "the Founder's digit"},
	"dial_manual": {"name": "the vault maker's manual"},
	"locker_no": {"name": "the badge locker's number"},
	"timelock_code": {"name": "the time-lock override code"},
	"override_code": {"name": "the time lock's override code"},  # the High Street Branch's (HSRoomRoles, #607)
	"inspection_time": {"name": "when the vault inspection is"},
}

## Key passes (spec section 2): key -> the gates (obstacle ids, or "man_trap") it opens.
const PASSES := {
	"engineer_card": ["hoist_gate", "hoist_gate_b1"],
	"maintenance_key": ["booth_door"],
	"cuff_keys": ["clink_door"],
	"badge": ["man_trap"],
	"vip_pass": ["man_trap"],
	"inspection_order": ["man_trap"],
	"override_key": ["mantrap_override"],
}

var heist: Node

# Synced
var keys := PackedStringArray()
var notes := PackedStringArray()


func _ready() -> void:
	NetUtil.add_sync(self, [".:keys", ".:notes"])


func reset() -> void:
	keys = PackedStringArray()
	notes = PackedStringArray()


func has_key(id: String) -> bool:
	return id in keys


## Host: the crew took key `id` (by `by`). False if they already had it.
func give(id: String, by := 0) -> bool:
	if id == "" or has_key(id):
		return false
	var k := keys.duplicate()
	k.append(id)
	keys = k
	print("[keys] the crew has %s" % id)
	if heist != null:
		heist.heist_event.emit("key_taken", {"by": by, "key": id})
	return true


func has_note(id: String) -> bool:
	return id in notes


## Host: the crew found note `id` (by `by`). False if they already had it.
func give_note(id: String, by := 0) -> bool:
	if id == "" or has_note(id):
		return false
	var n := notes.duplicate()
	n.append(id)
	notes = n
	print("[keys] the crew noted %s" % id)
	if heist != null:
		heist.heist_event.emit("note_taken", {"by": by, "note": id})
	return true


## The first key the crew holds that opens `gate_id` (PASSES), or "".
func has_pass(gate_id: String) -> String:
	return pass_for(keys, gate_id)


## The first of `held` that opens `gate_id`, or "". Pure.
static func pass_for(held: PackedStringArray, gate_id: String) -> String:
	for id: String in PASSES:
		if gate_id in PASSES[id] and id in held:
			return id
	return ""


static func name_of(id: String) -> String:
	return I18n.t(NAMES.get(id, {}).get("name", id))


static func note_name(id: String) -> String:
	return I18n.t(NOTES.get(id, {}).get("name", id))
