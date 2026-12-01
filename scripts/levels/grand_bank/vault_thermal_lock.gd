class_name VaultThermalLock
extends DrillWall
## The vault door's thermal lock (Grand Bank layer 5, the "thermal" lock;
## stage 2, #352): a long, hot drill (DrillHeat: ease off before it bucks; a
## friend can brace it). Through, it unlocks the door (GBVaultDoor); the wheel
## still has to be turned.

var door: GBVaultDoor


func _offer(peer: int) -> Dictionary:
	var o := super._offer(peer)
	match str(o.get("prompt", "")):
		"Drill through the wall":
			o.prompt = "Drill the vault's thermal lock"
		"A thin wall: a thermal drill would get through":
			o.prompt = "The vault's thermal lock: a thermal drill burns through it"
	return o


func drilled_through(by: int) -> void:
	heist.heist_event.emit("vault_lock_drilled", {"by": by})
	heist.make_noise(global_position, NOISE_RADIUS)
	_open()
	if door != null:
		door.unlock("drill", by)
