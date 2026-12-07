class_name PuzzleRewire
extends RefCounted
## Rewiring a ripped-out pay phone (#633, spec #627): the splice's wires with
## PAIRS pairs (PuzzleWires' rules: a wrong one sparks), then clip the handset:
## drag the dangling handset onto the cradle. Dropping it short clatters (the
## host makes a CLATTER_NOISE m noise) and it swings back. The repair itself
## still ends with PayPhone's REWIRE_NOISE clunk.
##
## The state is PuzzleWires' plus "clipped". The handset can't be clipped until
## every wire is in. A repair makes fresh wiring (`rev`). Pure: no nodes.

const PAIRS := 6
const CLATTER_NOISE := 3.0
## How near the cradle (a share of the panel's width) the handset must be let go.
const CLIP_R := 0.07
const EASY_CLIP_R := 0.14
const CLATTER_LOCK := 0.5


static func make(target: String, layout_seed: int, rev := 0) -> Dictionary:
	var s := PuzzleWires.make(target if rev == 0 else "%s#%d" % [target, rev], layout_seed, PAIRS, "rewire")
	s.clipped = false
	s.rev = rev
	return s


## Every wire in: the handset can be clipped.
static func wired(s: Dictionary) -> bool:
	return PuzzleWires.solved(s)


## Let go of the handset `dist` (a share of the panel's width) from the cradle.
## `last`: "clip" (on), "clatter" (short: it swings back) or "" (wires first,
## or already on).
static func drop(s: Dictionary, dist: float, easy := false) -> Dictionary:
	var out := s.duplicate(true)
	out.last = ""
	if not wired(s) or bool(s.clipped):
		return out
	if dist <= (EASY_CLIP_R if easy else CLIP_R):
		out.clipped = true
		out.last = "clip"
	else:
		out.mistakes = int(out.mistakes) + 1
		out.last = "clatter"
	return out


static func steps(s: Dictionary) -> int:
	return PuzzleWires.steps(s) + (1 if bool(s.get("clipped", false)) else 0)


static func solved(s: Dictionary) -> bool:
	return wired(s) and bool(s.get("clipped", false))
