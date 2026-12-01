class_name VaultKeyhole
extends Obstacle
## One of the vault door's two keyholes (Grand Bank layer 5, the "keys" lock;
## stage 2, #352), one each side of the door, 4.8 m apart. Each needs its own
## key on the crew's keyring (GBKeyring): the president's or the cabinet's.
## Turn both within KEY_WINDOW seconds of each other and the door unlocks
## (GBVaultDoor). Two people: easy. Alone: turn one, run, turn the other.

const TURN_TIME := 1.0
const KEY_WINDOW := 3.5

var key_id := ""
var keyring: GBKeyring
var door: GBVaultDoor
var other: VaultKeyhole

## Host: heist seconds this key was last turned (-1: not yet).
var turned_at := -1.0


func reset() -> void:
	super.reset()
	turned_at = -1.0


## Were two turns at `a` and `b` (heist seconds; -1: none) together? Pure.
static func together(a: float, b: float) -> bool:
	return a >= 0.0 and b >= 0.0 and absf(a - b) <= KEY_WINDOW


func _offer(_peer: int) -> Dictionary:
	if door == null or door.unlocked:
		return {}
	if keyring == null or not keyring.has_key(key_id):
		return {"prompt": I18n.t("A keyhole: it wants %s") % GBKeyring.name_of(key_id), "time": 0.0, "info_only": true}
	return {"prompt": "Turn the key", "time": TURN_TIME, "hint": "Both keys must turn together"}


func _use(peer: int) -> void:
	if door == null or keyring == null or not keyring.has_key(key_id):
		return
	turned_at = float(heist.get("heist_seconds"))
	heist.heist_event.emit("vault_key_turned", {"by": peer, "key": key_id})
	if other != null and together(turned_at, other.turned_at):
		door.unlock("keys", peer)
	else:
		print("[heist] %s turned: the other key now" % key_id)


func _process(_delta: float) -> void:
	collision_layer = 1
