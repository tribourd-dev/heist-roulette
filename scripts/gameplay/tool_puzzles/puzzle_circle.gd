class_name PuzzleCircle
extends RefCounted
## The glass cutter's circle (#631, spec #627): trace the dotted circle on the
## glass with the cutter wheel, either way round, then pop the disc out with the
## suction cup. In unit space: the circle is centred on the origin, about
## `radius` across (a hand-drawn wobble, seeded per target and night).
##
## - Hold the button on the line (press) and move round it (move). Each part of
##   the line the wheel passes over while on it is scored (BINS parts). Going
##   round faster than MAX_TURN radians a second (`speed`, smoothed over about
##   SPEED_TIME s of real time, whatever the frame rate; lifting and pressing
##   again doesn't reset it), the wheel skips and scores nothing until it slows
##   down ("skip").
## - Off the line by more than the tolerance (TOL of the radius, EASY_TOL with
##   Easier timing) fills the crack meter (FILL a second, EASY_FILL) and leaves a
##   scratch; back on the line it drains slowly. Full: a crack (CRACK_NOISE m,
##   the host's), the cut so far is lost and the meter empties. Never the
##   case's alarm, never a smash.
## - All of it scored: the suction cup appears; pop it (pop) and it's solved.
## Pure: a state Dictionary in, a new one out; no nodes.

const BINS := 48
const TOL := 0.1
const EASY_TOL := 0.2
const FILL := 1.6
const EASY_FILL := 0.8
const DRAIN := 0.25
## Fastest the wheel bites: one turn in about 2.6 s (a practised cut, the pop
## included, lands in the spec's 3-4 s). Faster, it skips.
const MAX_TURN := TAU / 2.6
## The speed is smoothed over about this long (s, real time).
const SPEED_TIME := 0.15
## The crack meter fills for at most this long per move (a frame hitch doesn't crack it).
const MAX_FILL_DT := 0.1
## A move longer than this (radians) is a jump, not a cut: nothing scored.
const JUMP := PI / 3.0
## Pressing further than this many tolerances off the line doesn't start a cut.
const GRAB := 2.0
const CRACK_NOISE := 8.0
## Seconds the panel takes no input after a crack.
const CRACK_LOCK := 0.5
const MAX_SCRATCHES := 40


## A fresh circle for `target` on the night `layout_seed`.
static func make(target: String, layout_seed: int) -> Dictionary:
	var r := ToolPuzzles.rng("circle", target, layout_seed)
	var covered: Array = []
	covered.resize(BINS)
	covered.fill(false)
	return {"radius": r.randf_range(0.8, 1.0), "wobble": r.randf_range(0.03, 0.06), "lobes": r.randi_range(2, 4),
		"phase": r.randf() * TAU, "start": r.randf() * TAU, "covered": covered, "crack": 0.0, "down": false,
		"at": Vector2.ZERO, "on": false, "scratches": [], "cut": false, "popped": false, "mistakes": 0, "speed": 0.0, "last": ""}


## The line's distance from the centre at angle `a`.
static func radius_at(s: Dictionary, a: float) -> float:
	return float(s.radius) * (1.0 + float(s.wobble) * sin(int(s.lobes) * a + float(s.phase)))


## The point on the line at angle `a` (solvers and the view use it).
static func point_at(s: Dictionary, a: float) -> Vector2:
	return Vector2(cos(a), sin(a)) * radius_at(s, a)


## How far `p` is off the line, in radii (0 = on it).
static func off_line(s: Dictionary, p: Vector2) -> float:
	if p.length() < 0.0001:
		return 1.0
	return absf(p.length() - radius_at(s, p.angle())) / float(s.radius)


static func tolerance(easy: bool) -> float:
	return EASY_TOL if easy else TOL


static func bin_of(a: float) -> int:
	return int(floor(fposmod(a, TAU) / TAU * BINS)) % BINS


## Put the wheel down at `p`, `gap` s after the last move or press (the speed
## settles over that time; it isn't reset). Only near the line (GRAB
## tolerances); else "".
static func press(s: Dictionary, p: Vector2, easy := false, gap := 1.0) -> Dictionary:
	var out := s.duplicate(true)
	out.last = ""
	if out.cut or off_line(s, p) > tolerance(easy) * GRAB:
		return out
	out.down = true
	out.speed = float(out.speed) * exp(-maxf(gap, 0.0) / SPEED_TIME)
	out.at = p
	out.on = off_line(s, p) <= tolerance(easy)
	out.last = "down"
	return out


## Lift the wheel (the cut so far stays).
static func release(s: Dictionary) -> Dictionary:
	var out := s.duplicate(true)
	out.down = false
	out.last = "up" if s.down else ""
	return out


## The wheel moves to `p`, `dt` s (real time) after the last move. `last`: "crack" (the
## meter filled: the cut is lost), "cut" (the whole circle scored), "off"
## (off the line), "score", or "".
static func move(s: Dictionary, p: Vector2, dt: float, easy := false) -> Dictionary:
	var out := s.duplicate(true)
	out.last = ""
	if not out.down or out.cut:
		out.at = p
		return out
	var tol := tolerance(easy)
	var off := off_line(s, p)
	if off > tol:
		out.crack = minf(1.0, float(out.crack) + (EASY_FILL if easy else FILL) * clampf(dt, 0.0, MAX_FILL_DT))
		var sc: Array = out.scratches
		sc.append(p)
		if sc.size() > MAX_SCRATCHES:
			sc.pop_front()
		out.on = false
		out.at = p
		out.last = "off"
		if float(out.crack) >= 1.0:
			return _crack(out)
		return out
	out.crack = maxf(0.0, float(out.crack) - DRAIN * clampf(dt, 0.0, MAX_FILL_DT))
	if out.on:
		var a0: float = (out.at as Vector2).angle()
		var d := angle_difference(a0, p.angle())
		var t_real := maxf(dt, 0.0001)
		out.speed = lerpf(float(out.speed), absf(d) / t_real, 1.0 - exp(-t_real / SPEED_TIME))
		if absf(d) > JUMP:
			pass  # across the glass in one go: not a cut
		elif float(out.speed) > MAX_TURN:
			out.last = "skip"
		else:
			var step := TAU / BINS / 3.0
			var t := 0.0
			while t <= absf(d):
				out.covered[bin_of(a0 + signf(d) * t)] = true
				t += step
			out.covered[bin_of(p.angle())] = true
			out.last = "score"
	out.on = true
	out.at = p
	if not (out.covered as Array).has(false):
		out.cut = true
		out.down = false
		out.last = "cut"
	return out


static func _crack(s: Dictionary) -> Dictionary:
	s.covered.fill(false)
	s.crack = 0.0
	s.down = false
	s.on = false
	s.mistakes = int(s.mistakes) + 1
	s.last = "crack"
	return s


## Pop the disc out with the suction cup (once the circle is cut). `last`: "pop" or "".
static func pop(s: Dictionary) -> Dictionary:
	var out := s.duplicate(true)
	out.last = ""
	if out.cut and not out.popped:
		out.popped = true
		out.last = "pop"
	return out


## How much of the circle is scored, 0..1.
static func coverage(s: Dictionary) -> float:
	return float((s.covered as Array).count(true)) / BINS


## Steps for the worker's mark: quarters of the circle, then the pop.
static func steps(s: Dictionary) -> int:
	return int(floor(coverage(s) * 4.0)) + (1 if s.popped else 0)


static func solved(s: Dictionary) -> bool:
	return bool(s.popped)
