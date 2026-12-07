class_name PuzzlePump
extends RefCounted
## The bolt cutters' pump (#632, spec #627): squeeze the handles shut (the
## handle goes 0, open, to 1, shut), open them again, BITES times; each full
## squeeze bites a little further into the chain.
##
## - A squeeze bites when the handle reaches the target's bite point (`bite_at`,
##   seeded) after being opened past OPEN_AT. Opening is free.
## - Squeezing faster than the target's speed limit (`limit`, handle travel a
##   second, smoothed over SPEED_TIME s of real time) strains the cutters: a
##   squeak (SQUEAK_NOISE m, the host's), the bite slips back SLIP, and that
##   squeeze is spoiled (open them again). Smooth and steady is quiet.
## - Easier timing: the limit is EASY_LIMIT times higher.
## Pure: a state Dictionary in, a new one out; no nodes.

const BITES := 4
const OPEN_AT := 0.25
const SLIP := 0.5
const SQUEAK_NOISE := 6.0
const EASY_LIMIT := 1.6
const SPEED_TIME := 0.1
## A move counts as over at most this long (s): holding still and then yanking
## the handles in one go is a yank, not a slow squeeze (#632 review). Frames
## and mouse reports come faster than this down to 5 fps.
const MAX_DT := 0.2
## Seconds the panel takes no input after a squeak.
const SQUEAK_LOCK := 0.3
## Above this share of the limit the strain bar shows red.
const WARN := 0.8


## Fresh cutters on `target`'s chain on the night `layout_seed`.
static func make(target: String, layout_seed: int) -> Dictionary:
	var r := ToolPuzzles.rng("pump", target, layout_seed)
	return {"limit": r.randf_range(1.6, 2.0), "bite_at": r.randf_range(0.85, 0.95), "bite": 0.0, "handle": 0.0,
		"armed": true, "speed": 0.0, "mistakes": 0, "last": ""}


static func limit(s: Dictionary, easy: bool) -> float:
	return float(s.limit) * (EASY_LIMIT if easy else 1.0)


## How hard the cutters strain now: the closing speed over the limit (1 = at it).
static func strain(s: Dictionary, easy := false) -> float:
	return float(s.speed) / limit(s, easy)


## The handle moves to `h` (0 open .. 1 shut), `dt` s (real time) after the
## last move. `last`: "squeak" (too fast: the bite slips), "bite" (a full
## squeeze), "cut" (the last bite), or "".
static func move(s: Dictionary, h: float, dt: float, easy := false) -> Dictionary:
	var out := s.duplicate(true)
	out.last = ""
	if solved(s):
		return out
	h = clampf(h, 0.0, 1.0)
	var d := h - float(s.handle)
	var t := clampf(dt, 0.0001, MAX_DT)
	var closing := maxf(d, 0.0) / t
	out.speed = lerpf(float(s.speed), closing, 1.0 - exp(-t / SPEED_TIME))
	out.handle = h
	if h <= OPEN_AT:
		out.armed = true
	if not out.armed:
		return out
	if d > 0.0 and float(out.speed) > limit(s, easy):
		out.bite = maxf(0.0, float(out.bite) - SLIP)
		out.armed = false  # this squeeze is spoiled: open them again
		out.mistakes = int(out.mistakes) + 1
		out.last = "squeak"
		return out
	if h >= float(s.bite_at):
		out.bite = minf(float(BITES), float(out.bite) + 1.0)
		out.armed = false
		out.last = "cut" if solved(out) else "bite"
	return out


## The handles let go (the panel closed, the trigger released): they spring open.
static func let_go(s: Dictionary) -> Dictionary:
	var out := s.duplicate(true)
	out.handle = 0.0
	out.speed = 0.0
	out.armed = true
	out.last = ""
	return out


static func steps(s: Dictionary) -> int:
	return int(floor(float(s.bite)))


static func solved(s: Dictionary) -> bool:
	return float(s.bite) >= float(BITES)
