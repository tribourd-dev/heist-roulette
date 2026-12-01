class_name MasterClock
extends Obstacle
## The master clock on the mezzanine's north wall, over the hall (Grand Bank;
## stage 2, #352; spec section 5, set piece 8). Crank its hands forward (hold E,
## WIND_TIME, in full view of the hall) and every clock in the bank jumps
## (BankClock.wind): the time-lock gate opens now, and closing time comes
## sooner. Once a heist. The guards' reaction (one who sees you warns at once;
## for a minute, guards who look at a clock get suspicious) is stage 3's.

const WIND_TIME := 8.0

var clock: BankClock


func _offer(_peer: int) -> Dictionary:
	if clock == null or clock.was_wound():
		return {}
	return {"prompt": "Wind the master clock forward", "time": WIND_TIME, "hint": "Every clock in the bank jumps: the time lock opens now"}


func _use(peer: int) -> void:
	if clock != null and clock.wind(peer):
		how = "wound"
		open = true  # done: nothing more to offer (still drawn, still solid)


func _process(_delta: float) -> void:
	collision_layer = 1
