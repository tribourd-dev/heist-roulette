extends RefCounted
## The plant room (PLT, vault level; vault routes #482, spec section 3a): the
## booth's maintenance key on a hook by the boilers. Take it (1 s, a KeyHook):
## key `maintenance_key`, which opens the control booth's back door from
## outside (GBKeyLocks), so layer 4's physical answer no longer needs someone
## inside the booth first.

const STOREY_Y := -7.4
## On the east wall, at hand height, clear of the crates.
const HOOK := Vector3(27.9, STOREY_Y + 1.5, -44.0)
const SIZE := Vector3(0.08, 0.35, 0.3)


static func build(lvl: GrandBankLevel) -> void:
	var hook := KeyHook.new()
	hook.key_id = "maintenance_key"
	hook.keyring = lvl.keyring
	lvl._add_scripted_obstacle(hook, "plt_key", "PLTKeyHook", HOOK, SIZE, Color(0.85, 0.7, 0.2))


## The scripted route run (--dev-vault-route-run): take the key off its hook.
static func drive(run, _step: Dictionary) -> void:
	await GBRoomSpot.drive_use(run, "plt_key", "PLT")
