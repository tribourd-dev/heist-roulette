class_name TimeLockGate
extends DrillWall
## The time-lock gate (Grand Bank layer 3, B2 (0, -40); stage 2, #352): a
## 3 m steel gate between the lower lobby and the gate hall, run by the bank's
## clock (BankClock). It opens by itself in tonight's windows and shuts again
## after them; at night it stays sealed.
##
## Answers:
## - wait for the window (it's on every wall clock), or wind the master clock
##   (MasterClock): it opens 90 s later (BankClock.WIND_DELAY, #429);
## - the laptop on its controller in the server room, upstairs (GBTerminal):
##   open for good;
## - the thermal drill on the gate itself (DrillHeat, as a DrillWall: loud);
## - the thermal charge on its lock box (TimeLockCharge: bright and loud);
## - from inside (the hoist shaft comes out there), the release lever.
## Forced any of those ways, it stays open. A window shutting never closes it
## on someone standing in it, and the inside release means a shut gate never
## locks anyone in.

const RELEASE_TIME := 0.6
## It waits while anyone stands this close.
const DOORWAY := 2.0
## What else opens it (a prompt's hint: translated where shown).
const TOOLS_HINT_TEXT := "The laptop on its controller, a drill or a thermal charge would open it"

var clock: BankClock
## Unit vector from the gate towards the inside (the gate hall; level space).
var inside := Vector3(0, 0, 1)

# Synced
var forced := false

var _was_window := false


func _ready() -> void:
	super._ready()
	NetUtil.add_sync(self, [".:forced"])


func reset() -> void:
	super.reset()
	forced = false
	_was_window = false


func _offer(peer: int) -> Dictionary:
	var p: Node3D = heist.get_player(peer)
	if p != null and PushBarDoor.from_inside(global_position, inside, p.global_position):
		return {"prompt": "Pull the inside release", "time": RELEASE_TIME}
	if heist.carried_tool(peer) == "drill" or int(heist.get_drill_heat().jobs.get(interact_id, {}).get("by", 0)) != 0:
		var o := super._offer(peer)
		if str(o.get("hold_action", "")).begins_with("drill:"):
			o.merge({"prompt": "Drill the time-lock gate"}, true)
		return o
	if clock != null:
		var wait := clock.seconds_to_window()
		var line := I18n.t("Time-locked: sealed for the night") if wait == INF else I18n.t("Time-locked: opens in %d s") % ceili(wait)
		return {"prompt": line, "time": 0.0, "info_only": true, "hint": TOOLS_HINT_TEXT}
	return {"prompt": "Time-locked", "time": 0.0, "info_only": true, "hint": TOOLS_HINT_TEXT}


func _use(peer: int) -> void:
	var p: Node3D = heist.get_player(peer)
	if p != null and PushBarDoor.from_inside(global_position, inside, p.global_position):
		force("release", peer)
		return
	super._use(peer)  # a scripted drill


## Host (DrillHeat): the drill is through.
func drilled_through(by: int) -> void:
	heist.make_noise(global_position, NOISE_RADIUS)
	force("drill", by)


## Host: opened for good (`why`: "laptop", "drill", "charge", "release").
func force(why: String, by := 0) -> void:
	if not multiplayer.is_server() or forced:
		return
	forced = true
	how = why
	print("[heist] the time-lock gate is open for good (%s)" % why)
	heist.heist_event.emit("timelock_forced", {"by": by, "how": why})
	_open()


## Host: follow the clock's windows (edges only, so a forced or test-opened
## gate stays as it is).
func _physics_process(_delta: float) -> void:
	if heist == null or clock == null or not multiplayer.is_server() or not heist.is_active() or forced:
		return
	var window := clock.window_open()
	if window == _was_window:
		return
	if window:
		_was_window = true
		if not open:
			how = "window"
			print("[heist] the time lock opened (%s)" % BankClock.face(clock.bank_time()))
			heist.heist_event.emit("timelock_opened", {"spot": global_position})  # the bolts clunk there (#444)
			_open()
	elif not _someone_in_doorway():
		_was_window = false
		if open:
			print("[heist] the time lock shut (%s)" % BankClock.face(clock.bank_time()))
			heist.heist_event.emit("timelock_shut", {})
			open = false
			how = ""


func _someone_in_doorway() -> bool:
	for p: Node3D in heist.get_players():
		if Storey.near(p.global_position, global_position, DOORWAY):
			return true
	return false
