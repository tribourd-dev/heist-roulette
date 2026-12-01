class_name VaultDial
extends Safe
## The vault door's combination dial (Grand Bank layer 5, the "dial" lock;
## stage 2, #352): a safe cracked by ear (SafeEar: listen, catch the tumblers,
## the crew keeps quiet). Cracked, it unlocks the door (GBVaultDoor); the wheel
## still has to be turned.

var door: GBVaultDoor


func cracked(by: int) -> void:
	if open:
		return
	super.cracked(by)
	if door != null:
		door.unlock("dial", by)


## The branch manager (stage 3) knows the combination.
func open_by_keyholder(by: int) -> void:
	super.open_by_keyholder(by)
	if door != null:
		door.unlock("keyholder", by)
