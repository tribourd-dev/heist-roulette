class_name Negotiation
extends Node
## Hostage negotiation (#204). During the alarm, a tied civilian left outside
## the building (on the street, z > RELEASE_Z) is released to the police: the
## police timer gets RELEASE_TIME back, and the civilian leaves the level
## until Play again.
##
## The negotiator: DEMAND_DELAY s into the alarm, while anyone is tied up, the
## police demand a hostage within DEMAND_TIME. A release in time earns
## DEMAND_RELEASE_TIME instead; letting it run out costs DEMAND_PENALTY. A new
## demand follows DEMAND_GAP s after each one ends.
## Rules: docs/superpowers/specs/2026-11-29-robbery-extras-design.md
##
## Created by heist.gd. Decided on the host; the demand clock is synced for the HUD.

const NetUtil := preload("res://scripts/net_util.gd")

const RELEASE_Z := 1.0
const RELEASE_TIME := 15.0
const DEMAND_RELEASE_TIME := 25.0
const DEMAND_DELAY := 15.0
const DEMAND_TIME := 30.0
const DEMAND_GAP := 30.0
const DEMAND_PENALTY := 15.0
const BY_RANGE := 3.0

## The rules (heist.gd).
var heist: Node

# --- Synced ------------------------------------------------------------------------
## Seconds left on the negotiator's demand (0 = no demand running).
var demand_left := 0.0
## Hostages released this heist.
var released := 0

# --- Host only ---------------------------------------------------------------------
var _next_demand := 0.0
var _alarm_seen := false


func _ready() -> void:
	NetUtil.add_sync(self, [".:demand_left", ".:released"])


func reset() -> void:
	demand_left = 0.0
	released = 0
	_next_demand = 0.0
	_alarm_seen = false


## Is there a negotiator here? (Not in the training warehouse.)
func enabled() -> bool:
	return heist != null and (heist.level_id != "training" or heist.get("training_extras") == true)  # Field training (#280)


## Is `pos` outside, where a released hostage walks to the police?
static func is_outside(pos: Vector3) -> bool:
	return pos.z > RELEASE_Z


## HUD lines for the banner during the alarm (every peer).
func banner_lines() -> PackedStringArray:
	var out := PackedStringArray()
	if not enabled() or heist == null or not heist.is_alarm() or heist.is_assault():
		return out  # nothing left to negotiate once they storm in (#226)
	if demand_left > 0.0:
		out.append(tr("NEGOTIATOR: release a hostage out the front (%d s), or they move in early") % int(ceil(demand_left)))
	elif _tied_count() > 0:
		out.append(tr("Drag a tied hostage out the front to buy time"))
	return out


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not enabled() or not heist.is_alarm() or heist.is_assault():
		return  # once the police storm in (#226) there's nobody left to negotiate with
	step(delta)


## One host tick during the alarm (public for tests).
func step(delta: float) -> void:
	if not _alarm_seen:
		_alarm_seen = true
		_next_demand = DEMAND_DELAY
	for civ in heist.get_civilians():
		if is_instance_valid(civ) and civ.cstate == Civilian.CState.TIED and is_outside(civ.global_position) \
				and not _dragged(civ):
			_release(civ)
	if demand_left > 0.0:
		demand_left = maxf(0.0, demand_left - delta)
		if demand_left <= 0.0:
			heist.time_left = maxf(1.0, heist.time_left - DEMAND_PENALTY)
			_next_demand = DEMAND_GAP
			print("[heist] negotiator: deadline missed, -%d s" % DEMAND_PENALTY)
			heist.heist_event.emit("demand_failed", {})
		return
	_next_demand = maxf(0.0, _next_demand - delta)
	if _next_demand <= 0.0 and _tied_count() > 0:
		demand_left = DEMAND_TIME
		print("[heist] negotiator: release a hostage")
		heist.heist_event.emit("demand_made", {})


func _release(civ: Civilian) -> void:
	var demanded := demand_left > 0.0
	var add := DEMAND_RELEASE_TIME if demanded else RELEASE_TIME
	heist.time_left += add
	if demanded:
		demand_left = 0.0
		_next_demand = DEMAND_GAP
	released += 1
	var by := _nearest_player(civ.global_position)
	civ.release()
	print("[heist] hostage released: +%d s" % add)
	heist.heist_event.emit("hostage_released", {"by": by, "civilian": str(civ.name), "demanded": demanded})


func _tied_count() -> int:
	var n := 0
	for civ in heist.get_civilians():
		if is_instance_valid(civ) and civ.cstate == Civilian.CState.TIED:
			n += 1
	return n


## Someone has them in their arms (LimpBodies, the pick-up spec).
func _dragged(civ: Civilian) -> bool:
	var lb = heist.get_limp_bodies() if heist.has_method("get_limp_bodies") else null
	return lb != null and lb.carrier_of("civ:" + str(civ.name)) != 0


func _nearest_player(pos: Vector3) -> int:
	var best := 0
	var best_d := BY_RANGE
	for p in heist.get_free_players():
		var d := Vector2(p.global_position.x - pos.x, p.global_position.z - pos.z).length()
		if d <= best_d:
			best_d = d
			best = p.name.to_int()
	return best
