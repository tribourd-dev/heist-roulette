class_name MasterClock
extends Obstacle
## The master clock on the mezzanine's north wall, over the hall (Grand Bank;
## stage 2, #352; spec section 5, set piece 8). Crank its hands forward (hold E,
## WIND_TIME, in full view of the hall) and every clock in the bank jumps
## (BankClock.wind): the time-lock gate opens 90 s later (BankClock.WIND_DELAY,
## #429: the works catch up), and closing time comes sooner. Once a heist. The guards' reaction (stage 4, #354): any guard who
## can see you at it as the hands jump warns at once, and for WATCH_TIME every
## guard is sharper (a clock that jumped is on everyone's mind: guard_focus).

const WIND_TIME := 8.0
const WATCH_TIME := 60.0
const WATCH_FOCUS := 1.5

var clock: BankClock
var _wound_at := -INF  # host: heist seconds when it was wound


func reset() -> void:
	super.reset()
	_wound_at = -INF


## Host (GrandBankLevel.guard_focus): how sharp the guards are now. Pure over the clock.
static func focus_at(wound_at: float, now: float) -> float:
	return WATCH_FOCUS if now - wound_at < WATCH_TIME else 1.0


func focus() -> float:
	return focus_at(_wound_at, float(heist.heist_seconds)) if heist != null else 1.0


func _offer(_peer: int) -> Dictionary:
	if clock == null or clock.was_wound():
		return {}
	return {"prompt": "Wind the master clock forward", "time": WIND_TIME, "hint": "Every clock in the bank jumps: the time lock opens 90 s later"}


func _use(peer: int) -> void:
	if clock != null and clock.wind(peer):
		how = "wound"
		open = true  # done: nothing more to offer (still drawn, still solid)
		_wound_at = float(heist.heist_seconds)
		var p: Node3D = heist.get_player(peer)
		for g in heist.get_guards():
			if p != null and is_instance_valid(g) and not g.is_out() and g.can_spot(p):
				g.suspicion = 1.0  # caught at it: he warns at once
				print("[setpiece] %s saw %d at the master clock" % [g.name, peer])


func _process(_delta: float) -> void:
	collision_layer = 1
