class_name PuzzleRock
extends RefCounted
## The drill's jam (#637, spec #627): rock the bit free. When the drill jams
## (SkillChecks: the armoured trucks' locks), re-engaging it is this puzzle:
## swing the drill side to side; a full swing, from one end to the other,
## loosens it a notch, and SWINGS notches free it. No timing, but a swing
## faster than HARD_STROKE s clanks (`last` "clank": a CLANK_NOISE m noise at
## the lock, ArmoredTruck.puzzle_mistake) and loosens nothing.
## Easier timing: EASY_SWINGS notches and no clank.
## The swing's place `pos` runs -1 (left) to 1 (right); its ends are past END.
## Pure: a state Dictionary in, a new one out; no nodes.

const SWINGS := 3
const EASY_SWINGS := 2
const END := 0.85
## A swing (leaving one end to reaching the other) quicker than this clanks.
const HARD_STROKE := 0.15
const CLANK_NOISE := 6.0


## The jam on `target` on the night `layout_seed`: which way it leans first.
static func make(target: String, layout_seed: int) -> Dictionary:
	var r := ToolPuzzles.rng("rock", target, layout_seed)
	var lean := 0.15 if r.randf() < 0.5 else -0.15
	return {"pos": lean, "side": 0, "left_end": 0.0, "swings": 0, "clanks": 0, "need": SWINGS, "last": ""}


## The state for how it's played (the view sets it on opening): Easier frees it in fewer.
static func with_easy(s: Dictionary, easy: bool) -> Dictionary:
	var out := s.duplicate(true)
	out.need = need(easy)
	return out


static func need(easy := false) -> int:
	return EASY_SWINGS if easy else SWINGS


## The drill swung to `pos` at `now` s (the view's clock). `last`: "notch" (a
## swing counted), "free" (the last one), "clank" (too hard), or "".
static func swing_to(s: Dictionary, pos: float, now: float, easy := false) -> Dictionary:
	var out := s.duplicate(true)
	out.last = ""
	if solved(s):
		return out
	pos = clampf(pos, -1.0, 1.0)
	out.pos = pos
	var at := 0
	if pos >= END:
		at = 1
	elif pos <= -END:
		at = -1
	var side := int(s.side)
	if at == 0:
		return out
	if at == side:
		out.left_end = now  # resting at an end: the next swing is timed from leaving it
		return out
	out.side = at
	out.left_end = now
	if side == 0:
		return out  # the first end reached: a swing starts here
	if not easy and now - float(s.left_end) < HARD_STROKE:
		out.clanks = int(s.clanks) + 1
		out.last = "clank"
		return out
	out.swings = int(s.swings) + 1
	out.last = "free" if solved(out) else "notch"
	return out


static func steps(s: Dictionary) -> int:
	return int(s.swings)


static func solved(s: Dictionary) -> bool:
	return int(s.swings) >= int(s.get("need", SWINGS))
