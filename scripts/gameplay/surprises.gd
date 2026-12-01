class_name Surprises
extends Node
## Mid-heist surprises (#207): one per real heist, picked at random when it
## starts and fired FIRE_MIN..FIRE_MAX s in while the crew is still sneaking
## (skipped once the alarm is on).
## - patrol_car (PATROL_TIME): an alarm now brings the police in half the time.
## - shift_change (SHIFT_TIME): guards build suspicion at half rate.
## - power_flicker: every camera is dark for FLICKER_TIME (like the jammer).
## Rules: docs/superpowers/specs/2026-11-29-robbery-extras-design.md
##
## Not on the bank (but its original layout, seeds 0 and 1): there a bank
## night (bank_nights.gd) takes its place.
## Off for dev runs and the tutorial (`heist.surprises_enabled`), which need
## fixed timing, and on the training warehouse.

const NetUtil := preload("res://scripts/net_util.gd")

const IDS: Array[String] = ["patrol_car", "shift_change", "power_flicker"]
const FIRE_MIN := 45.0
const FIRE_MAX := 120.0
const PATROL_TIME := 30.0
const PATROL_FACTOR := 0.5
const SHIFT_TIME := 20.0
const SHIFT_FACTOR := 0.5
const FLICKER_TIME := 15.0

const DEFS := {
	"patrol_car": {"text": "A patrol car is cruising past: if the alarm goes now, the police are here in half the time"},
	"shift_change": {"text": "Shift change: the guards are distracted"},
	"power_flicker": {"text": "Power flicker: the cameras are down"},
}

var heist: Node

# --- Synced ----------------------------------------------------------------------
## The surprise in effect ("" for none), and seconds left on it.
var active := ""
var left := 0.0

# --- Host --------------------------------------------------------------------------
var planned := ""
var fire_at := 0.0
var _t := 0.0
var _fired := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	NetUtil.add_sync(self, [".:active", ".:left"])
	_rng.randomize()
	if heist != null and heist.has_signal("heist_started"):
		heist.heist_started.connect(plan)


func reset() -> void:
	active = ""
	left = 0.0
	planned = ""
	fire_at = 0.0
	_t = 0.0
	_fired = false


func enabled() -> bool:
	if heist == null or heist.get("surprises_enabled") != true or heist.level_id == "training":
		return false
	# The bank has a bank night instead (bank_nights.gd), but for the original layout.
	var nights = heist.get_nights() if heist.has_method("get_nights") else null
	return nights == null or not nights.replaces_surprises()


## Host, at the heist's start: pick this heist's surprise and when it comes.
func plan() -> void:
	reset()
	if not enabled() or not multiplayer.is_server():
		return
	planned = IDS[_rng.randi_range(0, IDS.size() - 1)]
	fire_at = _rng.randf_range(FIRE_MIN, FIRE_MAX)


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not heist.is_active():
		return
	step(delta)


## One host tick (public for tests).
func step(delta: float) -> void:
	_t += delta
	if not _fired and planned != "" and _t >= fire_at:
		_fired = true
		if heist.state == heist.State.CASING:
			fire(planned)
	if active != "":
		left = maxf(0.0, left - delta)
		if left <= 0.0:
			active = ""


## Host: set off surprise `id` now.
func fire(id: String) -> void:
	match id:
		"patrol_car":
			left = PATROL_TIME
		"shift_change":
			left = SHIFT_TIME
		"power_flicker":
			left = FLICKER_TIME
			for c in heist._cameras:
				c.jam(FLICKER_TIME)
		_:
			return
	active = id
	print("[heist] surprise: %s" % id)
	heist.heist_event.emit("surprise", {"id": id})


## How much of the usual police time an alarm raised now gives (patrol car).
func police_factor() -> float:
	return PATROL_FACTOR if active == "patrol_car" else 1.0


## How fast guards grow suspicious now (shift change).
func guard_focus() -> float:
	return SHIFT_FACTOR if active == "shift_change" else 1.0


## HUD lines (every peer).
func banner_lines() -> PackedStringArray:
	var out := PackedStringArray()
	if active != "" and heist != null and heist.is_active():
		out.append(tr(DEFS[active].text) + "  (%d s)" % int(ceil(left)))  # i18n-ignore (a number)
	return out
