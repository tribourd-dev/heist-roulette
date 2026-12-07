class_name SkillChecks
extends Node
## Interactions with a little skill (#228, audit P6). A child of heist.gd.
##
## Drill jams (host-authoritative, synced): at heist start the host decides,
## for each drill target (the vault, the safe, the trucks' locks), whether that
## drill will jam (JAM_CHANCE) and how far in (JAM_MIN..JAM_MAX). Drilling
## then runs to the jam point and stops: "The drill jammed!". Anyone holding
## the drill re-engages it: rocks it free (#637, PuzzleRock; RE_ENGAGE_TIME is
## the hold it replaced, for Hold instead and scripted actors). Within JAM_WINDOW seconds the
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
##
## The same gauge, other holds (#279): the security panel's laptop stops at
## HACK_STOPS handshakes and the tapes at TAPE_STOPS (an eject), through
## pick_step and an offer's "pins" + "beat". Tying someone up has a knot
## (hostages.gd, host-timed): partway the host pauses the tie, the needle
## sweeps and a press pulls it tight. A miss, or no press within KNOT_WAIT,
## costs KNOT_SLIP seconds and the hostage yelps (noise). Like the pins, the
## press is judged where it's made (fair under lag); the host owns the pause,
## the progress and the cost, and never lets a tie or a hold skip its time.
##
## "Easier timing" (Settings, accessibility): a wider sweet spot and a slower
## needle for every gauge (EASY_ZONE, EASY_SPEED).

const NetUtil := preload("res://scripts/net_util.gd")

const JAM_CHANCE := 0.35
const JAM_MIN := 0.35
const JAM_MAX := 0.75
## Long enough to walk up and rock it free (#637: three swings and the panel, not a 1 s hold).
const JAM_WINDOW := 8.0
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

## Easier timing (accessibility): the sweet spot this many times wider, the
## needle this many times as fast.
const EASY_ZONE := 1.75
const EASY_SPEED := 0.6

const HACK_STOPS := 2  # the security panel's laptop (#279)
const TAPE_STOPS := 1  # the security tapes (#279)

## Tying someone up (#279): where the knot comes (fraction of the tie), how
## long the host waits for the press, what a slip costs, how far the yelp carries.
const KNOT_MIN := 0.45
const KNOT_MAX := 0.65
const KNOT_WAIT := 4.0  # the safe by ear's click (SafeEar): a full slow sweep with Easier timing, plus lag
## How long the host waits at a tie's knot (#635): the knot's slack filling with
## Easier timing (PuzzleKnot.EASY_FILL), plus lag.
const ROPE_WAIT := 7.5
const KNOT_GRACE := 0.5  # on top of KNOT_WAIT on the host: the press has a network trip to make
const KNOT_SLIP := 1.0
const YELP_RADIUS := 7.0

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
## `easy`: Easier timing (slower).
static func needle_at(t: float, easy := false) -> float:
	var x := fmod(t * NEEDLE_SPEED * (EASY_SPEED if easy else 1.0), 2.0)
	return x if x <= 1.0 else 2.0 - x


## The sweet spot's width (fraction of the gauge); wider with Easier timing.
static func zone_width(easy := false) -> float:
	return ZONE * (EASY_ZONE if easy else 1.0)


## What the HUD draws for a stop: {needle, lo, hi}, the spot kept on the gauge.
static func gauge(needle: float, centre: float, easy := false) -> Dictionary:
	var half := zone_width(easy) / 2.0
	return {"needle": needle, "lo": maxf(0.0, centre - half), "hi": minf(1.0, centre + half)}


## The sweet spot's centre for pin `pin` of lock `target` on layout `layout_seed`.
static func zone_centre(target: String, pin: int, layout_seed := 0) -> float:
	var h := absi(hash("%s:%d:%d" % [target, pin, layout_seed]))
	return lerpf(ZONE / 2.0 + 0.05, 1.0 - ZONE / 2.0 - 0.05, float(h % 1000) / 999.0)


## Where the needle's sweep starts (seconds into needle_at) for that pin.
static func needle_start(target: String, pin: int, layout_seed := 0) -> float:
	var h := absi(hash("needle:%s:%d:%d" % [target, pin, layout_seed]))
	return float(h % 1000) / 1000.0 * 2.0 / NEEDLE_SPEED


