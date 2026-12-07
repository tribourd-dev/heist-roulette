class_name PuzzleWave
extends RefCounted
## The jammer: tune the wave (#636, spec #627). The camera's signal is a wave
## with a speed and a height; yours is drawn over it, and two knobs ("speed",
## "height", 0-1) set it. Both knobs within TOL of the camera's for HOLD s in a
## row: jammed. No match within WINDOW s of having it open: the feedback whine
## (`last` "whine": the jammer's 3 m noise and 15 s more recharge,
## Jammer.puzzle_mistake); a match still being held when the time runs out may
## finish, and whines only if it's lost. The clock is kept per camera through
## closing the screen and only winds back slowly while it's shut (rested:
## REST_RATE s a second), so stepping away doesn't buy a fresh try.
## The knobs start near the answer (seeded), so it stays short.
## Easier timing: TOL is EASY_TOL and the window EASY_WINDOW s.
## Pure: a state Dictionary in, a new one out; no nodes.

const KNOBS: Array[String] = ["speed", "height"]
const TOL := 0.05
const EASY_TOL := 0.09
const HOLD := 0.5
const WINDOW := 4.0
const EASY_WINDOW := 7.0
## How far from the answer each knob starts (knob units, either way).
const START_MIN := 0.12
const START_MAX := 0.25
## The noise (m) and the extra recharge (s) of a whine (Jammer).
const WHINE_NOISE := 3.0
const WHINE_RECHARGE := 15.0
## While the screen is shut, the clock winds back this many seconds a second.
const REST_RATE := 0.2


## The wave on camera `target` ("camera:<name>") on the night `layout_seed`.
static func make(target: String, layout_seed: int) -> Dictionary:
	var r := ToolPuzzles.rng("wave", target, layout_seed)
	var s := {"want": {"speed": r.randf_range(0.2, 0.8), "height": r.randf_range(0.25, 0.85)},
		"knob": {}, "t": 0.0, "held": 0.0, "done": false, "whined": false, "last": ""}
	for k in KNOBS:
		var off := r.randf_range(START_MIN, START_MAX) * (1.0 if r.randf() < 0.5 else -1.0)
		var v := float(s.want[k]) + off
		if v < 0.0 or v > 1.0:
			v = float(s.want[k]) - off  # the other way: always on the dial
		s.knob[k] = v
	return s


static func tolerance(easy := false) -> float:
	return EASY_TOL if easy else TOL


static func window(easy := false) -> float:
	return EASY_WINDOW if easy else WINDOW


## Turn knob `k` to `value` (clamped to the dial). Nothing once it's over.
static func turn(s: Dictionary, k: String, value: float) -> Dictionary:
	var out := s.duplicate(true)
	out.last = ""
	if over(s) or not k in KNOBS:
		return out
	out.knob[k] = clampf(value, 0.0, 1.0)
	return out


## Are both knobs within tolerance?
static func matched(s: Dictionary, easy := false) -> bool:
	for k in KNOBS:
		if absf(float(s.knob[k]) - float(s.want[k])) > tolerance(easy):
			return false
	return true


## How close the waves are, 0 (far) to 1 (on it): the signal bars.
static func closeness(s: Dictionary) -> float:
	var worst := 0.0
	for k in KNOBS:
		worst = maxf(worst, absf(float(s.knob[k]) - float(s.want[k])))
	return clampf(1.0 - worst / (START_MAX + 0.1), 0.0, 1.0)


## `dt` s with the panel open. `last`: "jammed" when the match has been held
## HOLD s, "whine" when the window runs out first.
static func tick(s: Dictionary, dt: float, easy := false) -> Dictionary:
	var out := s.duplicate(true)
	out.last = ""
	if over(s):
		return out
	out.t = float(s.t) + dt
	if matched(s, easy):
		out.held = float(s.held) + dt
		if float(out.held) >= HOLD:
			out.done = true
			out.last = "jammed"
			return out
	else:
		out.held = 0.0
	if float(out.t) >= window(easy) and not matched(s, easy):  # a match being held may finish
		out.whined = true
		out.last = "whine"
	return out


## The state after the screen was shut for `secs` s: the clock wound back a little.
static func rested(s: Dictionary, secs: float) -> Dictionary:
	var out := s.duplicate(true)
	out.t = maxf(0.0, float(s.t) - maxf(0.0, secs) * REST_RATE)
	out.held = 0.0
	return out


## Seconds left before the whine.
static func time_left(s: Dictionary, easy := false) -> float:
	return maxf(0.0, window(easy) - float(s.t))


static func steps(s: Dictionary) -> int:
	return 1 if bool(s.done) else 0


static func solved(s: Dictionary) -> bool:
	return bool(s.done)


## Finished either way (jammed or whined).
static func over(s: Dictionary) -> bool:
	return bool(s.done) or bool(s.whined)


## The wave's height at `x` (0-1 across the screen) at time `t` s, for knob
## values `speed` and `height`, in -1..1 of the screen's half height. Both
## waves scroll by their own speed, so a mismatched pair slides past each other.
static func wave_y(speed: float, height: float, x: float, t: float) -> float:
	var cycles := 1.0 + speed * 3.0
	var amp := 0.15 + height * 0.8
	return amp * sin(TAU * cycles * (x - t * 0.35))
