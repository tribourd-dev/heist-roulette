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
## progress. Once the pick has reached a pin, letting go of E pauses it rather
## than starting over (pressing is how you set pins). The spots and the
## needle's start vary with the layout seed. The rules are here (pick_step,
## pure); player.gd runs them, the HUD draws the gauge.

const NetUtil := preload("res://scripts/net_util.gd")

const JAM_CHANCE := 0.35
const JAM_MIN := 0.35
const JAM_MAX := 0.75
const JAM_WINDOW := 5.0
const RE_ENGAGE_TIME := 1.0
const LATE_PENALTY := 4.0
## Extra seconds the host allows on top of the shown window: the request only
## arrives after the RE_ENGAGE_TIME hold and a network trip.
const WINDOW_GRACE := 0.75
## A drilling request may arrive at most this much sooner than its hold takes
## (anything quicker is a stale or forged request, and is ignored).
const HOLD_TOLERANCE := 0.5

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


## The sweet spot's centre for pin `pin` of lock `target` on layout `layout_seed`.
static func zone_centre(target: String, pin: int, layout_seed := 0) -> float:
	var h := absi(hash("%s:%d:%d" % [target, pin, layout_seed]))
	return lerpf(ZONE / 2.0 + 0.05, 1.0 - ZONE / 2.0 - 0.05, float(h % 1000) / 999.0)


## Where the needle's sweep starts (seconds into needle_at) for that pin.
static func needle_start(target: String, pin: int, layout_seed := 0) -> float:
	var h := absi(hash("needle:%s:%d:%d" % [target, pin, layout_seed]))
	return float(h % 1000) / 1000.0 * 2.0 / NEEDLE_SPEED


static func pin_hit(needle: float, centre: float) -> bool:
	return absf(needle - centre) <= ZONE / 2.0


## The hold progress (0..1) at which pin `i` (0-based) stops the pick.
static func pin_point(i: int) -> float:
	return float(i + 1) / float(PINS + 1)


## One frame of picking a lock (pure, player.gd runs it). `s` is
## {hold, pins_set, pin_t, reached} (empty = fresh); `down` = E held, `pressed`
## = E pressed this frame. Returns the new state plus `gauge` ({} or
## {needle, lo, hi}) and `done` (the lock is picked).
static func pick_step(s: Dictionary, down: bool, pressed: bool, delta: float, time: float,
		pins: int, target: String, layout_seed := 0) -> Dictionary:
	var hold: float = s.get("hold", 0.0)
	var pins_set: int = s.get("pins_set", 0)
	var reached: bool = s.get("reached", false)
	var out := {"hold": hold, "pins_set": pins_set, "pin_t": s.get("pin_t", -1.0), "reached": reached,
		"gauge": {}, "done": false}
	if pins_set < pins and hold > 0.0 and hold >= time * pin_point(pins_set):
		# Stopped at a pin: the needle sweeps; a press is a try.
		out.reached = true
		var pin_t: float = out.pin_t
		if pin_t < 0.0:
			pin_t = needle_start(target, pins_set, layout_seed)
		pin_t += delta
		var needle := needle_at(pin_t)
		var centre := zone_centre(target, pins_set, layout_seed)
		out.gauge = {"needle": needle, "lo": centre - ZONE / 2.0, "hi": centre + ZONE / 2.0}
		out.pin_t = pin_t
		if pressed:
			if pin_hit(needle, centre):
				out.pins_set = pins_set + 1
			else:
				out.hold = maxf(0.0, hold - MISS_COST)  # slipped: lose a little progress
			out.pin_t = -1.0
		return out
	if down:
		out.hold = hold + delta
	elif not reached:
		out.hold = 0.0  # let go before the first pin: start over, like any hold
		out.pins_set = 0
	# else: let go between pins: the pick waits where it is
	out.done = out.hold >= time and out.pins_set >= pins
	return out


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


## Host: `peer` finished holding E on drill target `target` (whose full drilling
## takes `base_time`). True when the drilling is really done (open it); false
## when it jammed, was re-engaged, or the request came too soon to be the
## rest of the drilling (a stale re-engage after lag, or a forged one).
func drill_use(target: String, peer: int, base_time := 0.0) -> bool:
	var st: Dictionary = drills.get(target, {})
	if st.is_empty():
		return true
	match st.state:
		"fresh":
			if st.jam_at > 0.0:
				_update(target, {"state": "jammed", "left": JAM_WINDOW, "since": _now()})
				print("[heist] the drill jammed at %s (%d%%)" % [target, int(st.jam_at * 100)])
				heist.heist_event.emit("drill_jammed", {"by": peer, "target": target})
				return false
		"jammed":
			var late: bool = st.left <= -(RE_ENGAGE_TIME + WINDOW_GRACE)
			_update(target, {"state": "resume", "late": late, "since": _now()})
			print("[heist] drill re-engaged at %s%s" % [target, " (late)" if late else ""])
			heist.heist_event.emit("drill_restarted", {"by": peer, "target": target, "late": late})
			return false
		"resume":
			var need := resume_time(base_time, st.jam_at, st.late) - HOLD_TOLERANCE
			if base_time > 0.0 and _now() - float(st.get("since", 0.0)) < need:
				return false  # too soon to have drilled the rest: ignore it
	return true


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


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
		var floor_left := -(RE_ENGAGE_TIME + WINDOW_GRACE)  # past this, re-engaging is late
		if st.state == "jammed" and st.left > floor_left:
			# Whole seconds only go over the network (the prompt shows them).
			var left := maxf(floor_left, st.left - delta)
			if ceil(left) != ceil(st.left) or left == floor_left:
				_update(t, {"left": left})
			else:
				st.left = left  # host-local until the next whole second
