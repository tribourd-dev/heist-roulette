class_name VaultThermalLock
extends DrillWall
## The vault door's thermal lock (Grand Bank layer 5, the "thermal" lock;
## stage 2, #352): a long, hot drill (DrillHeat: ease off before it bucks; a
## friend can brace it). Through, it unlocks the door (GBVaultDoor); the wheel
## still has to be turned.

var door: GBVaultDoor


func _offer(peer: int) -> Dictionary:
	var o := super._offer(peer)
	if str(o.get("hold_action", "")).begins_with("drill:"):
		o.merge({"prompt": "Drill the vault's thermal lock"}, true)
	elif o.get("info_only", false):
		return {"prompt": "The vault's thermal lock: a thermal drill burns through it", "time": 0.0, "info_only": true}
	return o


func drilled_through(by: int) -> void:
	heist.heist_event.emit("vault_lock_drilled", {"by": by})
	heist.make_noise(global_position, NOISE_RADIUS)
	_open()
	if door != null:
		door.unlock("drill", by)
