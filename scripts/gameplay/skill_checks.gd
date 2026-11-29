class_name SkillChecks
extends Node
## Interactions with a little skill (#228, audit P6). A child of heist.gd.
##
## Drill jams (host-authoritative, synced): at heist start the host decides,
## for each drill target (the vault, the safe, the trucks' locks), whether that
## drill will jam (JAM_CHANCE) and how far in (JAM_MIN..JAM_MAX). Drilling
## then runs to the jam point and stops: "The drill jammed!". Anyone holding
## the drill re-engages it (RE_ENGAGE_TIME). Within JAM_WINDOW seconds the
## rest of the drilling continues as normal; later, it costs LATE_PENALTY
## extra seconds. A drill jams at most once per target per heist, and a jam
## never fails the heist.
##
## Lockpick pins (the picker's own client, like every hold): the hold pauses
## at PINS points; a needle sweeps a gauge and a press of interact while it's
## inside the sweet spot sets the pin. A miss costs MISS_COST seconds of
## progress. The rules are here (pure); player.gd runs them, the HUD draws
## the gauge.

const NetUtil := preload("res://scripts/net_util.gd")

const JAM_CHANCE := 0.35
const JAM_MIN := 0.35
const JAM_MAX := 0.75
const JAM_WINDOW := 5.0
const RE_ENGAGE_TIME := 1.0
const LATE_PENALTY := 4.0

const PINS := 3
const ZONE := 0.24          # the sweet spot's width, as a fraction of the gauge
const NEEDLE_SPEED := 0.8   # full sweeps (0 -> 1) per second
const MISS_COST := 0.6      # seconds of progress lost on a miss

var heist: Node

## Synced: target -> {jam_at: float (0 = won't jam), state: "fresh"|"jammed"|"resume",
## left: float (jam window seconds left), late: bool}.
var drills := {}


func _ready() -> void:
	NetUtil.add_sync(self, [".:drills"])


# --- Pure rules (unit-tested) -------------------------------------------------------

## Where a drill jams (0..1 of the way), or 0 for no jam, from two rolls in [0, 1).
static func roll_jam(chance_roll: float, point_roll: float) -> float:
	if chance_roll >= JAM_CHANCE:
		return 0.0
	return lerpf(JAM_MIN, JAM_MAX, point_roll)


## Seconds of drilling left after re-engaging a drill that jammed at `jam_at`.
static func resume_time(base: float, jam_at: float, late: bool) -> float:
	return base * (1.0 - jam_at) + (LATE_PENALTY if late else 0.0)


## The needle's position (0..1) after `t` seconds at a pin: sweeps back and forth.
static func needle_at(t: float) -> float:
	var x := fmod(t * NEEDLE_SPEED, 2.0)
	return x if x <= 1.0 else 2.0 - x


## The sweet spot's centre for pin `pin` of lock `target` (the same for everyone).
static func zone_centre(target: String, pin: int) -> float:
	var h := absi(hash("%s:%d" % [target, pin]))
	return lerpf(ZONE / 2.0 + 0.05, 1.0 - ZONE / 2.0 - 0.05, float(h % 1000) / 999.0)


static func pin_hit(needle: float, centre: float) -> bool:
	return absf(needle - centre) <= ZONE / 2.0


## The hold progress (0..1) at which pin `i` (0-based) stops the pick.
static func pin_point(i: int) -> float:
	return float(i + 1) / float(PINS + 1)


# --- Host: drill jams ----------------------------------------------------------------

## Host: a fresh heist. Decide every drill target's jam from the layout seed,
## so a layout always jams the same way (replays, bug reports).
func reset(targets: Array[String], layout_seed: int) -> void:
	var out := {}
	var rng := RandomNumberGenerator.new()
	for t in targets:
		rng.seed = hash("%d:%s" % [layout_seed, t])
		var chance_roll := rng.randf()
		out[t] = {"jam_at": roll_jam(chance_roll, rng.randf()), "state": "fresh", "left": 0.0, "late": false}
	drills = out


## Every peer: what holding E on drill target `target` offers, given the normal
## offer `base` ({prompt, time, ...}) for carrying the drill there.
func drill_offer(target: String, base: Dictionary) -> Dictionary:
	var st: Dictionary = drills.get(target, {})
	var full: float = base.get("time", 0.0)
	if st.is_empty() or full <= 0.0:
		return base
	var out := base.duplicate()
	match st.state:
		"fresh":
			if st.jam_at > 0.0:
				out.time = full * st.jam_at
				out.bar_to = st.jam_at  # the bar shows the whole job, not just this part
		"jammed":
			out.prompt = tr("The drill jammed! Re-engage it (%d s before it costs time)") % int(ceil(st.left)) if st.left > 0.0 \
				else tr("The drill jammed! Re-engage it (it cooled down: slower now)")
			out.time = RE_ENGAGE_TIME
			out.erase("hint")
		"resume":
			out.time = resume_time(full, st.jam_at, st.late)
			out.bar_from = st.jam_at
	return out


## Host: `peer` finished holding E on drill target `target`. True when the
## drilling is really done (open it); false when it jammed or was re-engaged.
func drill_use(target: String, peer: int) -> bool:
	var st: Dictionary = drills.get(target, {})
	if st.is_empty():
		return true
	match st.state:
		"fresh":
			if st.jam_at > 0.0:
				_update(target, {"state": "jammed", "left": JAM_WINDOW})
				print("[heist] the drill jammed at %s (%d%%)" % [target, int(st.jam_at * 100)])
				heist.heist_event.emit("drill_jammed", {"by": peer, "target": target})
				return false
		"jammed":
			var late: bool = st.left <= 0.0
			_update(target, {"state": "resume", "late": late})
			print("[heist] drill re-engaged at %s%s" % [target, " (late)" if late else ""])
			heist.heist_event.emit("drill_restarted", {"by": peer, "target": target, "late": late})
			return false
	return true


func is_jammed(target: String) -> bool:
	return drills.get(target, {}).get("state", "") == "jammed"


func _update(target: String, changes: Dictionary) -> void:
	var d := drills.duplicate(true)
	d[target].merge(changes, true)
	drills = d  # a new dictionary, so the synchronizer sends it


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not heist.is_active():
		return
	for t: String in drills:
		var st: Dictionary = drills[t]
		if st.state == "jammed" and st.left > 0.0:
			# Whole seconds only go over the network (the prompt shows them).
			var left := maxf(0.0, st.left - delta)
			if ceil(left) != ceil(st.left) or left == 0.0:
				_update(t, {"left": left})
			else:
				st.left = left  # host-local until the next whole second