static func pin_hit(needle: float, centre: float, easy := false) -> bool:
	return absf(needle - centre) <= zone_width(easy) / 2.0


## Where tying `who` pauses for the knot (fraction of the tie), from the layout.
static func knot_point(who: String, layout_seed := 0) -> float:
	var h := absi(hash("knot:%s:%d" % [who, layout_seed]))
	return lerpf(KNOT_MIN, KNOT_MAX, float(h % 1000) / 999.0)


## The hold progress (0..1) at which pin `i` (0-based) stops the pick.
static func pin_point(i: int) -> float:
	return float(i + 1) / float(PINS + 1)


## One frame of picking a lock (pure, player.gd runs it). `s` is
## {hold, pins_set, pin_t, reached} (empty = fresh); `down` = E held, `pressed`
## = E pressed this frame. Returns the new state plus `gauge` ({} or
## {needle, lo, hi}) and `done` (the lock is picked). `easy`: Easier timing.
## Also runs the panel's handshakes and the tapes' eject (#279).
## `paused` (#379, a guard warning nearby): the hold doesn't advance, but a
## pin's needle keeps sweeping (a frozen needle would make the gold free).
static func pick_step(s: Dictionary, down: bool, pressed: bool, delta: float, time: float,
		pins: int, target: String, layout_seed := 0, easy := false, paused := false) -> Dictionary:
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
		var needle := needle_at(pin_t, easy)
		var centre := zone_centre(target, pins_set, layout_seed)
		out.gauge = gauge(needle, centre, easy)
		out.pin_t = pin_t
		if pressed:
			if pin_hit(needle, centre, easy):
				out.pins_set = pins_set + 1
			else:
				out.hold = maxf(0.0, hold - MISS_COST)  # slipped: lose a little progress
			out.pin_t = -1.0
		return out
	if down:
		out.hold = hold + (0.0 if paused else delta)
	elif not reached:
		out.hold = 0.0  # let go before the first pin: start over, like any hold
		out.pins_set = 0
	# else: let go between pins: the pick waits where it is
	out.done = out.hold >= time and out.pins_set >= pins
	return out


## Host: one tick of tying someone up with a knot (#279). `knot` is "" (not
## reached yet), "waiting" (paused for the press, `knot_t` seconds so far) or
## "done". Returns {t, knot, knot_t, slipped}: waiting too long is a slip.
static func tie_tick(t: float, knot: String, knot_t: float, delta: float, total: float, knot_at: float) -> Dictionary:
	if knot == "waiting":
		knot_t += delta
		if knot_t > ROPE_WAIT + KNOT_GRACE:
			return {"t": maxf(0.0, t - KNOT_SLIP), "knot": "done", "knot_t": 0.0, "slipped": true}
		return {"t": t, "knot": knot, "knot_t": knot_t, "slipped": false}
	var nt := t + delta
	if knot == "" and nt >= total * knot_at:
		return {"t": total * knot_at, "knot": "waiting", "knot_t": 0.0, "slipped": false}
	return {"t": nt, "knot": knot, "knot_t": knot_t, "slipped": false}


## Host: the tier pressed at the knot (`hit`: in the gold, judged on their
## screen). Returns {t, knot, slipped}; a press when not at the knot changes nothing.
static func knot_press(t: float, knot: String, hit: bool) -> Dictionary:
	if knot != "waiting":
		return {"t": t, "knot": knot, "slipped": false}
	if hit:
		return {"t": t, "knot": "done", "slipped": false}
	return {"t": maxf(0.0, t - KNOT_SLIP), "knot": "done", "slipped": true}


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
			out.prompt = tr("The drill jammed! Rock it free (%d s before it costs time)") % int(ceil(st.left)) if st.left > 0.0 \
				else tr("The drill jammed! Rock it free (it cooled down: slower now)")
			out.time = RE_ENGAGE_TIME
			out.puzzle = "rock"  # swing it side to side (#637)
			out.live_title = true  # the panel's title follows the countdown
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
