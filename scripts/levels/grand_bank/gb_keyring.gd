class_name GBKeyring
extends Node
## The crew's keyring on the Grand Bank (stage 2, #352): the keys and badges
## the crew has taken. Several layers have a "social" answer that is really a
## key: the checkpoint guard's day-gate key, a staff badge for the man-trap,
## the president's and the cabinet's vault keys, the vault clerk's cage key.
##
## A fictional abstraction: once anyone in the crew has a key, the crew has it
## (no inventory slot, nothing to drop or hand over; the saboteur can use it
## too, which is the point of a deniable lever). Keys come from a hook on the
## wall (KeyHook), a desk drawer, or off someone frisked (GrandBankLevel.frisked).
##
## Host-authoritative; `keys` is synced so every peer's prompts agree.

const NetUtil := preload("res://scripts/net_util.gd")

## Every key, and what players call it (translated where shown).
const NAMES := {
	"day_gate_key": {"name": "the day-gate key"},
	"badge": {"name": "a staff badge"},
	"president_key": {"name": "the president's vault key"},
	"cabinet_key": {"name": "the cabinet's vault key"},
	"clerk_key": {"name": "the vault clerk's cage key"},
}

var heist: Node

# Synced
var keys := PackedStringArray()


func _ready() -> void:
	NetUtil.add_sync(self, [".:keys"])


func reset() -> void:
	keys = PackedStringArray()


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


static func name_of(id: String) -> String:
	return I18n.t(NAMES.get(id, {}).get("name", id))
