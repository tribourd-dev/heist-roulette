class_name FalseAlarmDesk
extends Obstacle
## The control room's false-alarm desk (Grand Bank stage 3, #353; spec section
## 4, "One false alarm per run"). Within CALL_OFF_WINDOW of the alarm going off,
## a CALL_OFF_TIME hold at the desk calls it off ("Sorry, wrong button"): the
## police timer stops and everyone calms down (heist.cancel_alarm, the call-off
## the tutorial uses), but the guards stay on edge for EDGY_TIME (they notice
## faster: GrandBankLevel.guard_focus). Once a run. It makes the security wing
## worth a player's time before anything goes wrong.

const CALL_OFF_WINDOW := 40.0
const CALL_OFF_TIME := 4.0
const EDGY_TIME := 60.0
## How much faster guards notice while on edge.
const EDGY_FOCUS := 1.5
const PROMPT_TEXT := "Call off the alarm: \"Sorry, wrong button\""
const LATE_TEXT := "Too late to call it a false alarm"

## Host: seconds since the alarm went off (-1: no alarm), and since the call-off.
var alarm_age := -1.0
var edgy_left := 0.0


func reset() -> void:
	super.reset()
	alarm_age = -1.0
	edgy_left = 0.0


func _offer(_peer: int) -> Dictionary:
	if not heist.is_alarm() or heist.is_assault():
		return {}
	if alarm_age > CALL_OFF_WINDOW:
		return {"prompt": LATE_TEXT, "time": 0.0, "info_only": true}
	return {"prompt": PROMPT_TEXT, "time": CALL_OFF_TIME}


func _use(peer: int) -> void:
	if not heist.is_alarm() or alarm_age > CALL_OFF_WINDOW:
		return
	heist.cancel_alarm()
	open = true  # once a run
	edgy_left = EDGY_TIME
	heist.heist_event.emit("false_alarm", {"by": peer})
	print("[heist] the alarm was called off at the desk: sorry, wrong button")


## The guards' focus while on edge (1 otherwise).
func focus() -> float:
	return EDGY_FOCUS if edgy_left > 0.0 else 1.0


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server():
		return
	edgy_left = maxf(0.0, edgy_left - delta)
	if heist.is_alarm():
		alarm_age = maxf(alarm_age, 0.0) + delta
	else:
		alarm_age = -1.0


## The desk stays a desk once used (Obstacle hides what it opens).
func _process(_delta: float) -> void:
	collision_layer = 1
